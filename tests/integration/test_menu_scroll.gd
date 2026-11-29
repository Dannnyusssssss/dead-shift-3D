extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Lista con desplazamiento táctil: un toque corto llega a la fila; un arrastre que pasa el
## umbral desplaza el contenido siguiendo al dedo y, al soltar, la fila no se pulsa; por debajo
## del umbral no se desplaza; la barra se arrastra con el dedo; con «Reducir movimiento» no hay
## inercia.

var _reduce_motion: bool = false
var _pressed: Array[int] = []


func before_each() -> void:
	_reduce_motion = Settings.get_bool("reduce_motion")
	Settings.set_value("reduce_motion", true)
	_pressed.clear()


func after_each() -> void:
	Settings.set_value("reduce_motion", _reduce_motion)


func _setup() -> Array:
	var host := SubViewport.new()
	host.disable_3d = true
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.size = Vector2i(1280, 720)
	add_child_autofree(host)
	var scroll := MenuScroll.new()
	scroll.position = Vector2(100.0, 100.0)
	scroll.size = Vector2(400.0, 300.0)
	host.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	scroll.add_child(box)
	for i: int in 20:
		var button := TapButton.new()
		button.text = "Fila %d" % i
		button.custom_minimum_size = Vector2(0.0, 60.0)
		button.pressed.connect(func() -> void: _pressed.append(i))
		box.add_child(button)
	return [host, scroll]


func _touch(host: SubViewport, at: Vector2, pressed: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	host.push_input(event)


func _drag(host: SubViewport, at: Vector2, index: int = 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	host.push_input(event)


func _settle() -> void:
	for _frame: int in 3:
		await get_tree().process_frame


func test_short_tap_reaches_row() -> void:
	var parts := _setup()
	var host: SubViewport = parts[0]
	await _settle()
	_touch(host, Vector2(200.0, 130.0), true)
	_drag(host, Vector2(203.0, 133.0))
	_touch(host, Vector2(203.0, 133.0), false)
	assert_eq(_pressed, [0] as Array[int], "el toque corto pulsa la fila")


func test_drag_scrolls_and_does_not_press() -> void:
	var parts := _setup()
	var host: SubViewport = parts[0]
	var scroll: MenuScroll = parts[1]
	await _settle()
	_touch(host, Vector2(200.0, 350.0), true)
	_drag(host, Vector2(200.0, 345.0))
	assert_eq(scroll.scroll_vertical, 0, "bajo el umbral no se mueve")
	_drag(host, Vector2(200.0, 300.0))
	_drag(host, Vector2(200.0, 230.0))
	assert_eq(scroll.scroll_vertical, 120, "el contenido sigue al dedo")
	_touch(host, Vector2(200.0, 230.0), false)
	assert_eq(_pressed.size(), 0, "soltar tras arrastrar no pulsa")
	await _settle()
	assert_eq(scroll.scroll_vertical, 120, "sin inercia con «Reducir movimiento»")


func test_scrollbar_drags_with_finger() -> void:
	var parts := _setup()
	var host: SubViewport = parts[0]
	var scroll: MenuScroll = parts[1]
	await _settle()
	var bar := scroll.get_v_scroll_bar()
	assert_true(bar.visible, "hay barra")
	var start := bar.get_global_rect().get_center() - Vector2(0.0, bar.size.y * 0.4)
	_touch(host, start, true)
	_drag(host, start + Vector2(0.0, 60.0))
	assert_gt(scroll.scroll_vertical, 200, "la barra mueve todo el contenido en proporción")
	_touch(host, start + Vector2(0.0, 60.0), false)
	assert_eq(_pressed.size(), 0)
