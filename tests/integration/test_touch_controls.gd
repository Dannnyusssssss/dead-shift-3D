extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Controles táctiles con varios dedos y botones nuevos: el dedo que mira gira la cámara según su
## propio recorrido aunque el evento traiga un desplazamiento falso; la palanca nunca mira y
## pasa a correr con histéresis; un botón no mira (salvo ATACAR y LANZAR) y un dedo que mira no
## pulsa botones. APUNTAR alterna y solo existe con arma de fuego; los contextuales aparecen
## cuando sirven; LANZAR mantenido mira y suelta o cancela; el indicador del arma cambia con un
## toque y abre la rueda al mantenerlo, cuyo dedo nunca mueve la cámara. En PC no se ve nada.

const PLAYER_SCENE: PackedScene = preload("res://game/actors/player/player.tscn")

var _was_touch: bool = false
var _saved: Dictionary = {}
var _host: SubViewport = null


func before_each() -> void:
	_was_touch = InputRouter.touch_mode
	_saved = SaveStore.load_settings()
	Settings.set_value("touch_sensitivity", 1.0)
	Settings.set_value("invert_y", false)
	Settings.set_value("touch_layout", {})
	GameState.start_new_run()
	InputRouter.touch_mode = true
	InputRouter.consume_look()


func after_each() -> void:
	InputRouter.touch_mode = _was_touch
	for key: String in ["touch_sensitivity", "invert_y", "touch_layout"]:
		Settings.set_value(key, _saved[key])
	for action: String in [
		"attack",
		"reload",
		"aim",
		"throw",
		"throw_cancel",
		"weapon_next",
		"sprint",
		"move_forward",
		"move_back",
		"move_left",
		"move_right",
	]:
		Input.action_release(action)
	InputRouter.consume_look()
	EventBus.interaction_prompt.emit("", "")


func _controls() -> TouchControls:
	_host = SubViewport.new()
	_host.size = Vector2i(1280, 720)
	_host.disable_3d = true
	_host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_host)
	var controls := TouchControls.new()
	_host.add_child(controls)
	controls._refresh_visibility()
	controls._refresh_context()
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


func _center(controls: TouchControls, id: String) -> Vector2:
	return controls.layout.centers[id]


## Punto libre de botones en la mitad derecha (para mirar).
func _free_right(controls: TouchControls) -> Vector2:
	for y: int in range(200, 700, 20):
		for x: int in range(700, 1200, 20):
			var at := Vector2(x, y)
			if controls._hit(at).is_empty():
				return at
	return Vector2(760.0, 400.0)


func test_look_uses_own_finger_with_stick_held() -> void:
	var controls := _controls()
	var look := _free_right(controls)
	_touch(controls, 0, Vector2(150.0, 400.0), true)
	_touch(controls, 1, look, true)
	_drag(controls, 0, Vector2(150.0, 360.0), Vector2(0.0, -40.0))
	assert_eq(InputRouter.consume_look(), Vector2.ZERO, "la palanca no mira")
	# El navegador manda el desplazamiento contra la palanca: más de 600 px.
	_drag(controls, 1, look + Vector2(10.0, 0.0), Vector2(620.0, -100.0))
	var turn := InputRouter.consume_look()
	assert_almost_eq(turn.x, 10.0 * Rules.LOOK_TOUCH_RADIANS, 0.00001, "solo 10 px")
	assert_almost_eq(turn.y, 0.0, 0.00001)


func test_button_finger_does_not_look_except_attack() -> void:
	var controls := _controls()
	var crouch := _center(controls, "crouch")
	_touch(controls, 2, crouch, true)
	_drag(controls, 2, crouch + Vector2(30.0, 0.0), Vector2(30.0, 0.0))
	assert_eq(InputRouter.consume_look(), Vector2.ZERO, "un botón no mira")
	_touch(controls, 2, crouch + Vector2(30.0, 0.0), false)
	var attack := _center(controls, "attack")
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
	var attack := _center(controls, "attack")
	_drag(controls, 4, attack, Vector2.ZERO)
	assert_false(Input.is_action_pressed("attack"), "pasar por encima no pulsa")
	_touch(controls, 4, attack, false)
	assert_false(Input.is_action_pressed("attack"))


func test_aim_toggles_and_only_with_firearm() -> void:
	var controls := _controls()
	assert_true(controls._active.has("aim"), "con la pistola se puede apuntar")
	var aim := _center(controls, "aim")
	_touch(controls, 5, aim, true)
	_touch(controls, 5, aim, false)
	assert_true(Input.is_action_pressed("aim"), "un toque deja apuntando")
	assert_true((controls._buttons["aim"] as TouchButton).toggled, "borde rojo si alterna")
	_touch(controls, 5, aim, true)
	_touch(controls, 5, aim, false)
	assert_false(Input.is_action_pressed("aim"), "otro toque deja de apuntar")
	_touch(controls, 5, aim, true)
	_touch(controls, 5, aim, false)
	# Con la porra (sin arma de fuego) no hay APUNTAR y se deja de apuntar.
	GameState.player.equipped_slot = GameState.player.inventory.fixed_slot()
	controls._refresh_context()
	assert_false(controls._active.has("aim"))
	assert_false(Input.is_action_pressed("aim"))


