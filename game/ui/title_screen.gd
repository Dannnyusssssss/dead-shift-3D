class_name TitleScreen
extends Control
## Pantalla de inicio: el pasillo en vivo de fondo (o su imagen fija si el equipo no da), el
## nombre del juego arriba a la izquierda, la lista abajo a la izquierda (CONTINUAR con la fecha
## del autoguardado si hay partida, NUEVA PARTIDA, OPCIONES, CRÉDITOS y SALIR fuera del
## navegador) y el pie abajo a la derecha (Privacidad · Términos · versión). En vertical, el pie
## pasa debajo de la lista. NUEVA PARTIDA pide confirmación si se perdería la partida guardada
## y luego la dificultad. Suena un fondo grave (canal de ambiente).

signal continue_requested
signal new_game_requested(difficulty_id: String)

## Imagen fija del fondo para equipos que no pueden con la escena en vivo (render propio).
const STILL_PATH: String = "res://assets/generated/ui/title_still.jpg"
## Fondo grave de la pantalla de inicio (el ambiente de la planta baja).
const AMBIENCE: String = "amb_ground"
## Segundos con la linterna apagada antes del corte a negro al empezar una partida.
const CUT_HOLD: float = 0.35
## Ancho de la lista (unidades del marco): el normal y el mínimo si el pie le quita sitio.
const LIST_WIDTH: float = 340.0
const MIN_LIST_WIDTH: float = 220.0
## Ancho máximo de la línea de estado.
const STATUS_WIDTH: float = 560.0

## Verdadero si en esta sesión ya hubo que pasar a la imagen fija (no se vuelve a intentar).
static var use_still: bool = false
## Verdadero mientras se ve la pantalla de inicio: funciona en vertical y el aviso de girar el
## celular no la tapa.
static var portrait_ok: bool = false

var _backdrop: TitleBackdrop = null
var _still: TextureRect = null
var _frame: MenuFrame = null
var _header: TitleHeader = null
var _status: Label = null
var _message: String = ""
var _list: MenuList = null
var _continue: MenuItem = null
var _saved_note: Label = null
var _new_game: MenuItem = null
var _options_item: MenuItem = null
var _credits_item: MenuItem = null
var _difficulties: MenuList = null
var _difficulty_note: Label = null
var _difficulty_ids: Dictionary = {}
var _footer: HBoxContainer = null
var _options: OptionsMenu = null
var _credits: CreditsView = null
var _page: TextPageView = null
var _confirm: ConfirmDialog = null
var _black: ColorRect = null
var _fade: Tween = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still = TextureRect.new()
	_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.visible = false
	add_child(_still)
	_frame = MenuFrame.new()
	add_child(_frame)
	_header = TitleHeader.new()
	_frame.content.add_child(_header)
	_status = MenuStyle.label("", MenuStyle.SMALL_SIZE, MenuStyle.TEXT_DIM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frame.content.add_child(_status)
	_build_list()
	_build_difficulties()
	_build_footer()
	_build_overlays()
	_frame.layout_changed.connect(_layout)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Muestra la pantalla: fondo, datos al día y entrada con fundido y cascada.
func open() -> void:
	visible = true
	portrait_ok = true
	_ensure_backdrop()
	AudioDirector.stop_music()
	AudioDirector.set_ambience(AMBIENCE, true)
	refresh()
	_black.color.a = 1.0
	_fade_black(0.0)
	_list.reveal()


## Esconde la pantalla y quita el fondo en vivo (la partida usa su propia escena).
func close() -> void:
	visible = false
	portrait_ok = false
	if _backdrop != null:
		_backdrop.queue_free()
		_backdrop = null
	Settings.apply_quality()


## Al empezar una partida nueva: la linterna se apaga de golpe y corte a negro.
func cut_to_black() -> void:
	if _backdrop != null:
		_backdrop.cut()
	await get_tree().create_timer(CUT_HOLD).timeout
	if _fade != null:
		_fade.kill()
	_black.color.a = 1.0


## Funde a negro (al continuar una partida).
func fade_to_black() -> void:
	await _fade_black(1.0).finished


## Fundido del negro hacia «alpha»; corta el que estuviera en curso.
func _fade_black(alpha: float) -> Tween:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_black, "color:a", alpha, MenuStyle.FADE)
	return _fade


## Pone al día la lista (CONTINUAR solo con partida guardada) y la línea de estado.
func refresh() -> void:
	var has_save := SaveStore.has_game()
	_continue.visible = has_save
	_saved_note.text = saved_label(SaveStore.game_saved_unix()) if has_save else ""
	(_saved_note.get_parent() as Control).visible = not _saved_note.text.is_empty()
	_show_difficulties(false)
	_update_status()
	_list.focus_first()


