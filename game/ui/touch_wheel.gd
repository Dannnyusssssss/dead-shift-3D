class_name TouchWheel
extends Control
## Rueda de armas táctil: se abre al mantener el indicador del arma. El dedo elige arrastrando
## hacia un sector (el primero arriba, en el sentido de las agujas del reloj) y suelta para
## equipar; en la zona muerta del centro no se elige nada y soltar ahí cancela. Solo se dibuja.

const FILL: Color = Color(0.039, 0.039, 0.047, 0.72)
## Radio y zona muerta (fracción del lado corto).
const RADIUS_FRACTION: float = 0.3
const DEAD_ZONE_FRACTION: float = 0.07

var radius: float = 200.0
var dead_zone: float = 50.0
var text_size: int = 16
## Sector elegido (-1 = ninguno).
var selected: int = -1:
	set(value):
		if selected != value:
			selected = value
			queue_redraw()

var _names: Array[String] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Abre la rueda centrada en «center» con los nombres de las armas.
func open_at(center: Vector2, names: Array[String]) -> void:
	_names = names
	size = Vector2.ONE * radius * 2.0
	position = center - size * 0.5
	selected = -1
	visible = true
	queue_redraw()


## Casillas con un arma usable, en el orden del inventario (la porra va al final).
static func weapon_slots(state: PlayerState) -> Array[int]:
	var slots: Array[int] = []
	if state == null:
		return slots
	for slot: int in state.inventory.capacity():
		var stack := state.inventory.get_slot(slot)
		if stack != null and stack.is_weapon() and not stack.durability.is_broken():
			slots.append(slot)
	return slots


## Nombres de las armas de esas casillas.
static func weapon_names(state: PlayerState, slots: Array[int]) -> Array[String]:
	var names: Array[String] = []
	for slot: int in slots:
		var stack := state.inventory.get_slot(slot)
		names.append(TranslationServer.translate(stack.item.name_key))
	return names


## Abre la rueda con sus medidas para la distribución, centrada en el dedo pero dentro del
## área segura (el dedo empieza en la zona muerta: se elige por el recorrido desde ahí).
func open_in(touch: TouchLayout, anchor: Vector2, names: Array[String]) -> void:
	radius = touch.short_side * RADIUS_FRACTION
	dead_zone = touch.short_side * DEAD_ZONE_FRACTION
	var low := touch.safe.position + Vector2.ONE * radius
	var high := touch.safe.end - Vector2.ONE * radius
	var center := Vector2(
		clampf(anchor.x, low.x, maxf(low.x, high.x)), clampf(anchor.y, low.y, maxf(low.y, high.y))
	)
	open_at(center, names)


func close() -> void:
	visible = false
	selected = -1


func count() -> int:
	return _names.size()


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, radius, FILL)
	var n := _names.size()
	var sector := TAU / maxf(n, 1)
	if selected >= 0 and n > 0:
		var mid := -PI * 0.5 + sector * selected
		var points := PackedVector2Array([center])
		for i: int in 13:
			var angle := mid - sector * 0.5 + sector * i / 12.0
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		draw_colored_polygon(points, TouchButton.FILL_PRESSED)
	if n > 1:
		for i: int in n:
			var angle := -PI * 0.5 + sector * (i + 0.5)
			var direction := Vector2(cos(angle), sin(angle))
			draw_line(
				center + direction * dead_zone, center + direction * radius, TouchButton.BORDER, 2.0
			)
	draw_arc(center, radius, 0.0, TAU, 48, TouchButton.BORDER, 2.0, true)
	draw_arc(center, dead_zone, 0.0, TAU, 24, TouchButton.BORDER, 2.0, true)
	TouchIcons.draw(self, "cancel", center, dead_zone * 0.9, MenuStyle.TEXT_DIM)
	var font := ThemeDB.fallback_font
	for i: int in n:
		var spot := center + RadialPick.direction(i, n) * (dead_zone + radius) * 0.5
		var text := _names[i]
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var at := spot + Vector2(-width * 0.5, text_size * 0.35)
		draw_string_outline(
			font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 6, Color.BLACK
		)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, MenuStyle.TEXT)
