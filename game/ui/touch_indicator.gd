class_name TouchIndicator
extends Control
## Indicador táctil rectangular de abajo a la izquierda: el arma («Pistola 8 / 4», tocar =
## siguiente, mantener = rueda) o el lanzable (icono, cantidad y el signo de cambiar). Se dibuja
## con el mismo relleno y borde que los botones; los toques los reparte TouchControls.

var pressed: bool = false:
	set(value):
		if pressed != value:
			pressed = value
			queue_redraw()
var text_size: int = 16:
	set(value):
		text_size = value
		_label.add_theme_font_size_override("font_size", value)

var _label: Label = null
var _item_icon: ItemIcon = null
var _with_item: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.clip_text = true
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label.add_theme_color_override("font_color", MenuStyle.TEXT)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)
	_item_icon = ItemIcon.new()
	_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_icon.visible = false
	add_child(_item_icon)


func place(rect: Rect2) -> void:
	position = rect.position
	size = rect.size
	_layout_children()
	queue_redraw()


## Texto del indicador y, si se da, el icono de un objeto delante.
func show_content(text: String, item_id: String = "") -> void:
	if _label.text != text:
		_label.text = text
	var with_item := not item_id.is_empty() and ItemIcon.has_icon(item_id)
	_item_icon.visible = with_item
	if with_item and _item_icon.item_id != item_id:
		_item_icon.item_id = item_id
	if with_item != _with_item:
		_with_item = with_item
		_layout_children()


func label() -> Label:
	return _label


func _layout_children() -> void:
	var pad := size.y * 0.18
	var cycle := size.y * 0.55
	var left := pad
	if _with_item:
		var side := size.y - pad * 2.0
		_item_icon.size = Vector2.ONE * side
		_item_icon.position = Vector2(pad, pad)
		left += side + pad * 0.6
	_label.position = Vector2(left, 0.0)
	_label.size = Vector2(maxf(size.x - left - cycle - pad * 1.5, 1.0), size.y)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var shown := rect.grow(-size.y * 0.03) if pressed else rect
	var style := StyleBoxFlat.new()
	style.bg_color = TouchButton.FILL_PRESSED if pressed else TouchButton.FILL
	style.border_color = TouchButton.BORDER
	style.set_border_width_all(maxi(2, roundi(size.y * 0.03)))
	style.set_corner_radius_all(roundi(size.y * 0.5))
	draw_style_box(style, shown)
	# Signo de cambiar a la derecha: tocar pasa al siguiente.
	var side := size.y * 0.42
	TouchIcons.draw(
		self, "cycle", Vector2(size.x - size.y * 0.45, size.y * 0.5), side, MenuStyle.TEXT
	)
