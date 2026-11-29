class_name TouchButton
extends Control
## Un botón táctil redondo (solo se dibuja; los toques los reparte TouchControls). Relleno `bg`
## al 35 %, borde de `text` al 40 % e icono en `text`; pulsado, relleno `accent` al 35 % y
## escala al 94 %; alternado (apuntar, agachar, linterna encendida), borde `accent`. Dentro
## puede llevar una cantidad, el arco de la batería o el icono del objeto a lanzar. Aparece y
## desaparece con un fundido corto, siempre en el mismo sitio.

const FILL: Color = Color(0.039, 0.039, 0.047, 0.35)
const FILL_PRESSED: Color = Color(0.702, 0.071, 0.106, 0.35)
const BORDER: Color = Color(0.91, 0.894, 0.863, 0.4)
const PRESSED_SCALE: float = 0.94
## Duración del fundido al aparecer o desaparecer (segundos).
const FADE: float = 0.15
## Periodo del aviso suave (cargador vacío): un ciclo cada tantos segundos (< 3 por segundo).
const WARN_PERIOD: float = 1.6

## Icono que se dibuja.
var icon_id: String = ""
## Radio visible (el de la zona táctil lo lleva la distribución).
var visible_radius: float = 40.0
var pressed: bool = false:
	set(value):
		if pressed != value:
			pressed = value
			queue_redraw()
var toggled: bool = false:
	set(value):
		if toggled != value:
			toggled = value
			queue_redraw()
## Aviso suave (borde `accent` que respira y una marca), p. ej. cargador vacío.
var warning: bool = false:
	set(value):
		if warning != value:
			warning = value
			queue_redraw()
## Cantidad que se muestra dentro ("" = ninguna).
var count_text: String = "":
	set(value):
		if count_text != value:
			count_text = value
			queue_redraw()
## Carga de la batería (0 a 1) como arco fino; negativo = sin arco.
var battery: float = -1.0:
	set(value):
		if not is_equal_approx(battery, value):
			battery = value
			queue_redraw()
## Tamaño del texto (unidades de la interfaz; ya respeta el mínimo legible).
var text_size: int = 16
## Zona donde debe caber el nombre (el área segura; vacía = sin límite).
var caption_bounds: Rect2 = Rect2()
## Objetivo del fundido: verdadero si debe verse.
var shown: bool = true

var _caption: Label = null
var _item_icon: ItemIcon = null
var _alpha: float = 1.0
var _warn_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption = Label.new()
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_color", MenuStyle.TEXT)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.visible = false
	add_child(_caption)


## Coloca el botón con su centro y su radio visible.
func place(center: Vector2, radius: float) -> void:
	visible_radius = radius
	size = Vector2.ONE * radius * 2.0
	position = center - size * 0.5
	pivot_offset = size * 0.5
	_layout_children()
	queue_redraw()


## Texto bajo el botón (nombre o, en USAR, el objeto); "" lo oculta.
func set_caption(text: String) -> void:
	_caption.text = text
	_caption.visible = not text.is_empty()
	_layout_children()


func caption_label() -> Label:
	return _caption


## Icono de un objeto dentro del botón (LANZAR); "" vuelve al icono propio.
func set_item(item_id: String) -> void:
	if item_id.is_empty() or not ItemIcon.has_icon(item_id):
		if _item_icon != null:
			_item_icon.visible = false
		return
	if _item_icon == null:
		_item_icon = ItemIcon.new()
		_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_item_icon)
	_item_icon.visible = true
	if _item_icon.item_id != item_id:
		_item_icon.item_id = item_id
	_layout_children()


## Avanza el fundido y el aviso. Devuelve si se ve (aunque sea a medias).
func tick(delta: float) -> bool:
	var target := 1.0 if shown else 0.0
	if not is_equal_approx(_alpha, target):
		_alpha = move_toward(_alpha, target, delta / FADE)
		modulate.a = _alpha
	visible = _alpha > 0.0
	if warning and visible and not Settings.get_bool("reduce_flashes"):
		_warn_time = fmod(_warn_time + delta, WARN_PERIOD)
		queue_redraw()
	return visible


## Fija el fundido al instante (al colocar o en el editor).
func snap() -> void:
	_alpha = 1.0 if shown else 0.0
	modulate.a = _alpha
	visible = _alpha > 0.0


func _layout_children() -> void:
	if _caption == null:
		return
	_caption.add_theme_font_size_override("font_size", text_size)
	var font := _caption.get_theme_font("font")
	var text_width := (
		font.get_string_size(_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	)
	var width := maxf(size.x, text_width + 4.0)
	_caption.size = Vector2(width, text_size * 1.4)
	var x := (size.x - width) * 0.5
	# Centrado bajo el botón, pero sin salirse del área segura (botones pegados al borde).
	if not caption_bounds.has_area():
		_caption.position = Vector2(x, size.y + 2.0)
	else:
		var low := caption_bounds.position.x - position.x
		var high := caption_bounds.end.x - position.x - width
		_caption.position = Vector2(clampf(x, low, maxf(low, high)), size.y + 2.0)
	if _item_icon != null:
		var side := visible_radius * 0.95
		_item_icon.size = Vector2.ONE * side
		_item_icon.position = (size - _item_icon.size) * 0.5


func _draw() -> void:
	var center := size * 0.5
	var radius := visible_radius * (PRESSED_SCALE if pressed else 1.0)
	draw_circle(center, radius, FILL_PRESSED if pressed else FILL)
	var border := maxf(radius * 0.045, 2.0)
	var border_color := BORDER
	if toggled:
		border_color = MenuStyle.ACCENT
	elif warning:
		var calm := Settings.get_bool("reduce_flashes")
		var wave := 1.0 if calm else 0.55 + 0.45 * cos(_warn_time / WARN_PERIOD * TAU)
		border_color = MenuStyle.ACCENT
		border_color.a = wave
	draw_arc(center, radius - border * 0.5, 0.0, TAU, 40, border_color, border, true)
	if warning:
		# Marca con forma (no solo color): un punto arriba a la derecha.
		draw_circle(center + Vector2(radius, -radius) * 0.62, radius * 0.13, MenuStyle.ACCENT_TEXT)
	if battery >= 0.0:
		var arc_width := maxf(radius * 0.07, 1.5)
		var start := -PI * 0.5
		var ring := radius * 0.8
		draw_arc(center, ring, 0.0, TAU, 40, Color(MenuStyle.TEXT, 0.15), arc_width, true)
		if battery > 0.0:
			draw_arc(
				center,
				ring,
				start,
				start + TAU * clampf(battery, 0.0, 1.0),
				40,
				MenuStyle.TEXT,
				arc_width,
				true
			)
	var item_shown := _item_icon != null and _item_icon.visible
	if not item_shown:
		var side := radius * (0.85 if count_text.is_empty() else 0.72)
		var icon_center := center if count_text.is_empty() else center + Vector2(0, -radius * 0.12)
		TouchIcons.draw(self, icon_id, icon_center, side, MenuStyle.TEXT)
	if not count_text.is_empty():
		var font := ThemeDB.fallback_font
		var at := center + Vector2(radius * 0.2, radius * 0.72)
		var width := font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var spot := Vector2(at.x - width * 0.5, at.y)
		draw_string_outline(
			font, spot, count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 6, Color.BLACK
		)
		draw_string(
			font, spot, count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, MenuStyle.TEXT
		)