func test_contextual_buttons_follow_the_game() -> void:
	var controls := _controls()
	var state := GameState.player
	assert_false(controls._active.has("interact"), "sin nada cerca no hay USAR")
	assert_false(controls._active.has("heal"), "con salud llena no hay CURAR")
	assert_false(controls._active.has("throw"), "sin lanzables no hay LANZAR")
	assert_false(controls._active.has("reload"), "con el cargador lleno no hay RECARGAR")
	EventBus.interaction_prompt.emit("prompt_pick_up", "Botiquín")
	state.health = 40.0
	state.inventory.add_item(GameState.items.get_item("bandage"), 2)
	state.inventory.bag.add(GameState.items.get_item("bottle"), 3)
	state.equipped().ammo_loaded = 0
	controls._refresh_context()
	var buttons: Dictionary = controls._buttons
	assert_true(controls._active.has("interact"))
	assert_eq((buttons["interact"] as TouchButton).caption_label().text, "Botiquín", "el objeto")
	assert_true(controls._active.has("heal"))
	assert_eq((buttons["heal"] as TouchButton).count_text, "2", "la cantidad")
	assert_true(controls._active.has("throw"))
	assert_true(controls._throwable_shown, "indicador del lanzable")
	assert_true(controls._active.has("reload"))
	assert_true((buttons["reload"] as TouchButton).warning, "aviso de cargador vacío")
	var light := buttons["flashlight"] as TouchButton
	assert_almost_eq(light.battery, state.flashlight.fraction(), 0.001, "arco de batería")
	state.flashlight.on = true
	controls._refresh_context()
	assert_true(light.toggled, "borde rojo con la linterna encendida")
	EventBus.interaction_prompt.emit("", "")
	controls._refresh_context()
	assert_false(controls._active.has("interact"))


func test_empty_magazine_warning_respects_reduce_flashes() -> void:
	var controls := _controls()
	GameState.player.equipped().ammo_loaded = 0
	controls._refresh_context()
	var reload := controls._buttons["reload"] as TouchButton
	var reduce := Settings.get_bool("reduce_flashes")
	Settings.set_value("reduce_flashes", true)
	reload.tick(0.4)
	assert_eq(reload._warn_time, 0.0, "con «Reducir parpadeo» el aviso no se anima")
	Settings.set_value("reduce_flashes", false)
	reload.tick(0.4)
	assert_gt(reload._warn_time, 0.0)
	assert_gte(TouchButton.WARN_PERIOD, 1.0 / 3.0, "nunca más de 3 cambios por segundo")
	Settings.set_value("reduce_flashes", reduce)


func test_stick_sprint_with_hysteresis() -> void:
	var controls := _controls()
	var origin := Vector2(150.0, 400.0)
	var radius := controls.layout.stick_radius
	_touch(controls, 0, origin, true)
	_drag(controls, 0, origin + Vector2(0.0, -radius * 1.05), Vector2.ZERO)
	assert_false(Input.is_action_pressed("sprint"), "en el aro todavía no corre")
	assert_true(Input.is_action_pressed("move_forward"))
	_drag(controls, 0, origin + Vector2(0.0, -radius * 1.2), Vector2.ZERO)
	assert_true(Input.is_action_pressed("sprint"), "más allá del aro corre")
	_drag(controls, 0, origin + Vector2(0.0, -radius * 1.0), Vector2.ZERO)
	assert_true(Input.is_action_pressed("sprint"), "histéresis: sigue")
	_drag(controls, 0, origin + Vector2(0.0, -radius * 0.9), Vector2.ZERO)
	assert_false(Input.is_action_pressed("sprint"))
	_touch(controls, 0, origin, false)
	assert_false(Input.is_action_pressed("move_forward"))


func test_weapon_indicator_tap_and_wheel() -> void:
	var controls := _controls()
	var indicator := controls.layout.weapon_rect.get_center()
	_touch(controls, 6, indicator, true)
	_touch(controls, 6, indicator, false)
	assert_true(Input.is_action_pressed("weapon_next"), "un toque pasa a la siguiente")
	assert_false(controls._wheel.visible)
	await wait_physics_frames(4)
	assert_false(Input.is_action_pressed("weapon_next"), "el pulso se suelta solo")
	# Mantener abre la rueda; arrastrar elige y nunca gira la cámara.
	watch_signals(EventBus)
	_touch(controls, 6, indicator, true)
	await wait_seconds(TouchControls.HOLD_SECONDS + 0.15)
	assert_true(controls._wheel.visible, "mantener abre la rueda")
	assert_eq(controls._wheel.count(), 2, "pistola y porra")
	_drag(controls, 6, indicator + Vector2(0.0, 150.0), Vector2(0.0, 150.0))
	assert_eq(InputRouter.consume_look(), Vector2.ZERO, "el dedo de la rueda no mira")
	assert_eq(controls._wheel.selected, 1, "abajo, la segunda")
	_touch(controls, 6, indicator + Vector2(0.0, 150.0), false)
	assert_signal_emitted_with_parameters(
		EventBus, "weapon_slot_requested", [GameState.player.inventory.fixed_slot()]
	)
	assert_false(controls._wheel.visible)
	assert_false(Input.is_action_pressed("weapon_next"), "elegir en la rueda no es un toque")


