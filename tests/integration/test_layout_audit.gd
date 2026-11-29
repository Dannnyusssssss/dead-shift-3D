extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Detector de maquetación: abre cada pantalla de menús en varios tamaños de pantalla (en
## píxeles CSS: celular en vertical y en horizontal, 1280×720, 1920×1080 y 2400×1080) y
## comprueba que ningún texto ni botón se sale de la pantalla (o, dentro de una lista con
## desplazamiento, de su ancho), que dos textos no se pisan y que ninguna palabra se parte por
## falta de ancho. Las secciones de Opciones se abren también como las abre el jugador (primero
## la lista de secciones y, unos fotogramas después, la sección). La escala del lienzo es la del
## proyecto (base 1280×720, «expand»): la maquetación solo depende del tamaño en píxeles CSS.

## Tamaños en píxeles CSS (con densidad 1 la maquetación es la misma que con cualquier otra).
const SIZES: Dictionary = {
	"vertical 360x800": Vector2i(360, 800),
	"vertical 412x915": Vector2i(412, 915),
	"horizontal 800x360": Vector2i(800, 360),
	"1280x720": Vector2i(1280, 720),
	"1920x1080": Vector2i(1920, 1080),
	"2400x1080": Vector2i(2400, 1080),
}
## Pantallas de partida: en vertical la partida tapa todo con el aviso de girar el celular.
const LANDSCAPE_ONLY: Array[String] = ["pausa", "fin"]
## Margen de tolerancia (unidades de la interfaz) para bordes que se tocan.
const TOLERANCE: float = 1.5
const BASE: Vector2 = Vector2(1280.0, 720.0)
## Márgenes simulados: ninguno, muesca a la izquierda o a la derecha con barra de gestos.
const TOUCH_INSETS: Array = [
	[0.0, 0.0, 0.0, 0.0],
	[0.05, 0.0, 0.0, 0.04],
	[0.0, 0.02, 0.05, 0.05],
]

var _saved_settings: Dictionary = {}


func before_each() -> void:
	_saved_settings = SaveStore.load_settings()


func after_each() -> void:
	for key: String in _saved_settings:
		Settings.set_value(key, _saved_settings[key])
	InputRouter.menu_open = false
	InputRouter.gameplay_active = false


## Ventana de pruebas con el tamaño y la escala del lienzo de una pantalla real de «css» px.
func _host(css: Vector2i) -> SubViewport:
	var host := SubViewport.new()
	host.disable_3d = true
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.size = css
	var factor := minf(css.x / BASE.x, css.y / BASE.y)
	host.size_2d_override = Vector2i(roundi(css.x / factor), roundi(css.y / factor))
	host.size_2d_override_stretch = true
	add_child_autofree(host)
	return host


func _settle() -> void:
	for _frame: int in 4:
		await get_tree().process_frame


# --- Pantallas ---------------------------------------------------------------------------


func _open_title(host: SubViewport, choosing: bool) -> Control:
	var title := TitleScreen.new()
	host.add_child(title)
	title.visible = true
	title._continue.visible = true
	title._saved_note.text = TitleScreen.saved_label(1795000000)
	(title._saved_note.get_parent() as Control).visible = true
	title.show_message(tr("start_best_grade") + " " + tr("difficulty_normal") + " A")
	if choosing:
		title._show_difficulties(true)
	return title


func _open_options(host: SubViewport, section: String) -> Control:
	var menu := OptionsMenu.new()
	menu.allow_delete_data = true
	host.add_child(menu)
	menu.open()
	if not section.is_empty():
		menu._open_section(section)
	return menu


## Como lo hace el jugador: la lista de secciones y, unos fotogramas después, la sección.
func _open_options_after_root(host: SubViewport, section: String) -> Control:
	var menu := OptionsMenu.new()
	menu.allow_delete_data = true
	host.add_child(menu)
	menu.open()
	await _settle()
	menu._open_section(section)
	return menu


func _open_page(host: SubViewport) -> Control:
	var page := TextPageView.new()
	host.add_child(page)
	page.open("privacy_title", TextPageView.PRIVACY_KEYS)
	return page


func _open_credits(host: SubViewport) -> Control:
	var credits := CreditsView.new()
	host.add_child(credits)
	credits.open_credits()
	return credits


func _open_confirm(host: SubViewport) -> Control:
	var confirm := ConfirmDialog.new()
	host.add_child(confirm)
	confirm.ask(tr("options_delete_final"), tr("options_delete_accept"), true)
	return confirm


func _open_pause(host: SubViewport) -> Control:
	var pause := PauseMenu.new()
	host.add_child(pause)
	pause._on_paused_changed(true)
	return pause


func _open_end(host: SubViewport) -> Control:
	var end := EndScreen.new()
	host.add_child(end)
	end.show_result(RunStats.new(), true)
	return end


## Nombre de la pantalla -> función que la abre en la ventana dada.
func _screens() -> Dictionary:
	var screens := {
		"inicio": _open_title.bind(false),
		"dificultad": _open_title.bind(true),
		"opciones": _open_options.bind(""),
		"créditos": _open_credits,
		"privacidad": _open_page,
		"confirmación": _open_confirm,
		"pausa": _open_pause,
		"fin": _open_end,
	}
	for section: Array in OptionsMenu.SECTIONS:
		var key: String = section[0]
		screens["opciones › " + key] = _open_options.bind(key)
		screens["opciones › " + key + " (tras la raíz)"] = _open_options_after_root.bind(key)
	return screens


# --- Comprobaciones ----------------------------------------------------------------------


func test_screens_fit_every_size() -> void:
	var screens := _screens()
	var failures: Array[String] = []
	for size_name: String in SIZES:
		var css: Vector2i = SIZES[size_name]
		for screen_name: String in screens:
			if css.y > css.x and LANDSCAPE_ONLY.has(screen_name):
				continue
			var host := _host(css)
			var opener: Callable = screens[screen_name]
			var root: Control = await opener.call(host)
			await _settle()
			for problem: String in audit(root, Rect2(Vector2.ZERO, host.get_visible_rect().size)):
				failures.append("%s · %s: %s" % [size_name, screen_name, problem])
			host.queue_free()
	assert_eq(failures.size(), 0, "\n".join(failures.slice(0, 40)))


## Problemas de maquetación de las piezas visibles de «root» dentro de «screen».
static func audit(root: Control, screen: Rect2) -> Array[String]:
	var problems: Array[String] = []
	var pieces: Array[Control] = []
	_collect(root, pieces)
	for piece: Control in pieces:
		var rect := piece.get_global_rect()
		var bounds := _allowed(piece, screen)
		if not _inside(rect, bounds):
			problems.append("«%s» se sale (%s fuera de %s)" % [_name(piece), rect, bounds])
		var word := _broken_word(piece)
		if not word.is_empty():
			problems.append("«%s» parte la palabra «%s»" % [_name(piece), word])
	for i: int in pieces.size():
		for j: int in range(i + 1, pieces.size()):
			var a := pieces[i]
			var b := pieces[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			var shown_a := _shrunk(_shown_rect(a))
			var shown_b := _shrunk(_shown_rect(b))
			if shown_a.has_area() and shown_b.has_area() and shown_a.intersects(shown_b):
				problems.append(
					"«%s» pisa «%s» %s %s" % [_name(a), _name(b), _shown_rect(a), _shown_rect(b)]
				)
	return problems


## Piezas con texto o tocables que se ven ahora.
static func _collect(node: Node, out: Array[Control]) -> void:
	var control := node as Control
	if control != null and not control.is_visible_in_tree():
		return
	if control != null and _is_piece(control):
		out.append(control)
	for child: Node in node.get_children():
		_collect(child, out)


static func _is_piece(control: Control) -> bool:
	if control is Label:
		return not (control as Label).text.strip_edges().is_empty()
	if control is Button:
		return true
	return control is RichTextLabel


## Zona donde debe caber una pieza: la pantalla, y dentro de una lista con desplazamiento el
## ancho de la lista (en vertical puede salirse: se desplaza).
static func _allowed(piece: Control, screen: Rect2) -> Rect2:
	var bounds := screen
	var node := piece.get_parent()
	while node != null:
		var scroll := node as ScrollContainer
		if scroll != null:
			var area := scroll.get_global_rect()
			bounds = Rect2(area.position.x, -INF, area.size.x, INF)
			if not _inside(area, screen):
				bounds = Rect2(screen.position.x, -INF, 0.0, INF)
			break
		node = node.get_parent()
	return bounds


static func _inside(rect: Rect2, bounds: Rect2) -> bool:
	if bounds.size.y == INF:
		return (
			rect.position.x >= bounds.position.x - TOLERANCE
			and rect.end.x <= bounds.position.x + bounds.size.x + TOLERANCE
		)
	return bounds.grow(TOLERANCE).encloses(rect)


## Rectángulo encogido por la tolerancia (vacío si es más pequeño que ella).
static func _shrunk(rect: Rect2) -> Rect2:
	if rect.size.x <= TOLERANCE * 2.0 or rect.size.y <= TOLERANCE * 2.0:
		return Rect2()
	return rect.grow(-TOLERANCE)


## Parte de la pieza a la vista: dentro de una lista con desplazamiento, recortada a la lista.
static func _shown_rect(piece: Control) -> Rect2:
	var rect := piece.get_global_rect()
	var node := piece.get_parent()
	while node != null:
		var scroll := node as ScrollContainer
		if scroll != null:
			rect = rect.intersection(scroll.get_global_rect())
		node = node.get_parent()
	return rect


## Primera palabra que no cabe entera en el ancho del texto (se partiría), o "".
static func _broken_word(piece: Control) -> String:
	var text := ""
	var width := piece.size.x
	if piece is Label:
		var label := piece as Label
		if label.autowrap_mode != TextServer.AUTOWRAP_WORD_SMART:
			return ""
		text = label.text
	elif piece is Button:
		var button := piece as Button
		if button.autowrap_mode != TextServer.AUTOWRAP_WORD_SMART:
			return ""
		text = button.text
		var box := button.get_theme_stylebox("normal")
		width -= box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	else:
		return ""
	var font := piece.get_theme_font("font")
	var font_size := piece.get_theme_font_size("font_size")
	for word: String in text.split(" ", false):
		var word_width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if word_width > width + TOLERANCE:
			return word
	return ""


static func _name(piece: Control) -> String:
	var text := ""
	if piece is Label:
		text = (piece as Label).text
	elif piece is Button:
		text = (piece as Button).text
	return "%s %s" % [piece.get_class(), text.left(28).replace("\n", " ")]


# --- HUD táctil ----------------------------------------------------------------------------


## Partida en táctil con todo a la vista: contextuales, objetivo, mensaje, lo recogido y el
## panel de rendimiento.
func _open_touch_hud(host: SubViewport) -> Array:
	GameState.start_new_run()
	var state := GameState.player
	state.health = 40.0
	state.inventory.add_item(GameState.items.get_item("bandage"), 2)
	state.inventory.bag.add(GameState.items.get_item("bottle"), 3)
	state.equipped().ammo_loaded = 0
	state.flashlight.on = true
	var hud := Hud.new()
	host.add_child(hud)
	var controls := TouchControls.new()
	host.add_child(controls)
	var perf := PerfOverlay.new()
	host.add_child(perf)
	# Un nombre largo bajo USAR (el botón va pegado al borde derecho).
	EventBus.interaction_prompt.emit("prompt_cameras", "")
	hud._objective.text = tr("notebook_objective") + ": " + tr("hud_none")
	hud._on_message("msg_autosaved")
	for item_id: String in ["bandage", "bottle", "pistol_ammo"]:
		hud._feed.add_entry(item_id, 2)
	return [hud, controls, perf]


func test_touch_hud_fits_every_size() -> void:
	var failures: Array[String] = []
	var was_touch := InputRouter.touch_mode
	var shown_perf := Settings.get_bool("show_performance")
	InputRouter.touch_mode = true
	Settings.set_value("show_performance", true)
	for size_name: String in SIZES:
		var css: Vector2i = SIZES[size_name]
		if css.y > css.x:
			continue
		for raw: Array in TOUCH_INSETS:
			var insets := PackedFloat32Array(raw)
			Config.simulated_insets = insets
			var host := _host(css)
			var opened := _open_touch_hud(host)
			await _settle()
			var label := "%s %s" % [size_name, raw]
			for problem: String in touch_audit(opened[0], opened[1], opened[2]):
				failures.append("%s: %s" % [label, problem])
			host.queue_free()
	Config.simulated_insets = PackedFloat32Array()
	InputRouter.touch_mode = was_touch
	Settings.set_value("show_performance", shown_perf)
	EventBus.interaction_prompt.emit("", "")
	assert_eq(failures.size(), 0, "\n".join(failures.slice(0, 40)))


## Problemas del HUD táctil: botones e indicadores fuera del 40 % central del ancho y de la
## franja central del alto, dentro del área segura, con el mínimo y la separación
## (TouchLayout); ningún texto del HUD encima de un botón o indicador; los textos dentro del
## área segura y sin pisarse entre sí.
static func touch_audit(hud: Hud, controls: TouchControls, perf: Control) -> Array[String]:
	var problems: Array[String] = []
	var layout := controls.layout
	problems.append_array(layout.problems())
	var zones: Dictionary = {}
	for id: String in controls._active:
		zones[id] = layout.touch_rect(id)
	zones["arma"] = layout.weapon_rect
	if controls._throwable_shown:
		zones["lanzable"] = layout.throwable_rect
	var pieces: Array[Control] = []
	_collect(hud, pieces)
	_collect(perf, pieces)
	var captions: Array[Control] = []
	for id: String in controls._buttons:
		var caption := (controls._buttons[id] as TouchButton).caption_label()
		if caption.is_visible_in_tree():
			captions.append(caption)
	var safe := Config.safe_rect(layout.screen.size).grow(TOLERANCE)
	for piece: Control in pieces + captions:
		var rect := _text_rect(piece)
		if not rect.has_area():
			continue
		if not safe.encloses(rect):
			problems.append("«%s» fuera del área segura %s" % [_name(piece), rect])
		for zone_name: String in zones:
			var zone: Rect2 = zones[zone_name]
			if piece in captions and piece.get_parent() == controls._buttons.get(zone_name):
				continue
			if _shrunk(rect).intersects(zone):
				problems.append("«%s» pisa el botón %s" % [_name(piece), zone_name])
	for i: int in pieces.size():
		for j: int in range(i + 1, pieces.size()):
			var a := pieces[i]
			var b := pieces[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			if _shrunk(_text_rect(a)).intersects(_shrunk(_text_rect(b))):
				problems.append("«%s» pisa «%s»" % [_name(a), _name(b)])
	return problems


## Rectángulo que ocupa el texto de una pieza (una etiqueta ancha con texto corto solo ocupa su
## texto, según su alineación).
static func _text_rect(piece: Control) -> Rect2:
	var rect := piece.get_global_rect()
	var label := piece as Label
	if label == null or label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return rect
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var scale := piece.get_global_transform().get_scale().x
	var lines := label.text.split("\n")
	var width := 0.0
	for line: String in lines:
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	width = minf(width * scale, rect.size.x)
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			rect.position.x += (rect.size.x - width) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			rect.position.x += rect.size.x - width
	rect.size.x = width
	return rect