## Mensaje breve en la línea de estado (partida ilegible, datos borrados).
func show_message(text_value: String) -> void:
	_message = text_value
	_update_status()


## «Autoguardado: 28/11/2026 21:40» en la hora local, o vacío si no se sabe.
static func saved_label(unix_time: int) -> String:
	if unix_time <= 0:
		return ""
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var local := Time.get_datetime_dict_from_unix_time(unix_time + bias * 60)
	var stamp := (
		"%02d/%02d/%d %02d:%02d"
		% [local["day"], local["month"], local["year"], local["hour"], local["minute"]]
	)
	return String(TranslationServer.translate("start_saved_at")) % stamp


func _build_list() -> void:
	_list = MenuList.new()
	_frame.content.add_child(_list)
	_continue = _list.add_item(tr("start_continue"), func() -> void: continue_requested.emit())
	_saved_note = _list.add_note("")
	_new_game = _list.add_item(tr("start_new_game"), _on_new_game)
	_options_item = _list.add_item(tr("options_title"), _on_options)
	_credits_item = _list.add_item(tr("credits_button"), _on_credits)
	var leave := _list.add_item(tr("start_exit"), func() -> void: get_tree().quit())
	leave.visible = not OS.has_feature("web")
	_list.minimum_size_changed.connect(_layout)


func _build_difficulties() -> void:
	_difficulties = MenuList.new()
	_difficulties.visible = false
	_frame.content.add_child(_difficulties)
	_difficulties.add_note(tr("start_choose_difficulty").to_upper())
	for difficulty: DifficultyData in GameState.CATALOG.difficulties:
		var item := _difficulties.add_item(
			tr(difficulty.name_key), _on_difficulty.bind(difficulty.id)
		)
		_difficulty_ids[item] = difficulty
	_difficulties.add_item(tr("menu_back"), refresh)
	_difficulty_note = _difficulties.add_note("")
	_difficulties.back_requested.connect(refresh)
	_difficulties.minimum_size_changed.connect(_layout)


## Pie: Privacidad · Términos · versión.
func _build_footer() -> void:
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 0)
	_footer.alignment = BoxContainer.ALIGNMENT_END
	_frame.content.add_child(_footer)
	_credits = CreditsView.new()
	_page = TextPageView.new()
	var privacy := _footer_link(
		tr("start_privacy"), _page.open.bind("privacy_title", TextPageView.PRIVACY_KEYS)
	)
	_footer.add_child(MenuStyle.label("·", MenuStyle.SMALL_SIZE, MenuStyle.TEXT_DIM))
	var terms := _footer_link(
		tr("start_terms"), _page.open.bind("terms_title", TextPageView.TERMS_KEYS)
	)
	_footer.add_child(MenuStyle.label("·", MenuStyle.SMALL_SIZE, MenuStyle.TEXT_DIM))
	var version := MenuStyle.label(
		tr("start_version") % Meta.GAME_VERSION, MenuStyle.SMALL_SIZE, MenuStyle.TEXT_DIM
	)
	version.custom_minimum_size.x = 0.0
	var version_box := MarginContainer.new()
	version_box.add_theme_constant_override("margin_left", int(MenuStyle.ROW_PADDING))
	version_box.add_theme_constant_override("margin_right", int(MenuStyle.ROW_PADDING))
	version_box.add_child(version)
	_footer.add_child(version_box)
	_page.closed.connect(
		func() -> void:
			_frame.visible = true
			var back_to := terms if _page.get_meta("terms", false) else privacy
			back_to.grab_focus()
	)
	privacy.pressed.connect(func() -> void: _page.set_meta("terms", false))
	terms.pressed.connect(func() -> void: _page.set_meta("terms", true))


func _footer_link(text_value: String, action: Callable) -> MenuItem:
	var link := MenuItem.new()
	link.setup(text_value)
	link.text = text_value
	MenuStyle.style_flat_button(link, MenuStyle.SMALL_SIZE, MenuStyle.TEXT_DIM)
	# En minúsculas, sin el espacio entre letras de los ítems, y en una sola línea.
	link.remove_theme_font_override("font")
	link.autowrap_mode = TextServer.AUTOWRAP_OFF
	link.add_theme_color_override("font_focus_color", MenuStyle.TEXT)
	link.add_theme_color_override("font_hover_color", MenuStyle.TEXT)
	var underline := StyleBoxFlat.new()
	underline.draw_center = false
	underline.border_color = MenuStyle.ACCENT
	underline.border_width_bottom = 2
	underline.content_margin_left = MenuStyle.ROW_PADDING
	underline.content_margin_right = MenuStyle.ROW_PADDING
	link.add_theme_stylebox_override("focus", underline)
	link.pressed.connect(
		func() -> void:
			AudioDirector.play(MenuStyle.SOUND_CONFIRM)
			_frame.visible = false
			action.call()
	)
	_footer.add_child(link)
	return link


