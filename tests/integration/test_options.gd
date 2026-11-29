extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Opciones aplicadas y conservadas: el menú cambia valores con «−»/«+» y alterna sí/no, los
## ajustes se guardan validados, la tecla reasignada llega al InputMap y vuelve a la de fábrica
## al restaurar, una tecla en uso se intercambia con la otra acción (con aviso junto a las
## teclas) y las reservadas no cambian nada, los volúmenes llegan a los canales de audio y los
## ajustes manipulados vuelven a valores válidos. El menú es una lista de secciones con
## ATRÁS; izquierda y derecha cambian el valor de la fila con el foco; «Borrar datos guardados»
## solo existe desde la pantalla de inicio y pide dos confirmaciones. Deja los ajustes como
## estaban.

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = SaveStore.load_settings()


func after_each() -> void:
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	InputRouter.menu_open = false


func _menu() -> OptionsMenu:
	var menu := OptionsMenu.new()
	add_child_autofree(menu)
	return menu


func test_step_buttons_change_and_persist_values() -> void:
	Settings.set_value("fov", 75.0)
	var menu := _menu()
	menu.open()
	menu._on_step("fov", 5.0)
	assert_eq(Settings.get_float("fov"), 80.0)
	assert_eq(SaveStore.load_settings()["fov"], 80.0, "se guarda")
	for _press: int in 20:
		menu._on_step("fov", 5.0)
	assert_eq(Settings.get_float("fov"), 100.0, "no pasa del máximo")
	menu.close()
	assert_false(menu.visible)


func test_toggles_and_quality_cycle() -> void:
	Settings.set_value("reduce_flashes", false)
	var menu := _menu()
	menu._on_toggle("reduce_flashes")
	assert_true(Settings.get_bool("reduce_flashes"))
	var quality := Settings.get_int("quality")
	menu._on_quality()
	assert_eq(Settings.get_int("quality"), (quality + 1) % (SettingsSchema.QUALITY_HIGH + 1))


func test_rebinding_reaches_input_map_and_reset_restores() -> void:
	Settings.reset_bindings()
	assert_true(Settings.set_binding("reload", KEY_T))
	assert_eq(InputRouter.key_label("reload"), OS.get_keycode_string(KEY_T))
	var event := InputEventKey.new()
	event.physical_keycode = KEY_T
	assert_true(InputMap.action_has_event("reload", event))
	assert_true(Settings.set_binding("interact", KEY_T), "ya en uso: se intercambian")
	assert_eq(InputRouter.key_label("interact"), OS.get_keycode_string(KEY_T))
	assert_eq(InputRouter.key_label("reload"), OS.get_keycode_string(KEY_E), "recibe la de usar")
	Settings.reset_bindings()
	assert_eq(InputRouter.key_label("reload"), OS.get_keycode_string(KEY_R))
	var mouse_events := 0
	for existing: InputEvent in InputMap.action_get_events("weapon_next"):
		if existing is InputEventMouseButton:
			mouse_events += 1
	assert_eq(mouse_events, 1, "la rueda del ratón se conserva")


