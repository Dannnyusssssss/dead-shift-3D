"""Prueba de humo del export web con Chromium (Playwright).

Sirve build/web en 127.0.0.1, abre el juego por URL directa y dentro de un iframe
servido desde otro origen local (como lo haria el portal), y falla si hay errores de
consola, violaciones de CSP, errores de pagina o peticiones fuera del servidor local.
Opcionalmente guarda capturas fuera del repositorio.
En PC tambien mide el nivel de salida del audio ya dentro de la partida: si el motor
reproduce sonidos pero a la salida del navegador solo llega silencio, la prueba falla.

Antes del menu sale el aviso de edad (una vez por sesion): se pasa con una tecla o un toque.
Con --menu recorre la pantalla de inicio en 1920x1080, 1280x720 y 375x812 (celular en
vertical): capturas de cada tamano, el flujo completo (aviso, titulo, nueva partida con y sin
partida guardada, continuar, opciones, borrar datos con sus dos confirmaciones, creditos,
privacidad y terminos) y los fotogramas por segundo del menu. Con --gpu usa la grafica de esta
maquina (ventana visible) para que la medida de FPS signifique algo.
Uso: python tools/web_smoke.py <carpeta_build_web> <carpeta_capturas> [--touch | --menu [--gpu]]
"""

import functools
import http.server
import pathlib
import re
import sys
import tempfile
import threading

from playwright.sync_api import sync_playwright

GAME_PORT = 8060
HOST_PORT = 8061
WAIT_MS = 8000
LOCAL_PREFIXES = ("http://127.0.0.1:%d/" % GAME_PORT, "http://127.0.0.1:%d/" % HOST_PORT)

IFRAME_PAGE = """<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><title>iframe</title>
<style>html,body{margin:0;height:100%%;background:#222}iframe{border:0;width:960px;height:540px}</style>
</head><body><iframe src="http://127.0.0.1:%d/index.html" allow="fullscreen; autoplay"
sandbox="allow-scripts allow-same-origin allow-pointer-lock"></iframe></body></html>
""" % GAME_PORT

# Pico minimo de salida para dar el audio por bueno (el ambiente y la musica suenan siempre).
MIN_AUDIO_PEAK = 0.005

# Desvia lo que se conecta a la salida del contexto de audio a traves de un analizador y
# guarda el pico; cuenta tambien las reproducciones de muestras iniciadas.
AUDIO_PROBE = r"""
(() => {
  window.__audioProbe = {starts: 0, peak: 0};
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (target, ...rest) {
    if (target instanceof AudioDestinationNode) {
      const ctx = target.context;
      if (!ctx.__probeAnalyser) {
        const analyser = ctx.createAnalyser();
        analyser.fftSize = 2048;
        connect.call(analyser, target);
        const samples = new Float32Array(2048);
        setInterval(() => {
          analyser.getFloatTimeDomainData(samples);
          for (const value of samples) {
            const level = Math.abs(value);
            if (level > window.__audioProbe.peak) { window.__audioProbe.peak = level; }
          }
        }, 50);
        ctx.__probeAnalyser = analyser;
      }
      return connect.call(this, ctx.__probeAnalyser, ...rest);
    }
    return connect.call(this, target, ...rest);
  };
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...args) {
    window.__audioProbe.starts++;
    return start.apply(this, args);
  };
})();
"""


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def serve(directory, port):
    handler = functools.partial(QuietHandler, directory=str(directory))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def watch(page, problems, label):
    def on_console(msg):
        if msg.type == "error":
            problems.append("%s consola: %s" % (label, msg.text))
        elif "Content Security Policy" in msg.text or "Refused to" in msg.text:
            problems.append("%s CSP: %s" % (label, msg.text))

    def on_request(request):
        url = request.url
        if not (url.startswith(LOCAL_PREFIXES) or url.startswith(("data:", "blob:"))):
            problems.append("%s peticion externa: %s" % (label, url))

    page.on("console", on_console)
    page.on("pageerror", lambda err: problems.append("%s error de pagina: %s" % (label, err)))
    page.on("request", on_request)


def wait_started(frame, problems, label):
    try:
        frame.wait_for_selector("#boot-status", state="hidden", timeout=60000)
    except Exception:  # noqa: BLE001 - se informa como fallo de la prueba
        text = frame.locator("#boot-text").text_content()
        problems.append("%s el motor no arranco: %s" % (label, text))


def check_context_lost(context, problems):
    """Si el navegador quita los graficos al juego, la pagina lo explica (no pantalla negra).
    Va en una pagina aparte y sin vigilar la consola: tras perder el contexto el motor avisa."""
    page = context.new_page()
    page.goto(LOCAL_PREFIXES[0] + "index.html")
    try:
        page.wait_for_selector("#boot-status", state="hidden", timeout=60000)
    except Exception:  # noqa: BLE001
        problems.append("contexto: el motor no arranco")
        return
    lost = page.evaluate(
        "() => { const gl = document.getElementById('canvas').getContext('webgl2');"
        " const ext = gl && gl.getExtension('WEBGL_lose_context');"
        " if (ext) { ext.loseContext(); } return !!ext; }"
    )
    if not lost:
        print("contexto: el navegador de prueba no permite simular la perdida (no verificado)")
        return
    try:
        page.wait_for_selector("#boot-status", state="visible", timeout=5000)
        text = page.inner_text("#boot-text")
        if "Recarga" not in text:
            problems.append("contexto: mensaje inesperado: " + text)
    except Exception:  # noqa: BLE001
        problems.append("contexto: al perder los graficos no aparece ningun mensaje")
    page.close()


