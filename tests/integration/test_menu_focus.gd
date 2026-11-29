extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Foco en las listas con desplazamiento y en las filas en dos líneas (celular en vertical): con
## teclado, ratón y mando la barra de foco sigue a la fila, la lista se desplaza hasta ella,
## izquierda y derecha cambian el valor y aceptar ejecuta la fila aunque esté en dos líneas.

const BASE: Vector2 = Vector2(1280.0, 720.0)

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = SaveStore.load_settings()
	Settings.set_value("reduce_motion", true)


func after_each() -> void:
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	InputRouter.menu_open = false


## Ventana con el tamaño y la escala del lienzo de una pantalla de «css» píxeles.
func _host(css: Vector2i) -> SubViewport:
	var host := SubViewport.new()
	host.disable_3d = true
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.size = css
	var factor := minf(css.x / BASE.x, css.y / BASE.y)
	host.size_2d_override = Vector2i(roundi(css.x / factor), roundi(css.y / factor))
	host.size_2d_override_stretch = true
	add_child_autofree(host)
	return host


func _settle() -> void:
	for _frame: int in 4:
		await get_tree().process_frame


func _key(host: SubViewport, keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		host.push_input(event)


func _pad(host: SubViewport, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		host.push_input(event)


## Abre Controles en un celular en vertical: la lista se desplaza y hay filas en dos líneas.
func _open_controls(host: SubViewport) -> OptionsMenu:
	var menu := OptionsMenu.new()
	host.add_child(menu)
	menu.open()
	await _settle()
	menu._open_section("options_controls")
	await _settle()
	return menu


func _focused(host: SubViewport) -> Control:
	return host.gui_get_focus_owner()


## La barra está detrás de la fila con el foco y la fila se ve dentro de la lista.
func _check_focus(menu: OptionsMenu, host: SubViewport, label: String) -> void:
	var page: MenuList = menu._current
	var row := _focused(host)
	assert_not_null(row, label + ": hay foco")
	if row == null:
		return
	assert_eq(page.focused_row(), page._row_of(row), label + ": la barra sigue a la fila")
	assert_eq(page.bar_rect, page._row_rect(page._row_of(row)), label + ": barra en su sitio")
	# Tolerancia de una unidad de la lista (el desplazamiento es entero y el marco escala).
	var scale := menu._scroll.get_global_transform().get_scale().y
	var shown := menu._scroll.get_global_rect().grow(scale * 1.01)
	assert_true(shown.encloses(row.get_global_rect()), label + ": la lista llega a la fila")


func test_keyboard_walks_compact_rows_and_scroll_follows() -> void:
	var host := _host(Vector2i(360, 800))
	var menu: OptionsMenu = await _open_controls(host)
	var sensitivity: OptionRow = menu._rows["touch_sensitivity"]
	assert_true(sensitivity.compact, "en vertical la fila va en dos líneas")
	var page: MenuList = menu._current
	var rows := 0
	for child: Node in page.get_children():
		if child is OptionRow:
			rows += 1
	for step: int in rows + 2:
		_key(host, KEY_DOWN)
		await _settle()
		_check_focus(menu, host, "abajo %d" % step)
	assert_gt(menu._scroll.scroll_vertical, 0, "bajar desplazó la lista")
	for step: int in rows + 2:
		_key(host, KEY_UP)
		await _settle()
		_check_focus(menu, host, "arriba %d" % step)


func test_left_right_and_accept_work_on_two_line_rows() -> void:
	var host := _host(Vector2i(360, 800))
	var menu: OptionsMenu = await _open_controls(host)
	Settings.set_value("touch_sensitivity", 1.0)
	var sensitivity: OptionRow = menu._rows["touch_sensitivity"]
	sensitivity.grab_focus()
	await _settle()
	_check_focus(menu, host, "sensibilidad")
	_key(host, KEY_RIGHT)
	assert_almost_eq(Settings.get_float("touch_sensitivity"), 1.1, 0.001, "derecha sube")
	_key(host, KEY_LEFT)
	_key(host, KEY_LEFT)
	assert_almost_eq(Settings.get_float("touch_sensitivity"), 0.9, 0.001, "izquierda baja")
	var vibration: OptionRow = menu._rows["touch_vibration"]
	assert_true(vibration.compact)
	vibration.grab_focus()
	await _settle()
	_check_focus(menu, host, "vibración")
	var before := Settings.get_bool("touch_vibration")
	_key(host, KEY_ENTER)
	await _settle()
	assert_ne(Settings.get_bool("touch_vibration"), before, "aceptar alterna en dos líneas")


func test_gamepad_and_mouse_move_the_focus_bar() -> void:
	var host := _host(Vector2i(360, 800))
	var menu: OptionsMenu = await _open_controls(host)
	var first := _focused(host)
	_pad(host, JOY_BUTTON_DPAD_DOWN)
	await _settle()
	assert_ne(_focused(host), first, "la cruceta del mando mueve el foco")
	_check_focus(menu, host, "mando")
	var opacity: OptionRow = menu._rows["touch_opacity"]
	var before := Settings.get_float("touch_opacity")
	opacity.grab_focus()
	await _settle()
	_pad(host, JOY_BUTTON_DPAD_RIGHT)
	assert_ne(Settings.get_float("touch_opacity"), before, "la cruceta cambia el valor")
	# El ratón: pasar por encima de otra fila a la vista le da el foco y la barra la sigue.
	var labels: OptionRow = null
	var visible_area := menu._scroll.get_global_rect()
	for child: Node in menu._current.get_children():
		var candidate := child as OptionRow
		if candidate != null and candidate != opacity:
			if visible_area.encloses(candidate.get_global_rect()):
				labels = candidate
				break
	assert_not_null(labels, "otra fila a la vista")
	var motion := InputEventMouseMotion.new()
	var spot := labels.get_global_rect().get_center()
	var to_screen := host.get_final_transform()
	motion.position = to_screen * spot
	motion.global_position = motion.position
	host.push_input(motion)
	await _settle()
	assert_eq(_focused(host), labels, "el ratón da el foco a la fila")
	_check_focus(menu, host, "ratón")
