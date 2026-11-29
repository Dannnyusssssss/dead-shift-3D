extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Lista de menú: la barra sigue a la fila con el foco, las notas nunca reciben el foco, los ítems
## ocultos se saltan, Esc pide volver, la barra no parpadea con «Reducir destellos» ni más de una
## vez cada FLICKER_MIN_GAP segundos, y las filas tocables miden al menos 48 px CSS.

var _saved_flashes: bool = false


func before_each() -> void:
	_saved_flashes = Settings.get_bool("reduce_flashes")


func after_each() -> void:
	Settings.set_value("reduce_flashes", _saved_flashes)


func _list() -> MenuList:
	var frame := MenuFrame.new()
	add_child_autofree(frame)
	var list := MenuList.new()
	frame.content.add_child(list)
	list.custom_minimum_size = Vector2(300.0, 0.0)
	return list


func test_bar_follows_focus_and_skips_notes() -> void:
	var list := _list()
	var hidden := list.add_item("Oculto", func() -> void: pass)
	hidden.visible = false
	list.add_note("Nota")
	var first := list.add_item("Uno", func() -> void: pass)
	var second := list.add_item("Dos", func() -> void: pass)
	await wait_frames(2)
	list.focus_first()
	assert_eq(get_viewport().gui_get_focus_owner(), first, "se salta lo oculto y las notas")
	assert_eq(list.focused_row(), first)
	second.grab_focus()
	await wait_seconds(MenuStyle.BAR_SLIDE + 0.1)
	assert_eq(list.focused_row(), second)
	assert_almost_eq(list.bar_rect.position.y, second.position.y, 0.5, "la barra llegó")
	assert_almost_eq(list.bar_rect.size.y, second.size.y, 0.5)


func test_escape_asks_to_go_back() -> void:
	var list := _list()
	list.add_item("Uno", func() -> void: pass)
	await wait_frames(2)
	list.focus_first()
	watch_signals(list)
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	list.call("_unhandled_input", cancel)
	assert_signal_emitted(list, "back_requested")


func test_items_run_their_action() -> void:
	var list := _list()
	var calls: Array[int] = []
	var item := list.add_item("Uno", func() -> void: calls.append(1))
	item.pressed.emit()
	assert_eq(calls, [1] as Array[int])


func test_bar_flicker_respects_reduce_flashes_and_gap() -> void:
	var list := _list()
	var first := list.add_item("Uno", func() -> void: pass)
	var second := list.add_item("Dos", func() -> void: pass)
	await wait_frames(2)
	Settings.set_value("reduce_flashes", true)
	list.focus_first()
	second.grab_focus()
	await wait_frames(2)
	assert_eq(list.bar_alpha, 1.0, "con «Reducir destellos» la barra no parpadea")
	Settings.set_value("reduce_flashes", false)
	list.set("_last_flicker_ms", -100000)
	first.grab_focus()
	var first_flicker: int = list.get("_last_flicker_ms")
	second.grab_focus()
	assert_eq(list.get("_last_flicker_ms"), first_flicker, "dos cambios seguidos: un parpadeo")


func test_rows_are_tall_enough_to_touch() -> void:
	var list := _list()
	var item := list.add_item("Uno", func() -> void: pass)
	await wait_frames(2)
	var physical := (
		item.size.y
		* get_viewport().get_final_transform().get_scale().y
		* item.get_global_transform_with_canvas().get_scale().y
	)
	var css := physical / maxf(DisplayServer.screen_get_scale(), 1.0)
	assert_gte(css + 0.5, MenuStyle.MIN_ROW_PX, "al menos 48 px CSS")
