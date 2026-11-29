extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Controles táctiles con varios dedos: con la palanca pulsada, el dedo que mira gira la cámara
## según su propio recorrido aunque el evento traiga un desplazamiento falso (el navegador lo
## calcula contra otro dedo); el dedo de la palanca nunca mira; un dedo que empezó en un botón
## (salvo ATACAR) no mira, y uno que empezó mirando no pulsa botones al pasar por encima.

var _was_touch: bool = false
var _sensitivity: float = 1.0
var _invert: bool = false


func before_each() -> void:
	_was_touch = InputRouter.touch_mode
	_sensitivity = Settings.get_float("touch_sensitivity")
	_invert = Settings.get_bool("invert_y")
	Settings.set_value("touch_sensitivity", 1.0)
	Settings.set_value("invert_y", false)
	InputRouter.touch_mode = true
	InputRouter.consume_look()


func after_each() -> void:
	InputRouter.touch_mode = _was_touch
	Settings.set_value("touch_sensitivity", _sensitivity)
	Settings.set_value("invert_y", _invert)
	for action: String in [
		"attack", "reload", "move_forward", "move_back", "move_left", "move_right"
	]:
		Input.action_release(action)
	InputRouter.consume_look()


func _controls() -> TouchControls:
	var controls := TouchControls.new()
	add_child_autofree(controls)
	controls.set_anchors_preset(Control.PRESET_TOP_LEFT)
	controls.position = Vector2.ZERO
	controls.size = Vector2(1280.0, 720.0)
	controls._refresh_visibility()
	return controls


func _touch(controls: TouchControls, index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	controls._input(event)


func _drag(controls: TouchControls, index: int, at: Vector2, fake_relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = fake_relative
	controls._input(event)


## Punto libre de botones en la mitad derecha (para mirar).
func _free_right(controls: TouchControls) -> Vector2:
	for y: int in range(200, 700, 20):
		for x: int in range(700, 1200, 20):
			var at := Vector2(x, y)
			if controls._button_at(at) < 0:
				return at
	return Vector2(760.0, 400.0)


func test_look_uses_own_finger_with_stick_held() -> void:
	var controls := _controls()
	var look := _free_right(controls)
	_touch(controls, 0, Vector2(150.0, 550.0), true)
	_touch(controls, 1, look, true)
	_drag(controls, 0, Vector2(150.0, 500.0), Vector2(0.0, -50.0))
	assert_eq(InputRouter.consume_look(), Vector2.ZERO, "la palanca no mira")
	# El navegador manda el desplazamiento contra la palanca: más de 600 px.
	_drag(controls, 1, look + Vector2(10.0, 0.0), Vector2(620.0, -100.0))
	var turn := InputRouter.consume_look()
	assert_almost_eq(turn.x, 10.0 * Rules.LOOK_TOUCH_RADIANS, 0.00001, "solo 10 px")
	assert_almost_eq(turn.y, 0.0, 0.00001)


func test_button_finger_does_not_look_except_attack() -> void:
	var controls := _controls()
	var reload := controls._button_rect("reload").get_center()
	_touch(controls, 2, reload, true)
	_drag(controls, 2, reload + Vector2(30.0, 0.0), Vector2(30.0, 0.0))
	assert_eq(InputRouter.consume_look(), Vector2.ZERO, "un botón no mira")
	_touch(controls, 2, reload + Vector2(30.0, 0.0), false)
	var attack := controls._button_rect("attack").get_center()
	_touch(controls, 3, attack, true)
	assert_true(Input.is_action_pressed("attack"))
	_drag(controls, 3, attack + Vector2(-20.0, 0.0), Vector2(-500.0, 0.0))
	assert_almost_eq(InputRouter.consume_look().x, -20.0 * Rules.LOOK_TOUCH_RADIANS, 0.00001)
	_touch(controls, 3, attack, false)
	assert_false(Input.is_action_pressed("attack"))


func test_look_finger_never_presses_buttons() -> void:
	var controls := _controls()
	var look := _free_right(controls)
	_touch(controls, 4, look, true)
	var reload := controls._button_rect("reload").get_center()
	_drag(controls, 4, reload, Vector2.ZERO)
	assert_false(Input.is_action_pressed("reload"), "pasar por encima no pulsa")
	_touch(controls, 4, reload, false)
	assert_false(Input.is_action_pressed("reload"))
