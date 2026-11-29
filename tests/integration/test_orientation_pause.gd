extends GutTest
@warning_ignore_start("unsafe_call_argument")
## En partida, con el celular en vertical aparece el aviso de girar y la partida se pausa (pide
## la pausa una vez); fuera de partida (inicio) el aviso no pide pausa.

var _was_touch: bool = false
var _was_active: bool = false
var _requests: int = 0
var _portrait_ok: bool = false


func before_each() -> void:
	_was_touch = Config.is_touch
	_was_active = InputRouter.gameplay_active
	_requests = 0
	_portrait_ok = TitleScreen.portrait_ok
	TitleScreen.portrait_ok = false
	EventBus.pause_requested.connect(_on_pause)


func after_each() -> void:
	Config.is_touch = _was_touch
	InputRouter.gameplay_active = _was_active
	TitleScreen.portrait_ok = _portrait_ok
	EventBus.pause_requested.disconnect(_on_pause)


func _on_pause() -> void:
	_requests += 1


func _notice(size: Vector2i) -> OrientationNotice:
	var host := SubViewport.new()
	host.disable_3d = true
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.size = size
	add_child_autofree(host)
	var notice := OrientationNotice.new()
	host.add_child(notice)
	return notice


func test_portrait_during_play_pauses_once() -> void:
	Config.is_touch = true
	InputRouter.gameplay_active = true
	var notice := _notice(Vector2i(360, 800))
	await wait_physics_frames(3)
	assert_true(notice._cover.visible, "se ve el aviso")
	assert_eq(_requests, 1, "pide la pausa una vez")


func test_portrait_outside_play_does_not_pause() -> void:
	Config.is_touch = true
	InputRouter.gameplay_active = false
	var notice := _notice(Vector2i(360, 800))
	await wait_physics_frames(3)
	assert_true(notice._cover.visible)
	assert_eq(_requests, 0)