MENU_SIZES = [
    ("1920x1080", {"viewport": {"width": 1920, "height": 1080}}),
    ("1280x720", {"viewport": {"width": 1280, "height": 720}}),
    ("375x812", {"viewport": {"width": 375, "height": 812}, "device_scale_factor": 3,
                 "is_mobile": True, "has_touch": True}),
]
# Esperas del recorrido del menu (ms) y duracion de la medida de FPS.
STEP_MS = 700
FPS_SAMPLE_MS = 5000
FPS_JS = (
    "(ms) => new Promise((done) => { let n = 0; const t0 = performance.now();"
    " function tick(t) { n += 1; if (t - t0 < ms) { requestAnimationFrame(tick); }"
    " else { done(n * 1000 / (t - t0)); } } requestAnimationFrame(tick); })"
)


def press(page, key, times=1, wait=STEP_MS):
    for _ in range(times):
        page.keyboard.press(key)
        page.wait_for_timeout(180)
    page.wait_for_timeout(wait)


def menu_flow(page, shots, label):
    """Recorrido con teclado en PC: opciones, borrar datos (dos confirmaciones, cancelada),
    creditos y el pie (privacidad y terminos)."""
    def shot(name):
        page.screenshot(path=str(shots / ("menu-%s-%s.png" % (label, name))))

    # Foco en NUEVA PARTIDA; una abajo: OPCIONES.
    press(page, "ArrowDown")
    press(page, "Enter")
    shot("opciones")
    press(page, "Enter")
    shot("opciones-controles")
    press(page, "Escape")
    press(page, "ArrowDown", 6)
    press(page, "Enter")
    shot("borrar-1")
    press(page, "ArrowDown")
    press(page, "Enter")
    shot("borrar-2")
    press(page, "Escape")
    press(page, "Escape")
    shot("vuelta-titulo")
    press(page, "ArrowDown")
    press(page, "Enter")
    shot("creditos")
    press(page, "Escape")
    press(page, "ArrowRight")
    shot("foco-pie")
    press(page, "Enter")
    shot("privacidad")
    press(page, "Escape")
    press(page, "ArrowRight")
    press(page, "Enter")
    shot("terminos")
    press(page, "Escape")


def menu_with_save(page, shots, label, problems):
    """Nueva partida hasta el autoguardado, recarga: CONTINUAR con fecha, confirmacion de
    nueva partida (cancelada) y continuar."""
    press(page, "ArrowUp", 4)
    press(page, "Enter")
    press(page, "Enter", wait=4000)
    page.keyboard.press("Space")
    page.wait_for_timeout(WAIT_MS)
    page.reload()
    wait_started(page, problems, label + " recarga")
    page.wait_for_timeout(WAIT_MS)
    page.keyboard.press("Enter")
    page.wait_for_timeout(2500)
    page.screenshot(path=str(shots / ("menu-%s-con-partida.png" % label)))
    press(page, "ArrowDown")
    press(page, "Enter")
    page.screenshot(path=str(shots / ("menu-%s-confirmar-nueva.png" % label)))
    press(page, "Escape")
    press(page, "ArrowUp")
    press(page, "Enter", wait=3000)
    page.screenshot(path=str(shots / ("menu-%s-continuar.png" % label)))


def menu_pass(build, shots, use_gpu):
    problems = []
    server = serve(build, GAME_PORT)
    try:
        with sync_playwright() as pw:
            args = [] if use_gpu else ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"]
            browser = pw.chromium.launch(headless=not use_gpu, args=args)
            for label, options in MENU_SIZES:
                context = browser.new_context(**options)
                context.add_init_script(
                    "Element.prototype.requestPointerLock = function () {"
                    " return Promise.resolve(); };"
                )
                page = context.new_page()
                watch(page, problems, label)
                page.goto(LOCAL_PREFIXES[0] + "index.html")
                wait_started(page, problems, label)
                page.wait_for_timeout(WAIT_MS)
                page.screenshot(path=str(shots / ("menu-%s-aviso.png" % label)))
                if options.get("has_touch"):
                    page.touchscreen.tap(150, 300)
                else:
                    page.keyboard.press("Enter")
                page.wait_for_timeout(2500)
                page.screenshot(path=str(shots / ("menu-%s-titulo.png" % label)))
                fps = page.evaluate(FPS_JS, FPS_SAMPLE_MS)
                kind = "grafica" if use_gpu else "software"
                print("%s: menu a %.1f FPS (%s)" % (label, fps, kind))
                if label == "1280x720":
                    menu_flow(page, shots, label)
                    menu_with_save(page, shots, label, problems)
                context.close()
            browser.close()
    finally:
        server.shutdown()
    for line in problems:
        print("FALLO " + line)
    print("web_smoke menu: %d problema(s)" % len(problems))
    return 1 if problems else 0


