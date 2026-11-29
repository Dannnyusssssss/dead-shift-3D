extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Editor de la distribución táctil: se ven todos los botones (también los contextuales); se
## arrastran con el dedo o el ratón y se guardan en los ajustes; un botón no se queda en el
## centro libre ni encima de otro (vuelve a su sitio); con teclado, Tab elige y las flechas
## mueven; «Restablecer» vuelve a la distribución de fábrica y los controles la usan.

var _saved: Dictionary = {}
var _host: SubViewport = null


func before_each() -> void:
	_saved = SaveStore.load_settings()
	Settings.set_value("touch_layout", {})
	Settings.set_value("touch_button_scale", 1.0)


func after_each() -> void:
	for key: String in ["touch_layout", "touch_button_scale"]:
		Settings.set_value(key, _saved[key])


func _editor() -> TouchLayoutEditor:
	_host = SubViewport.new()
	_host.size = Vector2i(1280, 720)
	_host.disable_3d = true
	_host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_host)
	var editor := TouchLayoutEditor.new()
	_host.add_child(editor)
	editor.open()
	return editor


func _touch(editor: TouchLayoutEditor, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = at
	event.pressed = pressed
	editor._gui_input(event)


func _drag(editor: TouchLayoutEditor, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = at
	editor._gui_input(event)


func _key(editor: TouchLayoutEditor, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	editor._input(event)


func test_every_button_is_shown_even_contextual_ones() -> void:
	var editor := _editor()
	for id: String in TouchLayout.KINDS:
		var button := editor._buttons[id] as TouchButton
		assert_true(button.visible, "%s se ve en el editor" % id)
		assert_false(button.caption_label().text.is_empty(), "%s lleva su nombre" % id)


func test_drag_moves_and_saves_the_button() -> void:
	var editor := _editor()
	var start: Vector2 = editor.layout.centers["heal"]
	# Arriba a la izquierda queda sitio libre (fuera del centro y de la franja).
	var target := Vector2(200.0, 200.0)
	assert_true(editor.layout.allows("heal", target), "el destino es válido")
	_touch(editor, start, true)
	_drag(editor, start.lerp(target, 0.5))
	_drag(editor, target)
	_touch(editor, target, false)
	var saved: Dictionary = Settings.get_touch_layout()
	assert_true(saved.has("heal"), "se guardó en los ajustes")
	var center: Vector2 = editor.layout.centers["heal"]
	assert_almost_eq(center.x, target.x, 0.5)
	assert_almost_eq(center.y, target.y, 0.5)
	# Los controles de la partida usan la posición guardada.
	var controls := TouchControls.new()
	_host.add_child(controls)
	var used: Vector2 = controls.layout.centers["heal"]
	assert_almost_eq(used.x, target.x, 0.5, "los controles la usan")
	controls.queue_free()


func test_blocked_drop_returns_to_its_place() -> void:
	var editor := _editor()
	var start: Vector2 = editor.layout.centers["reload"]
	var middle := editor.layout.screen.size * 0.5
	_touch(editor, start, true)
	_drag(editor, middle)
	assert_true((editor._buttons["reload"] as TouchButton).warning, "avisa mientras no cabe")
	_touch(editor, middle, false)
	assert_eq(editor.layout.centers["reload"], start, "el centro libre no se ocupa")
	assert_false(Settings.get_touch_layout().has("reload"))
	assert_eq(editor._status.text, tr("touch_editor_blocked"))
	var other: Vector2 = editor.layout.centers["attack"]
	_touch(editor, start, true)
	_drag(editor, other)
	_touch(editor, other, false)
	assert_eq(editor.layout.centers["reload"], start, "encima de otro tampoco")


func test_keyboard_selects_and_moves() -> void:
	var editor := _editor()
	_key(editor, KEY_TAB)
	var ids: Array = TouchLayout.KINDS.keys()
	var first: String = ids[0]
	assert_eq(editor._selected, first, "Tab elige el primer botón")
	assert_true((editor._buttons[first] as TouchButton).toggled, "se marca el elegido")
	# Con sitio libre alrededor, las flechas lo mueven y se guarda.
	Settings.set_touch_position("heal", editor.layout.fraction_of(Vector2(200.0, 200.0)))
	editor._layout()
	while editor._selected != "heal":
		_key(editor, KEY_TAB)
	var before: Vector2 = editor.layout.centers["heal"]
	_key(editor, KEY_UP)
	var after: Vector2 = editor.layout.centers["heal"]
	assert_lt(after.y, before.y, "la flecha lo sube")
	assert_almost_eq(after.x, before.x, 0.5)
	_key(editor, KEY_ENTER)
	assert_eq(editor._selected, "", "Intro lo suelta")


func test_reset_restores_factory_layout() -> void:
	var editor := _editor()
	var factory: Vector2 = editor.layout.centers["map"]
	Settings.set_touch_position("map", Vector2(0.9, 0.9))
	editor._layout()
	assert_ne(editor.layout.centers["map"], factory)
	editor.reset()
	assert_eq(Settings.get_touch_layout(), {}, "sin posiciones propias")
	assert_eq(editor.layout.centers["map"], factory)
	assert_eq(editor._status.text, tr("touch_layout_reset_done"))


func test_options_rows_open_editor_and_reset() -> void:
	var host := SubViewport.new()
	host.size = Vector2i(1280, 720)
	host.disable_3d = true
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(host)
	var menu := OptionsMenu.new()
	host.add_child(menu)
	menu.open()
	menu._open_section("options_controls")
	for key: String in [
		"touch_labels", "touch_vibration", "action:touch_edit", "action:touch_reset"
	]:
		assert_true(menu._rows.has(key), "fila %s en Controles › Celular" % key)
	(menu._rows["action:touch_edit"] as OptionRow).pressed.emit()
	assert_true(menu._editor.visible, "Editar distribución abre el editor")
	menu._editor.close()
	assert_false(menu._editor.visible)
	Settings.set_touch_position("map", Vector2(0.9, 0.9))
	(menu._rows["action:touch_reset"] as OptionRow).pressed.emit()
	assert_eq(Settings.get_touch_layout(), {}, "Restablecer distribución")
	menu.close()