func _build_overlays() -> void:
	_options = OptionsMenu.new()
	_options.allow_delete_data = true
	add_child(_options)
	_options.closed.connect(
		func() -> void:
			_frame.visible = true
			refresh()
			_list.focus_quietly(_options_item)
	)
	_options.data_deleted.connect(func() -> void: show_message(tr("start_deleted")))
	add_child(_credits)
	add_child(_page)
	_credits.closed.connect(
		func() -> void:
			_frame.visible = true
			_list.focus_quietly(_credits_item)
	)
	_confirm = ConfirmDialog.new()
	add_child(_confirm)
	_confirm.confirmed.connect(
		func() -> void:
			_frame.visible = true
			_show_difficulties(true)
	)
	_confirm.cancelled.connect(
		func() -> void:
			_frame.visible = true
			_list.focus_quietly(_new_game)
	)
	_black = ColorRect.new()
	_black.color = Color(0.0, 0.0, 0.0, 0.0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)


func _ensure_backdrop() -> void:
	if use_still:
		_show_still()
		return
	if _backdrop != null:
		return
	_backdrop = TitleBackdrop.new()
	_backdrop.fallback_requested.connect(_on_fallback)
	add_child(_backdrop)


func _on_fallback() -> void:
	use_still = true
	if _backdrop != null:
		_backdrop.queue_free()
		_backdrop = null
	_show_still()


func _show_still() -> void:
	if _still.texture == null and ResourceLoader.exists(STILL_PATH):
		_still.texture = load(STILL_PATH) as Texture2D
	_still.visible = true


func _update_status() -> void:
	var lines: Array[String] = []
	if not _message.is_empty():
		lines.append(_message)
	var best := _best_text()
	if not best.is_empty():
		lines.append(best)
	if Config.is_software_render():
		lines.append(tr("start_software_render"))
	_status.text = "\n".join(lines)
	_status.visible = not lines.is_empty()
	_layout()


## «Mejor nota en este dispositivo: Fácil A · Medio B» con las dificultades que tengan nota.
func _best_text() -> String:
	var grades := SaveStore.load_best_all()
	var parts: Array[String] = []
	for difficulty: DifficultyData in GameState.CATALOG.difficulties:
		if grades.has(difficulty.id):
			parts.append("%s %s" % [tr(difficulty.name_key), grades[difficulty.id]])
	if parts.is_empty():
		return ""
	return "%s %s" % [tr("start_best_grade"), " · ".join(parts)]


## Cambia entre la lista principal y la elección de dificultad.
func _show_difficulties(choosing: bool) -> void:
	_list.visible = not choosing
	_difficulties.visible = choosing
	_layout()
	if choosing:
		_difficulties.focus_first()
		_difficulties.reveal()


func _on_new_game() -> void:
	if SaveStore.has_game():
		# La pregunta se lee sola: la lista de detrás se esconde mientras dura.
		_frame.visible = false
		_confirm.ask(tr("start_new_game_warning"), tr("start_new_game"), false)
		return
	_show_difficulties(true)


func _on_difficulty(difficulty_id: String) -> void:
	new_game_requested.emit(difficulty_id)


## Las páginas a pantalla completa tapan la lista: mientras se ven, solo queda el fondo.
func _on_options() -> void:
	_frame.visible = false
	_options.open()


func _on_credits() -> void:
	_frame.visible = false
	_credits.open_credits()


## Descripción corta de la dificultad con el foco, bajo la lista.
func _on_focus_changed(control: Control) -> void:
	if not _difficulties.visible or control == null:
		return
	var difficulty := _difficulty_ids.get(control) as DifficultyData
	_difficulty_note.text = tr(difficulty.description_key) if difficulty != null else ""


