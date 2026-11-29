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
