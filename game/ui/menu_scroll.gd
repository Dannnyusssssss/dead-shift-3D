class_name MenuScroll
extends ScrollContainer
## Lista con desplazamiento que también se mueve con el dedo. El proyecto no convierte toques
## en clics de ratón (evita disparos accidentales), así que la lista y su barra no se enteran
## de un arrastre táctil: aquí se arrastra el contenido, o la barra si el dedo empieza en ella.
## Un toque corto llega intacto a la fila de debajo; solo cuando el dedo pasa del umbral de
## arrastre empieza a desplazar, y entonces al soltar la fila no se pulsa. Al soltar sigue un
## poco por inercia y se frena en seco en los bordes (sin rebote); con «Reducir movimiento»,
## sin inercia. Con ratón y rueda funciona como cualquier lista. Con teclado o mando, la lista
## se desplaza hasta la fila con el foco (cuenta con la escala del marco de los menús, que el
## seguimiento de foco del motor no tiene en cuenta).

## Recorrido del dedo (píxeles CSS) a partir del cual un toque pasa a ser un arrastre.
const DRAG_THRESHOLD_PX: float = 10.0
## Ancho extra (píxeles CSS) a cada lado de la barra para que el dedo la atrape.
const BAR_GRAB_PX: float = 18.0
## Frenado de la inercia (por segundo) y velocidad mínima (unidades por segundo) para seguir.
const INERTIA_DECAY: float = 7.0
const MIN_SPEED: float = 30.0

## Dedo que se sigue (-1 = ninguno).
var _touch_index: int = -1
var _start: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO
var _last_ms: int = 0
## Verdadero desde que el dedo pasó el umbral (o empezó en la barra).
var _dragging: bool = false
var _on_bar: bool = false
## Posición del desplazamiento con decimales (la de la lista es entera).
var _offset: float = 0.0
## Velocidad de la inercia (unidades del contenido por segundo).
var _velocity: float = 0.0


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# El seguimiento de foco del motor mide en unidades de pantalla y se pasa de largo si el
	# marco está escalado: se hace aquí, en unidades de la lista.
	follow_focus = false


func _ready() -> void:
	set_process(false)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Si el foco pasa a algo de dentro de la lista, la desplaza lo justo para que se vea entero.
func _on_focus_changed(control: Control) -> void:
	if control == null or not is_ancestor_of(control) or not is_visible_in_tree():
		return
	_reveal.call_deferred(control)


func _reveal(control: Control) -> void:
	if not is_instance_valid(control) or not is_ancestor_of(control):
		return
	var to_local := get_global_transform().affine_inverse() * control.get_global_transform()
	var rect := to_local * Rect2(Vector2.ZERO, control.size)
	var top := rect.position.y
	var bottom := rect.end.y
	var target := float(scroll_vertical)
	if bottom > size.y:
		target += bottom - size.y
	if top < 0.0:
		target += top
	_velocity = 0.0
	_offset = float(scroll_vertical)
	_set_offset(target)


## Verdadero si el dedo indicado está arrastrando esta lista ahora.
func is_dragging() -> bool:
	return _dragging


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_on_press(touch.index, touch.position)
		elif touch.index == _touch_index:
			_on_release()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _touch_index:
			_on_drag(drag.position)


func _on_press(index: int, at: Vector2) -> void:
	if _touch_index >= 0 or not _can_scroll() or not get_global_rect().has_point(at):
		return
	_touch_index = index
	_start = at
	_last = at
	_last_ms = Time.get_ticks_msec()
	_offset = scroll_vertical
	_velocity = 0.0
	set_process(false)
	var bar := get_v_scroll_bar()
	var grab := _css_to_canvas(BAR_GRAB_PX)
	_on_bar = (
		bar.visible and bar.get_global_rect().grow_individual(grab, 0.0, grab, 0.0).has_point(at)
	)
	_dragging = _on_bar
	if _on_bar:
		# El toque es de la barra: la fila de debajo no lo recibe.
		get_viewport().set_input_as_handled()


func _on_drag(at: Vector2) -> void:
	if not _dragging:
		if at.distance_to(_start) < _css_to_canvas(DRAG_THRESHOLD_PX):
			return
		_dragging = true
	var now := Time.get_ticks_msec()
	var moved := _scroll_by(at.y - _last.y)
	var seconds := maxf((now - _last_ms) / 1000.0, 0.001)
	_velocity = lerpf(_velocity, moved / seconds, 0.5)
	_last = at
	_last_ms = now
	get_viewport().set_input_as_handled()


func _on_release() -> void:
	var was_dragging := _dragging
	_touch_index = -1
	_dragging = false
	if not was_dragging:
		return
	# El toque fue un arrastre: la fila donde se soltó no se pulsa.
	get_viewport().set_input_as_handled()
	var stale := Time.get_ticks_msec() - _last_ms > 80
	if _on_bar or stale or Settings.get_bool("reduce_motion") or absf(_velocity) < MIN_SPEED:
		_velocity = 0.0
		return
	set_process(true)


## Desplaza según «finger_dy» (unidades del lienzo) y devuelve cuánto se movió el contenido.
func _scroll_by(finger_dy: float) -> float:
	var local := finger_dy / maxf(get_global_transform().get_scale().y, 0.001)
	var bar := get_v_scroll_bar()
	var amount := -local
	if _on_bar:
		# La barra va al revés que el contenido y más rápido: su recorrido es todo el contenido.
		amount = local * bar.max_value / maxf(bar.size.y, 1.0)
	return _set_offset(_offset + amount)


## Coloca el desplazamiento (recortado a los bordes) y devuelve cuánto cambió.
func _set_offset(value: float) -> float:
	var limit := maxf(get_v_scroll_bar().max_value - size.y, 0.0)
	var before := _offset
	_offset = clampf(value, 0.0, limit)
	scroll_vertical = roundi(_offset)
	return _offset - before


func _process(delta: float) -> void:
	var moved := _set_offset(_offset + _velocity * delta)
	_velocity *= exp(-INERTIA_DECAY * delta)
	# Se frena en seco al llegar a un borde o al ir ya muy despacio.
	if absf(moved) < 0.01 or absf(_velocity) < MIN_SPEED:
		_velocity = 0.0
		set_process(false)


## Verdadero si el contenido es más alto que la lista (hay algo que desplazar).
func _can_scroll() -> bool:
	return get_v_scroll_bar().max_value > size.y + 0.5


## Píxeles CSS -> unidades del lienzo donde llegan los toques.
func _css_to_canvas(css: float) -> float:
	var physical := get_viewport().get_final_transform().get_scale().y
	if physical <= 0.0:
		return css
	return css * maxf(DisplayServer.screen_get_scale(), 1.0) / physical