func _key_event(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _has_key(action: String, keycode: Key) -> bool:
	return InputMap.action_has_event(action, _key_event(keycode))


func test_swap_with_secondary_default_key_frees_the_other_defaults() -> void:
	Settings.reset_bindings()
	assert_true(Settings.set_binding("throw", KEY_C), "C es la segunda tecla de agacharse")
	assert_true(_has_key("throw", KEY_C))
	assert_true(_has_key("crouch", KEY_G), "agacharse recibe la de lanzar")
	assert_false(_has_key("crouch", KEY_C))
	assert_false(_has_key("crouch", KEY_CTRL), "una acción reasignada tiene una sola tecla")
	assert_eq(Settings.binding_owner(KEY_CTRL, ""), "", "Ctrl queda libre")
	Settings.reset_bindings()
	assert_true(_has_key("crouch", KEY_CTRL))
	assert_true(_has_key("crouch", KEY_C))


func test_swap_twice_keeps_every_key_unique() -> void:
	Settings.reset_bindings()
	assert_true(Settings.set_binding("move_forward", KEY_S))
	assert_true(Settings.set_binding("move_back", KEY_S), "se deshace el intercambio")
	assert_true(_has_key("move_back", KEY_S))
	assert_true(_has_key("move_forward", KEY_W))
	var seen: Array[int] = []
	for action: String in SettingsSchema.REBINDABLE:
		for keycode: int in Settings.action_keys(action):
			assert_false(seen.has(keycode), "tecla repetida: %d" % keycode)
			seen.append(keycode)
	Settings.reset_bindings()


func test_rejected_keys_change_nothing() -> void:
	Settings.reset_bindings()
	assert_true(Settings.set_binding("reload", KEY_T))
	var rejected: Array[int] = [KEY_P, KEY_ESCAPE, KEY_1, KEY_ENTER, KEY_F5]
	for keycode: int in rejected:
		assert_false(Settings.set_binding("interact", keycode), "reservada: %d" % keycode)
	assert_false(Settings.set_binding("no_existe", KEY_B))
	assert_eq(Settings.get_bindings(), {"reload": KEY_T})
	Settings.reset_bindings()


func test_menu_rebind_flow_shows_the_swap_next_to_the_keys() -> void:
	Settings.reset_bindings()
	var was_touch := InputRouter.touch_mode
	InputRouter.touch_mode = false
	var menu := _menu()
	menu.open()
	menu._on_rebind("interact")
	assert_eq(menu.waiting_action, "interact")
	assert_eq(menu._bindings_status.text, tr("options_press_key_hint"))
	var last_row: OptionRow = menu._binding_buttons["weapon_next"]
	assert_eq(menu._bindings_status.get_parent(), last_row.get_parent(), "en la misma lista")
	assert_eq(menu._bindings_status.get_index(), last_row.get_index() + 1, "aviso bajo las teclas")
	menu._input(_key_event(KEY_F))
	assert_eq(menu.waiting_action, "")
	assert_true(_has_key("interact", KEY_F))
	assert_true(_has_key("flashlight", KEY_E), "la linterna recibe la de usar")
	assert_string_contains(menu._bindings_status.text, tr("action_flashlight"))
	assert_eq(menu._binding_value("interact"), OS.get_keycode_string(KEY_F))
	menu._on_rebind("reload")
	menu._input(_key_event(KEY_P))
	assert_eq(menu._bindings_status.text, tr("options_key_reserved"))
	assert_true(_has_key("reload", KEY_R), "la reservada no cambia nada")
	InputRouter.touch_mode = true
	menu._on_rebind("reload")
	assert_eq(menu.waiting_action, "")
	assert_eq(menu._bindings_status.text, tr("options_bindings_keyboard_only"))
	InputRouter.touch_mode = was_touch
	Settings.reset_bindings()


func test_volumes_reach_audio_buses() -> void:
	Settings.set_value("volume_sfx", 0.0)
	var sfx := AudioServer.get_bus_index("SFX")
	assert_gte(sfx, 0, "existe el canal de efectos")
	assert_true(AudioServer.is_bus_mute(sfx), "volumen 0 silencia")
	Settings.set_value("volume_sfx", 0.5)
	assert_false(AudioServer.is_bus_mute(sfx))
	assert_almost_eq(AudioServer.get_bus_volume_db(sfx), linear_to_db(0.5), 0.01)
	for bus_name: String in ["Music", "Ambience"]:
		assert_gte(AudioServer.get_bus_index(bus_name), 0, bus_name)


func test_tampered_values_fall_back_to_valid_ones() -> void:
	Settings.set_value("fov", 9999.0)
	assert_eq(Settings.get_float("fov"), 100.0)
	Settings.set_value("subtitles", "sí")
	assert_true(Settings.get_bool("subtitles") is bool)
	Settings.set_value("no_existe", 5)
	assert_false(SaveStore.load_settings().has("no_existe"))


func test_sections_open_and_back_returns_to_the_list() -> void:
	var menu := _menu()
	menu.open()
	var root: MenuList = menu._root
	assert_true(root.visible, "primero la lista de secciones")
	menu._open_section("options_sound")
	var page: MenuList = menu._pages["options_sound"]
	assert_true(page.visible)
	assert_false(root.visible)
	assert_true(page.is_ancestor_of(menu.get_viewport().gui_get_focus_owner()), "foco en la página")
	page.back_requested.emit()
	assert_true(root.visible, "ATRÁS vuelve a las secciones")
	assert_eq(
		menu.get_viewport().gui_get_focus_owner(),
		menu._section_items["options_sound"],
		"con el foco en la sección de la que venía"
	)
	root.back_requested.emit()
	assert_false(menu.visible, "ATRÁS en las secciones cierra")


func test_left_and_right_change_the_focused_row() -> void:
	Settings.set_value("volume_music", 0.5)
	var menu := _menu()
	menu.open()
	var row: OptionRow = menu._rows["volume_music"]
	row.stepped.emit(1)
	assert_almost_eq(Settings.get_float("volume_music"), 0.6, 0.001, "derecha sube")
	row.stepped.emit(-1)
	row.stepped.emit(-1)
	assert_almost_eq(Settings.get_float("volume_music"), 0.4, 0.001, "izquierda baja")
	assert_eq(row.value_label.text, "40 %")
	var toggle: OptionRow = menu._rows["reduce_flashes"]
	var before := Settings.get_bool("reduce_flashes")
	toggle.stepped.emit(1)
	assert_ne(Settings.get_bool("reduce_flashes"), before, "en un sí/no, alterna")


func test_delete_data_only_from_title_and_twice_confirmed() -> void:
	var menu := _menu()
	menu.open()
	assert_false(menu._delete_item.visible, "desde la pausa no se borra nada")
	menu.close()
	menu.allow_delete_data = true
	menu.open()
	assert_true(menu._delete_item.visible)
	SaveStore.save_game({"version": 1})
	watch_signals(menu)
	menu._on_delete()
	var dialog: ConfirmDialog = menu._confirm
	assert_true(dialog.visible, "primera pregunta")
	dialog.call("_on_accept")
	assert_true(dialog.visible, "segunda pregunta")
	assert_true((dialog.get("_warning") as Label).visible, "«Esto no se puede deshacer»")
	assert_true(SaveStore.has_game(), "todavía no se borró nada")
	dialog.call("_on_cancel")
	assert_true(SaveStore.has_game(), "cancelar en la segunda tampoco borra")
	assert_signal_not_emitted(menu, "data_deleted")
	menu._on_delete()
	dialog.call("_on_accept")
	dialog.call("_on_accept")
	assert_false(SaveStore.has_game(), "borrado tras las dos confirmaciones")
	assert_signal_emitted(menu, "data_deleted")
