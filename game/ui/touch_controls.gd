class_name TouchControls
extends Control
## Controles táctiles: palanca flotante a la izquierda, arrastre a la derecha para mirar, ATACAR
## abajo a la derecha con su arco de botones, los pequeños arriba a la derecha y los
## indicadores del arma y del lanzable abajo a la izquierda (TouchLayout). Cada dedo es de lo
## que tocó al apoyarse: la palanca mueve, mirar gira la cámara, un botón no mira (salvo
## ATACAR y LANZAR mantenidos) y un dedo que mira no pulsa botones. Pulsan acciones del
## InputMap a través de InputRouter. Los contextuales (recargar, usar, curar, lanzar) solo se
## ven cuando sirven, siempre en el mismo sitio. En PC no se muestra nada de esto.

## Acción del InputMap de cada botón.
const ACTIONS: Dictionary = {
	"attack": "attack",
	"reload": "reload",
	"aim": "aim",
	"crouch": "crouch",
	"throw": "throw",
	"interact": "interact",
	"heal": "heal",
	"flashlight": "flashlight",
	"inventory": "inventory",
	"map": "map",
	"pause": "pause",
}
## Nombre de cada botón (opción «Mostrar nombres de botones»).
const NAME_KEYS: Dictionary = {
	"attack": "touch_attack",
	"reload": "touch_reload",
	"aim": "touch_aim",
	"crouch": "touch_crouch",
	"throw": "touch_throw",
	"interact": "touch_interact",
	"heal": "touch_heal",
	"flashlight": "touch_flashlight",
	"inventory": "touch_inventory",
	"map": "touch_map",
	"pause": "touch_pause",
}
## Botones que miran mientras se mantienen.
const LOOKING_BUTTONS: Array[String] = ["attack", "throw"]
## Parte izquierda de la pantalla donde aparece la palanca.
const STICK_AREA: float = 0.45
## Tope de desplazamiento de un dedo por evento, como fracción del lado corto de la pantalla.
const MAX_DRAG_STEP: float = 0.25
## Mantener el indicador del arma tanto tiempo abre la rueda (segundos).
const HOLD_SECONDS: float = 0.35
## Vibración al disparar y al recibir daño (milisegundos).
const VIBRATE_SHOT_MS: int = 25
const VIBRATE_HIT_MS: int = 60
## Una acción pulsada de golpe se suelta tras tantos fotogramas de física.
const PULSE_FRAMES: int = 2

## Distribución actual (la recalcula cada cambio de tamaño o de ajustes).
var layout: TouchLayout = null

var _buttons: Dictionary = {}
var _weapon_view: TouchIndicator = null
var _throwable_view: TouchIndicator = null
var _cancel_view: TouchButton = null
var _wheel: TouchWheel = null
var _rotate_notice: Label = null
## Dedo -> lo que tocó al apoyarse: «stick», «look», «weapon», «throwable» o un botón.
var _owners: Dictionary = {}
var _stick := TouchStick.new()
var _look_index: int = -1
var _aim_on: bool = false
## Acción -> fotograma de física en que se suelta.
var _pulses: Dictionary = {}
## Segundos que se mantiene el indicador del arma (-1 = no se mantiene).
var _weapon_hold: float = -1.0
var _weapon_finger: int = -1
var _wheel_anchor: Vector2 = Vector2.ZERO
var _wheel_slots: Array[int] = []
## Botones que se pueden tocar ahora (los que se ven).
var _active: Array[String] = []
var _throwable_shown: bool = false
var _player: Player = null
var _prompt_key: String = ""
var _prompt_detail: String = ""
## Posición de cada dedo: el giro de cámara sale de aquí, no del desplazamiento del evento.
var _tracker := TouchTracker.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in TouchLayout.KINDS:
		var button := TouchButton.new()
		button.icon_id = id
		add_child(button)
		_buttons[id] = button
	_cancel_view = TouchButton.new()
	_cancel_view.icon_id = "cancel"
	_cancel_view.shown = false
	add_child(_cancel_view)
	_weapon_view = TouchIndicator.new()
	add_child(_weapon_view)
	_throwable_view = TouchIndicator.new()
	add_child(_throwable_view)
	_wheel = TouchWheel.new()
	add_child(_wheel)
	_rotate_notice = Label.new()
	_rotate_notice.text = tr("touch_rotate_device")
	_rotate_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rotate_notice.autowrap_mode = TextServer.AUTOWRAP_WORD
	_rotate_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rotate_notice.add_theme_font_size_override("font_size", 36)
	_rotate_notice.add_theme_color_override("font_outline_color", Color.BLACK)
	_rotate_notice.add_theme_constant_override("outline_size", 8)
	add_child(_rotate_notice)
	resized.connect(_layout)
	EventBus.input_mode_changed.connect(_on_mode_changed)
	EventBus.paused_changed.connect(_on_paused_changed)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.interaction_prompt.connect(_on_prompt)
	EventBus.shot_fired.connect(func() -> void: _vibrate(VIBRATE_SHOT_MS))
	EventBus.player_damaged.connect(func(_amount: float) -> void: _vibrate(VIBRATE_HIT_MS))
	_layout()
	_refresh_visibility()