## Coloca título, estado, lista y pie según el tamaño. La lista y el pie van abajo; en vertical
## (o si a lo ancho chocarían) el pie va bajo la lista. El título se encoge hasta caber sobre la
## lista; la línea de estado va bajo el título o, si no cabe, a la derecha encima del pie. En
## pantallas muy bajas (celular en horizontal eligiendo dificultad) el título se oculta: el
## encabezado de la lista hace de título.
func _layout() -> void:
	if _frame == null or _footer == null:
		return
	var area := _frame.content.size
	var margin := maxf(_frame.size.x * MenuStyle.SIDE_MARGIN, 16.0)
	var top := maxf(area.y * 0.07, 12.0)
	var gap := 12.0
	var list := _difficulties if _difficulties.visible else _list
	var list_left := margin - MenuStyle.ROW_PADDING
	var list_width := minf(area.x - margin * 2.0 + MenuStyle.ROW_PADDING, LIST_WIDTH)
	var footer_size := _footer.get_combined_minimum_size()
	var footer_left := area.x - (margin - MenuStyle.ROW_PADDING) - footer_size.x
	var stacked := (
		MenuStyle.is_portrait(_frame.size) or footer_left - gap < list_left + _needed_width(list)
	)
	if not stacked:
		list_width = minf(list_width, footer_left - gap - list_left)
	# Pie y listas van anclados abajo y crecen hacia arriba: si su alto cambia (textos que se
	# ajustan de línea más tarde), el borde de abajo no se mueve.
	var bottom := top * 0.6
	if stacked:
		_anchor_bottom_left(_footer, list_left, bottom, 0.0)
		bottom += footer_size.y + 8.0
	else:
		_footer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_footer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_footer.offset_right = -(margin - MenuStyle.ROW_PADDING)
		_footer.offset_bottom = -bottom
		_footer.offset_left = _footer.offset_right
		_footer.offset_top = _footer.offset_bottom
	for each: MenuList in [_list, _difficulties]:
		_anchor_bottom_left(each, list_left, bottom, list_width)
	var list_top := area.y - bottom - _list_height(list, list_width)
	var list_right := list_left + list_width + gap
	_place_header_and_status(area, margin, top, list_top - gap, list_right, stacked, footer_size)


## Título y línea de estado en el hueco de arriba (hasta «space_end»).
## «list_right»: borde derecho de la lista (la línea de estado a la derecha empieza después).
func _place_header_and_status(
	area: Vector2,
	margin: float,
	top: float,
	space_end: float,
	list_right: float,
	stacked: bool,
	footer: Vector2
) -> void:
	var text_width := minf(area.x - margin * 2.0, STATUS_WIDTH)
	var status_height := 0.0
	if _status.visible:
		_status.custom_minimum_size = Vector2(text_width, 0.0)
		status_height = _status.get_combined_minimum_size().y + 12.0
	var room := space_end - top
	var header_width := area.x - margin * 2.0
	var status_right := false
	_header.visible = _header.fit(header_width, area.y, room - status_height)
	if not _header.visible and status_height > 0.0 and not stacked:
		# Con la línea de estado a la derecha, encima del pie, el título tiene todo el hueco.
		status_right = true
		_header.visible = _header.fit(header_width, area.y, room)
	_header.position = Vector2(margin, top)
	if not status_right:
		var below := top + (_header.size.y + 12.0 if _header.visible else 0.0)
		_status.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_status.grow_horizontal = Control.GROW_DIRECTION_END
		_status.grow_vertical = Control.GROW_DIRECTION_END
		_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_status.position = Vector2(margin, below)
		_status.size = Vector2(text_width, 0.0)
		return
	# A la derecha, anclada justo encima del pie y creciendo hacia arriba (si pasa de línea más
	# tarde, nunca baja sobre el pie).
	var right_width := minf(text_width, area.x - margin - list_right)
	_status.custom_minimum_size = Vector2(right_width, 0.0)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_status.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_status.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_status.offset_right = -margin
	_status.offset_left = -margin - right_width
	_status.offset_bottom = -(top * 0.6 + footer.y + 8.0)
	_status.offset_top = _status.offset_bottom


## Alto de una lista con el ancho dado (los textos largos pasan de línea).
static func _list_height(list: MenuList, width: float) -> float:
	list.custom_minimum_size.x = width
	return list.get_combined_minimum_size().y


## Ancho mínimo para que ninguna palabra de la lista se parta: el del ítem más ancho de una sola
## palabra más el margen de la fila, o el de la lista estrecha por defecto.
static func _needed_width(list: MenuList) -> float:
	var needed := MIN_LIST_WIDTH
	for child: Node in list.get_children():
		var item := child as MenuItem
		if item == null or not item.visible:
			continue
		var font := item.get_theme_font("font")
		var font_size := item.get_theme_font_size("font_size")
		for word: String in item.text.split(" ", false):
			var width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			needed = maxf(needed, width + MenuStyle.ROW_PADDING * 2.0)
	return needed


## Ancla «control» abajo a la izquierda, a «left» del borde y «bottom» del pie, creciendo hacia
## arriba y con ancho mínimo «width» (0 = el suyo).
static func _anchor_bottom_left(control: Control, left: float, bottom: float, width: float) -> void:
	control.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN
	control.custom_minimum_size.x = width
	control.offset_left = left
	control.offset_right = left
	control.offset_bottom = -bottom
	control.offset_top = -bottom
