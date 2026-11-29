class_name TouchLayoutEditor
extends Control
## Editor de la distribución táctil (Opciones › Controles › Celular): se ven todos los botones,
## también los contextuales, y se arrastran con el dedo o el ratón. Con teclado o mando, Tab
## elige un botón, las flechas lo mueven e Intro lo suelta. Un botón solo se queda donde cabe:
## dentro del área segura, fuera del centro libre y de la franja central y sin pisar a otro; si
## no, vuelve a su sitio. Cada cambio se guarda en los ajustes (validados); «Restablecer» vuelve
## a la distribución de fábrica. Los indicadores del arma y del lanzable no se mueven.

signal closed

## Paso de las flechas (fracción del lado corto).
const KEY_STEP: float = 0.02
const ZONE_COLOR: Color = Color(0.702, 0.071, 0.106, 0.08)

var layout: TouchLayout = null

var _buttons: Dictionary = {}
var _weapon_view: TouchIndicator = null
var _throwable_view: TouchIndicator = null
var _title: Label = null
var _status: Label = null
var _menu: MenuList = null
var _done_item: MenuItem = null
## Botón que se arrastra o se mueve con las flechas ("" = ninguno).
var _selected: String = ""
var _dragging: bool = false
## Dedo que arrastra (-1 = el ratón).
var _pointer: int = -1
var _grab_offset: Vector2 = Vector2.ZERO
var _drag_center: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for id: String in TouchLayout.KINDS:
		var button := TouchButton.new()
		button.icon_id = id
		add_child(button)
		_buttons[id] = button
	_weapon_view = TouchIndicator.new()
	_weapon_view.modulate.a = 0.6
	add_child(_weapon_view)
	_throwable_view = TouchIndicator.new()
	_throwable_view.modulate.a = 0.6
	add_child(_throwable_view)
	_title = MenuStyle.label("", MenuStyle.ITEM_SIZE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_title)
	_status = MenuStyle.label("", MenuStyle.SMALL_SIZE, MenuStyle.TEXT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_menu = MenuList.new()
	add_child(_menu)
	_menu.add_item(tr("option_touch_reset"), reset)
	_done_item = _menu.add_item(tr("touch_editor_done"), close)
	_menu.back_requested.connect(close)
	resized.connect(_layout)


func open() -> void:
	visible = true
	_selected = ""
	_dragging = false
	_status.text = ""
	_layout()
	_menu.focus_quietly(_done_item)


func close() -> void:
	if not visible:
		return
	visible = false
	_dragging = false
	_selected = ""
	closed.emit()


## Vuelve a la distribución de fábrica.
func reset() -> void:
	Settings.reset_touch_layout()
	_selected = ""
	_layout()
	_status.text = tr("touch_layout_reset_done")


# --- Entrada -------------------------------------------------------------------------------


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_press(touch.index, touch.position)
		elif touch.index == _pointer:
			_release()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _pointer:
			_move(drag.position)
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_press(-1, button.position)
		elif _pointer == -1:
			_release()
	elif event is InputEventMouseMotion and _dragging and _pointer == -1:
		var motion: InputEventMouseMotion = event
		_move(motion.position)


## Teclado y mando: Tab elige el siguiente botón, las flechas lo mueven e Intro o Esc lo sueltan
## (sin botón elegido, Esc cierra el editor desde la lista).
func _input(event: InputEvent) -> void:
	if not visible or _dragging:
		return
	if event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		var step := -1 if event.is_action_pressed("ui_focus_prev") else 1
		_select_next(step)
		get_viewport().set_input_as_handled()
		return
	if _selected.is_empty():
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_select("")
		get_viewport().set_input_as_handled()
		return
	var direction := Vector2.ZERO
	if event.is_action_pressed("ui_left", true):
		direction = Vector2.LEFT
	elif event.is_action_pressed("ui_right", true):
		direction = Vector2.RIGHT
	elif event.is_action_pressed("ui_up", true):
		direction = Vector2.UP
	elif event.is_action_pressed("ui_down", true):
		direction = Vector2.DOWN
	if direction != Vector2.ZERO:
		var center: Vector2 = layout.centers[_selected]
		_try_place(_selected, center + direction * layout.short_side * KEY_STEP)
		get_viewport().set_input_as_handled()


func _press(pointer: int, at: Vector2) -> void:
	if layout == null or _dragging:
		return
	var all: Array[String] = []
	all.assign(TouchLayout.KINDS.keys())
	var id := layout.button_at(at, all)
	if id.is_empty():
		return
	_select(id)
	_dragging = true
	_pointer = pointer
	var center: Vector2 = layout.centers[id]
	_grab_offset = center - at
	_drag_center = center
	accept_event()


func _move(at: Vector2) -> void:
	if not _dragging:
		return
	_drag_center = at + _grab_offset
	var button := _buttons[_selected] as TouchButton
	var radius: float = layout.visible_radii[_selected]
	button.place(_drag_center, radius)
	button.warning = not layout.allows(_selected, _drag_center)
	accept_event()


func _release() -> void:
	if not _dragging:
		return
	_dragging = false
	_pointer = -1
	(_buttons[_selected] as TouchButton).warning = false
	_try_place(_selected, _drag_center)
	accept_event()


## Guarda la posición si el botón cabe ahí; si no, vuelve a la suya y lo explica.
func _try_place(id: String, center: Vector2) -> bool:
	if not layout.allows(id, center):
		_status.text = tr("touch_editor_blocked")
		_layout()
		return false
	Settings.set_touch_position(id, layout.fraction_of(center))
	_status.text = tr("touch_editor_saved")
	_layout()
	return true


func _select_next(step: int) -> void:
	var ids: Array = TouchLayout.KINDS.keys()
	var index := ids.find(_selected)
	index = posmod(index + step, ids.size()) if index >= 0 else (0 if step > 0 else ids.size() - 1)
	_select(str(ids[index]))


func _select(id: String) -> void:
	_selected = id
	for other: String in _buttons:
		(_buttons[other] as TouchButton).toggled = other == id


# --- Distribución --------------------------------------------------------------------------


func _layout() -> void:
	if not is_inside_tree():
		return
	layout = TouchMetrics.layout_for(self, Settings.get_touch_layout())
	var portrait := size.y > size.x
	var text := TouchMetrics.text_size_for(self, 16)
	for id: String in _buttons:
		var button := _buttons[id] as TouchButton
		var center: Vector2 = layout.centers[id]
		var radius: float = layout.visible_radii[id]
		var name_key: String = TouchControls.NAME_KEYS[id]
		button.text_size = text
		button.caption_bounds = layout.safe
		button.place(center, radius)
		button.set_caption(tr(name_key))
		button.toggled = id == _selected
		button.shown = not portrait
		button.snap()
	_weapon_view.text_size = TouchMetrics.text_size_for(self, 20)
	_weapon_view.place(layout.weapon_rect)
	_weapon_view.show_content(tr("touch_weapon"))
	_weapon_view.visible = not portrait
	_throwable_view.text_size = TouchMetrics.text_size_for(self, 20)
	_throwable_view.place(layout.throwable_rect)
	_throwable_view.show_content(tr("touch_throwable"))
	_throwable_view.visible = not portrait
	var free := layout.center_free_rect()
	var column := free.grow_individual(-layout.gap, 0.0, -layout.gap, 0.0)
	var title_size := TouchMetrics.text_size_for(self, MenuStyle.ITEM_SIZE + 4)
	_title.add_theme_font_size_override("font_size", title_size)
	_title.text = (
		tr("touch_editor_portrait")
		if portrait
		else "%s\n%s" % [tr("option_touch_edit").to_upper(), tr("touch_editor_hint")]
	)
	var area := column if not portrait else Rect2(Vector2.ZERO, size).grow(-layout.gap)
	_title.position = Vector2(area.position.x, layout.safe.position.y)
	_title.size = Vector2(area.size.x, 0.0)
	_status.add_theme_font_size_override("font_size", TouchMetrics.text_size_for(self, 14))
	_status.position = Vector2(area.position.x, layout.screen.size.y * 0.62)
	_status.size = Vector2(area.size.x, 0.0)
	_menu.custom_minimum_size = Vector2(minf(area.size.x, 360.0), 0.0)
	_menu.size = _menu.get_combined_minimum_size()
	_menu.position = Vector2(
		area.get_center().x - _menu.size.x * 0.5, layout.safe.end.y - _menu.size.y
	)
	queue_redraw()


## Fondo oscuro y, encima, las zonas donde no puede ir un botón (centro libre y franja
## central), muy tenues.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MenuStyle.PAGE_SHADE)
	if layout == null or size.y > size.x:
		return
	draw_rect(layout.center_free_rect(), ZONE_COLOR)
	var band := layout.band_rect()
	var free := layout.center_free_rect()
	draw_rect(Rect2(band.position, Vector2(free.position.x, band.size.y)), ZONE_COLOR)
	draw_rect(
		Rect2(Vector2(free.end.x, band.position.y), Vector2(band.end.x - free.end.x, band.size.y)),
		ZONE_COLOR
	)