func bind_player(player: Player) -> void:
	_player = player


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_on_touch_down(touch.index, touch.position)
		else:
			_on_touch_up(touch.index, touch.position)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		_on_drag(drag.index, drag.position)


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_context()
	for id: String in _buttons:
		(_buttons[id] as TouchButton).tick(delta)
	_cancel_view.tick(delta)
	if _weapon_hold >= 0.0 and not _wheel.visible:
		_weapon_hold += delta
		if _weapon_hold >= HOLD_SECONDS:
			_open_wheel()


func _physics_process(_delta: float) -> void:
	if _pulses.is_empty():
		return
	var frame := Engine.get_physics_frames()
	for action: String in _pulses.keys():
		var release_at: int = _pulses[action]
		if frame >= release_at:
			InputRouter.release_action(action)
			_pulses.erase(action)


## Suelta todo lo pulsado (al ocultarse o pausar), para que no quede una acción atascada.
func release_all() -> void:
	for index: int in _owners:
		var owner: String = _owners[index]
		if ACTIONS.has(owner) and owner != "aim":
			InputRouter.release_action(_action(owner))
	InputRouter.release_action("throw_next")
	for action: String in _pulses:
		InputRouter.release_action(action)
	_pulses.clear()
	_owners.clear()
	_tracker.clear()
	_set_aim(false)
	_stick.release()
	_look_index = -1
	_weapon_hold = -1.0
	_weapon_finger = -1
	_wheel.close()
	_cancel_view.shown = false
	_cancel_view.snap()
	_refresh_pressed()
	queue_redraw()


# --- Dedos ---------------------------------------------------------------------------------


func _on_touch_down(index: int, at: Vector2) -> void:
	_tracker.down(index, at)
	var hit := _hit(at)
	match hit:
		"":
			if at.x < size.x * STICK_AREA and not _stick.is_active():
				_owners[index] = "stick"
				_stick.press(index, at, _stick_radius())
				queue_redraw()
			elif _look_index < 0:
				_owners[index] = "look"
				_look_index = index
		"weapon":
			_owners[index] = hit
			_weapon_hold = 0.0
			_weapon_finger = index
		"throwable":
			_owners[index] = hit
			InputRouter.press_action("throw_next")
		"aim":
			_owners[index] = hit
			_set_aim(not _aim_on)
		"throw":
			_owners[index] = hit
			InputRouter.press_action("throw")
			_cancel_view.shown = true
		_:
			_owners[index] = hit
			InputRouter.press_action(_action(hit))
	_refresh_pressed()


## Cada dedo hace lo que tocó al apoyarse: la palanca mueve, el dedo de mirar gira la cámara y
## el de ATACAR o LANZAR también la gira mientras se mantiene. El de la rueda elige sector y
## nunca mueve la cámara. Un dedo de otro botón no mira, y uno que mira no pulsa botones.
func _on_drag(index: int, at: Vector2) -> void:
	_tracker.max_step = minf(size.x, size.y) * MAX_DRAG_STEP
	var delta := _tracker.move(index, at)
	var owner: String = _owners.get(index, "")
	if owner == "stick":
		_stick.move(at, _stick_radius())
		queue_redraw()
	elif owner == "look" or LOOKING_BUTTONS.has(owner):
		InputRouter.add_touch_look(delta)
		if owner == "throw":
			_cancel_view.pressed = _over_cancel(at)
	elif owner == "weapon" and _wheel.visible:
		_wheel.selected = RadialPick.pick(at - _wheel_anchor, _wheel.count(), _wheel.dead_zone)


func _on_touch_up(index: int, at: Vector2) -> void:
	_tracker.up(index)
	var owner: String = _owners.get(index, "")
	_owners.erase(index)
	match owner:
		"stick":
			_stick.release()
			queue_redraw()
		"look":
			_look_index = -1
		"weapon":
			_release_weapon()
		"throwable":
			InputRouter.release_action("throw_next")
		"aim":
			pass
		"throw":
			_release_throw(at)
		"":
			pass
		_:
			InputRouter.release_action(_action(owner))
	_refresh_pressed()


## Qué hay bajo «at»: un indicador, un botón que se ve, o "".
func _hit(at: Vector2) -> String:
	if layout == null:
		return ""
	if layout.weapon_rect.has_point(at) and _weapon_view.visible:
		return "weapon"
	if _throwable_shown and layout.throwable_rect.has_point(at):
		return "throwable"
	return layout.button_at(at, _active)


func _over_cancel(at: Vector2) -> bool:
	return layout != null and at.distance_to(layout.cancel_center) <= layout.cancel_radius


