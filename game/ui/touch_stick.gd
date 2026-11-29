class_name TouchStick
extends RefCounted
## Palanca táctil flotante: aparece donde se apoya el dedo, traduce el recorrido a las cuatro
## acciones de movimiento (con fuerza) y pulsa «sprint» al empujar hacia delante más allá del
## aro (StickSprint, con histéresis). Se dibuja en el control que la lleva.

## Dedo de la palanca (-1 = ninguno).
var finger: int = -1
var origin: Vector2 = Vector2.ZERO
## Desplazamiento del pomo que se dibuja (recortado un poco más allá del aro).
var knob_offset: Vector2 = Vector2.ZERO

var _sprint := StickSprint.new()


func is_active() -> bool:
	return finger >= 0


func is_running() -> bool:
	return _sprint.running


## El dedo «index» se apoya en «at»: la palanca nace ahí.
func press(index: int, at: Vector2, radius: float) -> void:
	finger = index
	origin = at
	move(at, radius)


## El dedo se movió: fuerzas de movimiento y correr.
func move(at: Vector2, radius: float) -> void:
	var raw := at - origin
	knob_offset = raw.limit_length(radius * StickSprint.ENTER_RADIUS * 1.1)
	_set_strengths(raw.limit_length(radius) / radius)
	if _sprint.update(raw, radius):
		InputRouter.press_action("sprint")
	else:
		InputRouter.release_action("sprint")


## Suelta la palanca y todo lo que pulsaba.
func release() -> void:
	finger = -1
	knob_offset = Vector2.ZERO
	_set_strengths(Vector2.ZERO)
	_sprint.reset()
	InputRouter.release_action("sprint")


## Dibuja el aro (en rojo mientras se corre) y el pomo.
func draw(canvas: CanvasItem, radius: float, knob_size: float) -> void:
	var ring_color := MenuStyle.ACCENT if _sprint.running else TouchButton.BORDER
	canvas.draw_circle(origin, radius, TouchButton.FILL)
	canvas.draw_arc(origin, radius, 0.0, TAU, 40, ring_color, maxf(radius * 0.04, 2.0), true)
	canvas.draw_circle(origin + knob_offset, knob_size * 0.5, Color(MenuStyle.TEXT, 0.35))


## Traduce la palanca a fuerzas de las cuatro acciones de movimiento.
func _set_strengths(vector: Vector2) -> void:
	_press_strength("move_right", maxf(vector.x, 0.0))
	_press_strength("move_left", maxf(-vector.x, 0.0))
	_press_strength("move_forward", maxf(-vector.y, 0.0))
	_press_strength("move_back", maxf(vector.y, 0.0))


func _press_strength(action: String, strength: float) -> void:
	if strength > 0.05:
		InputRouter.press_action(action, strength)
	else:
		InputRouter.release_action(action)