def main():
    if len(sys.argv) < 3:
        print("uso: web_smoke.py <build_web> <capturas> [--touch | --menu [--gpu]]")
        return 2
    if "--menu" in sys.argv[3:]:
        shots_dir = pathlib.Path(sys.argv[2]).resolve()
        shots_dir.mkdir(parents=True, exist_ok=True)
        return menu_pass(pathlib.Path(sys.argv[1]).resolve(), shots_dir, "--gpu" in sys.argv[3:])
    build = pathlib.Path(sys.argv[1]).resolve()
    shots = pathlib.Path(sys.argv[2]).resolve()
    touch = "--touch" in sys.argv[3:]
    shots.mkdir(parents=True, exist_ok=True)
    problems = []
    with tempfile.TemporaryDirectory() as host_dir:
        pathlib.Path(host_dir, "index.html").write_text(IFRAME_PAGE, encoding="utf-8")
        game_server = serve(build, GAME_PORT)
        host_server = serve(host_dir, HOST_PORT)
        try:
            with sync_playwright() as pw:
                browser = pw.chromium.launch(args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
                options = {"viewport": {"width": 1280, "height": 720}}
                if touch:
                    options.update({"has_touch": True, "is_mobile": True,
                                    "viewport": {"width": 915, "height": 412}})
                context = browser.new_context(**options)
                # En Windows, el bloqueo del puntero encierra el cursor real en la ventana
                # (invisible) del navegador. En la prueba se anula para no atrapar el raton.
                context.add_init_script(
                    "Element.prototype.requestPointerLock = function () {"
                    " return Promise.resolve(); };"
                )
                if not touch:
                    context.add_init_script(AUDIO_PROBE)

                page = context.new_page()
                watch(page, problems, "directa")
                page.goto(LOCAL_PREFIXES[0] + "index.html")
                wait_started(page, problems, "directa")
                page.wait_for_timeout(WAIT_MS)
                safe_area = page.evaluate("document.body.dataset.safeArea || ''")
                if not re.fullmatch(r"(0\.\d{4},){3}0\.\d{4}", safe_area):
                    problems.append("directa zona segura sin medir: '%s'" % safe_area)
                suffix = "-tactil" if touch else ""
                page.screenshot(path=str(shots / ("aviso%s.png" % suffix)))
                # El aviso de edad se pasa con un toque o una tecla.
                if touch:
                    page.touchscreen.tap(200, 200)
                else:
                    page.keyboard.press("Enter")
                page.wait_for_timeout(2500)
                page.screenshot(path=str(shots / ("inicio%s.png" % suffix)))
                # Sin partida guardada el foco esta en NUEVA PARTIDA: Intro abre la dificultad.
                # En PC, el segundo Intro (eleccion de dificultad) va mas abajo; en tactil, aqui.
                page.keyboard.press("Enter")
                page.wait_for_timeout(1000)
                if touch:
                    page.keyboard.press("Enter")
                page.wait_for_timeout(WAIT_MS)
                if touch:
                    # Un toque en la mitad izquierda activa los controles tactiles (palanca).
                    page.touchscreen.tap(150, 300)
                    page.wait_for_timeout(1500)
                else:
                    # Intro elige la dificultad marcada y Espacio salta la intro (Esc pausaria
                    # la partida si la intro ya termino).
                    page.keyboard.press("Enter")
                    page.wait_for_timeout(3000)
                    page.keyboard.press("Space")
                    page.wait_for_timeout(WAIT_MS)
                    page.keyboard.down("w")
                    page.wait_for_timeout(1500)
                    page.keyboard.up("w")
                    page.wait_for_timeout(2000)
                    probe = page.evaluate("window.__audioProbe")
                    print("audio: %d reproducciones, pico de salida %.4f"
                          % (probe["starts"], probe["peak"]))
                    if probe["starts"] == 0:
                        problems.append("directa audio: no se inicio ninguna reproduccion")
                    elif probe["peak"] < MIN_AUDIO_PEAK:
                        problems.append("directa audio: se reproduce pero a la salida llega silencio")
                page.screenshot(path=str(shots / ("juego%s.png" % suffix)))

                framed = context.new_page()
                watch(framed, problems, "iframe")
                framed.goto(LOCAL_PREFIXES[1] + "index.html")
                frame = framed.frame_locator("iframe")
                try:
                    frame.locator("#boot-status").wait_for(state="hidden", timeout=60000)
                except Exception:  # noqa: BLE001
                    problems.append("iframe el motor no arranco")
                framed.wait_for_timeout(WAIT_MS)
                framed.screenshot(path=str(shots / "iframe.png"))
                if not touch:
                    check_context_lost(context, problems)
                browser.close()
        finally:
            game_server.shutdown()
            host_server.shutdown()
    for line in problems:
        print("FALLO " + line)
    print("web_smoke: %d problema(s)" % len(problems))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