func test_wheel_released_in_dead_zone_cancels() -> void:
	var controls := _controls()
	var indicator := controls.layout.weapon_rect.get_center()
	watch_signals(EventBus)
	_touch(controls, 7, indicator, true)
	await wait_seconds(TouchControls.HOLD_SECONDS + 0.15)
	_drag(controls, 7, indicator + Vector2(150.0, 0.0), Vector2.ZERO)
	_drag(controls, 7, indicator + Vector2(5.0, 0.0), Vector2.ZERO)
	_touch(controls, 7, indicator + Vector2(5.0, 0.0), false)
	assert_signal_not_emitted(EventBus, "weapon_slot_requested")
	assert_false(Input.is_action_pressed("weapon_next"))


func test_throwable_indicator_changes_throwable() -> void:
	var controls := _controls()
	GameState.player.inventory.bag.add(GameState.items.get_item("bottle"), 1)
	controls._refresh_context()
	var rect := controls.layout.throwable_rect
	_touch(controls, 8, rect.get_center(), true)
	assert_true(Input.is_action_pressed("throw_next"), "«Otro» = cambiar lanzable")
	_touch(controls, 8, rect.get_center(), false)
	assert_false(Input.is_action_pressed("throw_next"))
	var weapon := controls.layout.weapon_rect
	assert_false(rect.intersects(weapon), "indicadores sin solaparse")
	assert_gte(weapon.position.y - rect.end.y, controls.layout.short_side * 0.02 - 0.01)


func test_throw_hold_aims_releases_and_cancels() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	var player: Player = PLAYER_SCENE.instantiate()
	world.add_child(player)
	var controls := _controls()
	controls.bind_player(player)
	var bag := GameState.player.inventory.bag
	bag.add(GameState.items.get_item("bottle"), 2)
	controls._refresh_context()
	await wait_physics_frames(2)
	var throw := _center(controls, "throw")
	_touch(controls, 9, throw, true)
	assert_true(controls._cancel_view.shown, "mientras se mantiene aparece «Cancelar»")
	await wait_physics_frames(2)
	assert_eq(player.throw.ready_item, "bottle", "mantener prepara el arco")
	_drag(controls, 9, throw + Vector2(-15.0, 0.0), Vector2.ZERO)
	assert_almost_eq(InputRouter.consume_look().x, -15.0 * Rules.LOOK_TOUCH_RADIANS, 0.00001)
	# Soltar sobre «Cancelar» cancela sin lanzar.
	var cancel := controls.layout.cancel_center
	_drag(controls, 9, cancel, Vector2.ZERO)
	_touch(controls, 9, cancel, false)
	await wait_physics_frames(3)
	assert_eq(player.throw.ready_item, "", "cancelado")
	assert_eq(bag.count("bottle"), 2, "no se lanzó nada")
	assert_false(controls._cancel_view.shown)
	# Mantener y soltar en otro sitio lanza.
	InputRouter.consume_look()
	_touch(controls, 9, throw, true)
	await wait_physics_frames(2)
	_touch(controls, 9, throw + Vector2(-40.0, -20.0), false)
	await wait_physics_frames(3)
	assert_eq(bag.count("bottle"), 1, "soltar lanza")
	assert_eq(player.throw.ready_item, "")


func test_nothing_touch_shows_on_pc() -> void:
	var controls := _controls()
	assert_true(controls.visible)
	InputRouter.touch_mode = false
	controls._refresh_visibility()
	assert_false(controls.visible, "en PC no se ven los controles táctiles")
	for child: Node in controls.get_children():
		assert_false((child as CanvasItem).is_visible_in_tree(), "nada táctil a la vista")
	var hud := Hud.new()
	_host.add_child(hud)
	assert_true(hud._weapon.visible, "en PC el arma va en el HUD normal")
	assert_eq(hud._objective.get_parent(), hud._status, "objetivo bajo la salud en PC")
	InputRouter.touch_mode = true
	hud._apply_layout()
	assert_false(hud._weapon.visible, "en táctil el arma la muestra su indicador")
	assert_eq(hud._objective.get_parent(), hud, "objetivo arriba al centro en táctil")
	InputRouter.touch_mode = false
	hud._apply_layout()
	assert_true(hud._weapon.visible, "vuelve al HUD de PC")
	assert_eq(hud._objective.get_parent(), hud._status)
	hud.queue_free()
