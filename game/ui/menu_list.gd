class_name MenuList
extends VBoxContainer
## Lista vertical de un menú. Detrás de la fila con el foco se desliza una barra roja
## semitransparente (con un borde rojo sólido a la izquierda, para que el foco no dependa solo
## del color) que parpadea levemente al llegar y suena un «tic». El parpadeo se quita con
## «Reducir destellos» y nunca pasa de uno cada MenuStyle.FLICKER_MIN_GAP segundos. Las filas
## pueden ser ítems (MenuItem), filas de opciones o textos sueltos (notas, títulos), que nunca
## reciben el foco. Esc o el botón de cancelar del mando piden volver (back_requested).

signal back_requested

## Ancho del borde sólido de la barra.
const EDGE_WIDTH: float = 3.0

## Rectángulo actual de la barra (se anima) y su opacidad (baja durante el parpadeo).
var bar_rect: Rect2 = Rect2():
	set(value):
		bar_rect = value
		queue_redraw()
var bar_alpha: float = 1.0:
	set(value):
		bar_alpha = value
		queue_redraw()

## Fila que tiene ahora el foco (null = ninguna: la barra no se dibuja).
var _focused_row: Control = null
var _slide: Tween = null
var _flicker: Tween = null
var _last_flicker_ms: int = -100000
## Mientras es verdadero, mover el foco no suena (el foco inicial al abrir la lista).
var _quiet: bool = false


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	sort_children.connect(_snap_bar)


## Añade un ítem; al pulsarlo suena la confirmación y se llama a «action».
func add_item(text_value: String, action: Callable, danger: bool = false) -> MenuItem:
	var item := MenuItem.new()
	item.setup(text_value, danger)
	item.pressed.connect(_on_item_pressed.bind(action))
	add_child(item)
	return item


## Añade un texto que no recibe el foco (nota bajo un ítem, aviso, título de sección).
func add_note(text_value: String, color: Color = MenuStyle.TEXT_DIM) -> Label:
	var note := MenuStyle.label(text_value, MenuStyle.SMALL_SIZE, color)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_constant_override("line_spacing", 0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(MenuStyle.ROW_PADDING))
	margin.add_theme_constant_override("margin_bottom", 4)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(note)
	add_child(margin)
	return note


## Quita todas las filas.
func clear() -> void:
	_focused_row = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	queue_redraw()


## Da el foco a la primera fila que pueda tenerlo, sin sonido.
func focus_first() -> void:
	for child: Node in get_children():
		var control := _focus_target(child)
		if control != null:
			focus_quietly(control)
			return


## Da el foco a «control» sin el «tic».
func focus_quietly(control: Control) -> void:
	_quiet = true
	control.grab_focus()
	_quiet = false


## Entrada en cascada: cada fila aparece un poco después que la anterior. Con «Reducir
## movimiento», todas a la vez.
func reveal() -> void:
	var steady := Settings.get_bool("reduce_motion")
	var index := 0
	for child: Node in get_children():
		var row := child as Control
		if row == null or not row.visible:
			continue
		if steady:
			row.modulate.a = 1.0
			continue
		row.modulate.a = 0.0
		var tween := row.create_tween()
		tween.tween_interval(index * MenuStyle.CASCADE_STEP)
		tween.tween_property(row, "modulate:a", 1.0, 0.18)
		index += 1


func _on_item_pressed(action: Callable) -> void:
	AudioDirector.play(MenuStyle.SOUND_CONFIRM)
	action.call()


## Control dentro de una fila que puede recibir el foco (la propia fila o su primer hijo que
## pueda), o null.
func _focus_target(node: Node) -> Control:
	var control := node as Control
	if control == null or not control.is_visible_in_tree():
		return null
	if control.focus_mode != Control.FOCUS_NONE and not _is_disabled(control):
		return control
	for child: Node in control.get_children():
		var inner := _focus_target(child)
		if inner != null:
			return inner
	return null


static func _is_disabled(control: Control) -> bool:
	var button := control as BaseButton
	return button != null and button.disabled


## Fila de la lista (hijo directo) que contiene a «control», o null si no es de esta lista.
func _row_of(control: Control) -> Control:
	var node: Node = control
	while node != null and node.get_parent() != self:
		node = node.get_parent()
	return node as Control


func _on_focus_changed(control: Control) -> void:
	var row := _row_of(control) if control != null else null
	if row == null:
		if _focused_row != null:
			_focused_row = null
			queue_redraw()
		return
	var was_hidden := _focused_row == null
	_focused_row = row
	var target := _row_rect(row)
	if _slide != null:
		_slide.kill()
	# Con «Reducir movimiento» la barra salta a su fila sin deslizarse.
	if was_hidden or Settings.get_bool("reduce_motion"):
		bar_rect = target
		if not was_hidden and not _quiet:
			AudioDirector.play(MenuStyle.SOUND_MOVE)
	else:
		_slide = create_tween()
		_slide.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_slide.tween_property(self, "bar_rect", target, MenuStyle.BAR_SLIDE)
		if not _quiet:
			AudioDirector.play(MenuStyle.SOUND_MOVE)
	_flicker_bar()


## Parpadeo leve al llegar, si se permite y no hubo otro hace poco.
func _flicker_bar() -> void:
	if Settings.get_bool("reduce_flashes"):
		return
	var now := Time.get_ticks_msec()
	if now - _last_flicker_ms < int(MenuStyle.FLICKER_MIN_GAP * 1000.0):
		return
	_last_flicker_ms = now
	if _flicker != null:
		_flicker.kill()
	_flicker = create_tween()
	_flicker.tween_property(self, "bar_alpha", MenuStyle.FLICKER_ALPHA, MenuStyle.FLICKER_TIME)
	_flicker.tween_property(self, "bar_alpha", 1.0, MenuStyle.FLICKER_TIME)


## Tras recolocar las filas, la barra sigue a la suya sin animar.
func _snap_bar() -> void:
	if _focused_row != null and is_instance_valid(_focused_row):
		bar_rect = _row_rect(_focused_row)


func _row_rect(row: Control) -> Rect2:
	return Rect2(0.0, row.position.y, size.x, row.size.y)


## Fila con el foco ahora mismo (null = ninguna).
func focused_row() -> Control:
	return _focused_row


func _draw() -> void:
	if _focused_row == null:
		return
	var fill := MenuStyle.FOCUS_BAR
	fill.a *= bar_alpha
	draw_rect(bar_rect, fill)
	var edge := MenuStyle.ACCENT
	edge.a = bar_alpha
	draw_rect(Rect2(bar_rect.position, Vector2(EDGE_WIDTH, bar_rect.size.y)), edge)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	# Sin nadie que atienda «volver» (la lista principal del inicio), Esc no hace nada.
	if back_requested.get_connections().is_empty():
		return
	var owner_control := get_viewport().gui_get_focus_owner()
	if owner_control == null or _row_of(owner_control) == null:
		return
	get_viewport().set_input_as_handled()
	AudioDirector.play(MenuStyle.SOUND_BACK)
	back_requested.emit()