## Soltar LANZAR: sobre «Cancelar» se cancela; en otro sitio, si el objeto está listo, se lanza.
func _release_throw(at: Vector2) -> void:
	InputRouter.release_action("throw")
	var over := _over_cancel(at)
	_cancel_view.shown = false
	_cancel_view.pressed = false
	if over:
		_pulse("throw_cancel")
	elif _player != null and _player.throw != null and not _player.throw.ready_item.is_empty():
		_pulse("throw")


## Soltar el indicador del arma: con la rueda abierta, equipa el sector elegido (en la zona
## muerta no hace nada); sin ella fue un toque, que pasa a la siguiente.
func _release_weapon() -> void:
	if _wheel.visible:
		var choice := _wheel.selected
		if choice >= 0 and choice < _wheel_slots.size():
			EventBus.weapon_slot_requested.emit(_wheel_slots[choice])
		_wheel.close()
	else:
		_pulse("weapon_next")
	_weapon_hold = -1.0
	_weapon_finger = -1


func _open_wheel() -> void:
	_wheel_slots = TouchWheel.weapon_slots(GameState.player)
	var anchor := layout.weapon_rect.get_center()
	if _tracker.has(_weapon_finger):
		anchor = _tracker.position_of(_weapon_finger)
	_wheel_anchor = anchor
	_wheel.text_size = TouchMetrics.text_size_for(self, 18)
	_wheel.open_in(layout, anchor, TouchWheel.weapon_names(GameState.player, _wheel_slots))


## Acción del InputMap de un botón.
func _action(id: String) -> StringName:
	var action: String = ACTIONS.get(id, "")
	return StringName(action)


## Pulsa una acción de golpe (la suelta unos fotogramas después).
func _pulse(action: String) -> void:
	InputRouter.release_action(action)
	InputRouter.press_action(action)
	_pulses[action] = Engine.get_physics_frames() + PULSE_FRAMES


## Apuntar alterna: queda pulsado hasta el siguiente toque (solo con arma de fuego).
func _set_aim(on: bool) -> void:
	_aim_on = on
	if on:
		InputRouter.press_action("aim")
	else:
		InputRouter.release_action("aim")
	(_buttons["aim"] as TouchButton).toggled = on


func _stick_radius() -> float:
	return layout.stick_radius if layout != null else 80.0


# --- Estado que se muestra -----------------------------------------------------------------


## Qué contextuales se ven y qué muestra cada botón según la partida.
func _refresh_context() -> void:
	var context := TouchContext.refresh(
		_buttons, _weapon_view, _throwable_view, _player, _prompt_key, _prompt_detail
	)
	if not context.ranged and _aim_on:
		_set_aim(false)
	_active = context.active
	_throwable_shown = context.throwable


func _refresh_pressed() -> void:
	var held: Array[String] = []
	for index: int in _owners:
		held.append(str(_owners[index]))
	for id: String in _buttons:
		(_buttons[id] as TouchButton).pressed = held.has(id) and id != "aim"
	_weapon_view.pressed = held.has("weapon")
	_throwable_view.pressed = held.has("throwable")


func _on_prompt(text_key: String, detail: String) -> void:
	_prompt_key = text_key
	_prompt_detail = detail if not text_key.is_empty() else ""


func _vibrate(milliseconds: int) -> void:
	if visible and Settings.get_bool("touch_vibration"):
		Config.vibrate(milliseconds)


# --- Dibujo y distribución -----------------------------------------------------------------


func _draw() -> void:
	if _stick.is_active() and layout != null:
		_stick.draw(self, layout.stick_radius, layout.knob_size)


func _layout() -> void:
	layout = TouchMetrics.layout_for(self, Settings.get_touch_layout())
	var text := TouchMetrics.text_size_for(self, 16)
	for id: String in _buttons:
		var button := _buttons[id] as TouchButton
		button.text_size = text
		button.caption_bounds = layout.safe
		var center: Vector2 = layout.centers[id]
		var radius: float = layout.visible_radii[id]
		button.place(center, radius)
	_cancel_view.text_size = text
	_cancel_view.caption_bounds = layout.safe
	_cancel_view.place(layout.cancel_center, layout.cancel_radius)
	_cancel_view.set_caption(tr("touch_cancel") if Settings.get_bool("touch_labels") else "")
	_weapon_view.text_size = TouchMetrics.text_size_for(self, 20)
	_weapon_view.place(layout.weapon_rect)
	_throwable_view.text_size = TouchMetrics.text_size_for(self, 20)
	_throwable_view.place(layout.throwable_rect)
	modulate.a = Settings.get_float("touch_opacity")
	_rotate_notice.visible = InputRouter.touch_mode and size.y > size.x
	_refresh_context()
	for id: String in _buttons:
		(_buttons[id] as TouchButton).snap()


func _refresh_visibility() -> void:
	var show := InputRouter.touch_mode and not GameState.paused
	if not show:
		release_all()
	visible = show
	_layout()


func _on_mode_changed(_touch: bool) -> void:
	_refresh_visibility()


func _on_paused_changed(_paused: bool) -> void:
	_refresh_visibility()


func _on_settings_changed(key: String) -> void:
	if key.begins_with("touch_") or key == "ui_scale":
		_layout()
