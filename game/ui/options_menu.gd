class_name OptionsMenu
extends Control
## Opciones con el estilo de lista de los menús: primero las secciones (Controles, Gráficos,
## Audio, Accesibilidad; los ajustes del celular van en Controles), «Restaurar valores»,
## «Borrar datos guardados» (solo desde la pantalla de inicio, en rojo y con confirmación
## doble) y «Atrás». Cada sección es otra lista
## con sus ajustes: izquierda y derecha cambian el valor; con ratón o toque, «−» y «+». Los
## cambios se aplican y se guardan al momento a través de Settings, que los valida. Esc o el
## botón de cancelar del mando vuelven atrás. Se abre desde el menú de inicio y desde la pausa.

signal closed
## Se borraron los datos guardados (desde la pantalla de inicio).
signal data_deleted

const QUALITY_KEYS: Array[String] = [
	"quality_minimum", "quality_low", "quality_medium", "quality_high"
]
## Ajustes numéricos: clave, texto, paso, y si se muestra como porcentaje.
const NUMBERS: Array = [
	["fov", "option_fov", 5.0, false],
	["mouse_sensitivity", "option_mouse_sensitivity", 0.1, false],
	["touch_sensitivity", "option_touch_sensitivity", 0.1, false],
	["volume_master", "option_volume_master", 0.1, true],
	["volume_music", "option_volume_music", 0.1, true],
	["volume_sfx", "option_volume_sfx", 0.1, true],
	["volume_ambience", "option_volume_ambience", 0.1, true],
	["touch_button_scale", "option_touch_button_scale", 0.05, true],
	["touch_opacity", "option_touch_opacity", 0.1, true],
	["ui_scale", "option_ui_scale", 0.1, true],
]
## Ajustes de sí/no: clave y texto.
const TOGGLES: Array = [
	["invert_y", "option_invert_y"],
	["head_bob", "option_head_bob"],
	["show_performance", "pause_performance"],
	["auto_quality", "option_auto_quality"],
	["aim_assist", "option_aim_assist"],
	["reduce_motion", "option_reduce_motion"],
	["reduce_flashes", "option_reduce_flashes"],
	["reduce_gore", "option_reduce_gore"],
	["subtitles", "option_subtitles"],
	["tips", "option_tips"],
	["touch_labels", "option_touch_labels"],
	["touch_vibration", "option_touch_vibration"],
]
## Filas que hacen algo al pulsarlas (no tienen valor): clave y texto.
const ACTION_ROWS: Dictionary = {
	"action:touch_edit": "option_touch_edit",
	"action:touch_reset": "option_touch_reset",
}
## Secciones: título y qué filas lleva (claves de ajustes, «quality», «bindings» o notas
## «note:clave_de_texto» y títulos «heading:clave_de_texto»).
const SECTIONS: Array = [
	[
		"options_controls",
		[
			"heading:options_controls_pc",
			"note:options_controls_pc_fixed",
			"mouse_sensitivity",
			"invert_y",
			"bindings",
			"heading:options_controls_touch",
			"touch_sensitivity",
			"touch_button_scale",
			"touch_opacity",
			"aim_assist",
			"touch_labels",
			"touch_vibration",
			"action:touch_edit",
			"action:touch_reset",
			"note:options_controls_touch_note",
		]
	],
	["options_image", ["quality", "auto_quality", "fov", "show_performance", "head_bob"]],
	["options_sound", ["volume_master", "volume_music", "volume_sfx", "volume_ambience"]],
	[
		"options_accessibility",
		["ui_scale", "reduce_motion", "reduce_flashes", "reduce_gore", "subtitles", "tips"]
	],
]

## Muestra «Borrar datos guardados» (solo desde la pantalla de inicio, nunca en la pausa).
var allow_delete_data: bool = false
## Acción que espera una tecla nueva ("" = ninguna).
var waiting_action: String = ""

var _rows: Dictionary = {}
var _binding_buttons: Dictionary = {}
var _status: Label = null
## Aviso de la reasignación de teclas, justo debajo de la lista de teclas.
var _bindings_status: Label = null
var _frame: MenuFrame = null
var _heading: Label = null
var _scroll: MenuScroll = null
## Filas del bloque del celular en Controles (van primero si se juega con el dedo).
var _touch_block: Array[Control] = []
var _building_touch: bool = false
var _root: MenuList = null
var _pages: Dictionary = {}
var _section_items: Dictionary = {}
var _current: MenuList = null
var _delete_item: MenuItem = null
var _confirm: ConfirmDialog = null
var _delete_step: int = 0
var _editor: TouchLayoutEditor = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = MenuStyle.PAGE_SHADE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_frame = MenuFrame.new()
	add_child(_frame)
	_heading = MenuStyle.label(tr("options_title").to_upper(), MenuStyle.HEADING_SIZE)
	_heading.add_theme_font_override("font", MenuStyle.title_font())
	_frame.content.add_child(_heading)
	_scroll = MenuScroll.new()
	_frame.content.add_child(_scroll)
	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(holder)
	_build_root(holder)
	for section: Array in SECTIONS:
		_build_page(holder, str(section[0]), section[1] as Array)
	_editor = TouchLayoutEditor.new()
	add_child(_editor)
	_editor.closed.connect(_on_editor_closed)
	_confirm = ConfirmDialog.new()
	add_child(_confirm)
	_confirm.confirmed.connect(_on_delete_confirmed)
	_confirm.cancelled.connect(_on_delete_cancelled)
	_frame.layout_changed.connect(_layout)
	# Al cambiar de página el mínimo de la lista cambia un fotograma después: se recoloca
	# entonces (si no, la lista se queda con el ancho de la página anterior).
	_scroll.minimum_size_changed.connect(_layout_later)
	_heading.resized.connect(_layout_later)
	EventBus.settings_changed.connect(func(_key: String) -> void: _refresh())


func open() -> void:
	visible = true
	waiting_action = ""
	_status.text = ""
	_bindings_status.text = ""
	_delete_item.visible = allow_delete_data
	InputRouter.menu_open = true
	InputRouter.release_capture()
	_frame.refresh()
	_refresh()
	_order_controls()
	_show_page(_root, "options_title")


func close() -> void:
	if not visible:
		return
	visible = false
	waiting_action = ""
	if _editor.visible:
		_editor.close()
	InputRouter.menu_open = false
	closed.emit()


## Texto que muestra la fila de la tecla de una acción.
func _binding_value(action: String) -> String:
	return (_binding_buttons[action] as OptionRow).value_label.text


func _build_root(holder: VBoxContainer) -> void:
	_root = MenuList.new()
	holder.add_child(_root)
	for section: Array in SECTIONS:
		var key: String = section[0]
		_section_items[key] = _root.add_item(tr(key), _open_section.bind(key))
	_root.add_item(tr("options_reset"), _on_reset)
	_delete_item = _root.add_item(tr("start_delete_data"), _on_delete, true)
	_root.add_item(tr("menu_back"), close)
	_status = _root.add_note("")
	_root.back_requested.connect(close)


func _build_page(holder: VBoxContainer, key: String, rows: Array) -> void:
	var page := MenuList.new()
	page.visible = false
	holder.add_child(page)
	for entry: Variant in rows:
		_add_row(page, str(entry))
	_building_touch = false
	page.add_item(tr("menu_back"), _back_to_root)
	page.back_requested.connect(_back_to_root)
	_pages[key] = page


## En Controles, el bloque del celular va primero si se juega con el dedo y tras el del
## teclado si no.
func _order_controls() -> void:
	if _touch_block.is_empty():
		return
	var page := _touch_block[0].get_parent()
	for i: int in _touch_block.size():
		# Arriba, en orden; o una tras otra justo antes de ATRÁS (la última fila).
		var target := i if InputRouter.touch_mode else page.get_child_count() - 2
		page.move_child(_touch_block[i], target)


func _open_section(key: String) -> void:
	_show_page(_pages[key] as MenuList, key)


func _back_to_root() -> void:
	var from := _current
	_show_page(_root, "options_title")
	for key: String in _pages:
		if _pages[key] == from:
			_root.focus_quietly(_section_items[key] as Control)


## Muestra una lista (la de secciones o la de una sección) con su título.
func _show_page(page: MenuList, title_key: String) -> void:
	waiting_action = ""
	_root.visible = page == _root
	for key: String in _pages:
		var other: MenuList = _pages[key]
		other.visible = other == page
	_current = page
	_heading.text = tr(title_key).to_upper()
	_scroll.scroll_vertical = 0
	_layout()
	_layout_later()
	page.focus_first()
	page.reveal()


func _add_row(page: MenuList, key: String) -> void:
	if key == "heading:options_controls_touch":
		_building_touch = true
	var count := page.get_child_count()
	if ACTION_ROWS.has(key):
		_add_action_row(page, key)
	else:
		_add_row_kind(page, key)
	if _building_touch:
		for i: int in range(count, page.get_child_count()):
			_touch_block.append(page.get_child(i) as Control)


func _add_row_kind(page: MenuList, key: String) -> void:
	if key.begins_with("heading:"):
		var heading := page.add_note(tr(key.trim_prefix("heading:")).to_upper(), MenuStyle.TEXT)
		heading.add_theme_font_size_override("font_size", MenuStyle.ITEM_SIZE)
		(heading.get_parent() as MarginContainer).add_theme_constant_override("margin_top", 14)
		return
	if key.begins_with("note:"):
		page.add_note(tr(key.trim_prefix("note:")))
		return
	if key == "quality":
		var quality := _row(page, tr("pause_quality"), false, "quality")
		quality.pressed.connect(_on_quality)
		quality.stepped.connect(_on_quality_step)
		return
	if key == "bindings":
		_add_bindings(page)
		return
	for spec: Array in NUMBERS:
		if spec[0] == key:
			var step: float = spec[2]
			var row := _row(page, tr(str(spec[1])), true, key)
			row.stepped.connect(func(direction: int) -> void: _on_step(key, step * direction))
			return
	for spec: Array in TOGGLES:
		if spec[0] == key:
			var row := _row(page, tr(str(spec[1])), false, key)
			row.pressed.connect(_on_toggle.bind(key))
			row.stepped.connect(func(_direction: int) -> void: _on_toggle(key))
			return


## Fila sin valor que hace algo al pulsarla (editar o restablecer la distribución táctil).
func _add_action_row(page: MenuList, key: String) -> void:
	var text_key: String = ACTION_ROWS[key]
	var row := _row(page, tr(text_key), false, key)
	row.value_label.text = ""
	row.pressed.connect(_open_editor if key == "action:touch_edit" else _on_touch_reset)


func _row(page: MenuList, name_text: String, steppers: bool, key: String) -> OptionRow:
	var row := OptionRow.new()
	row.setup_row(name_text, steppers)
	row.pressed.connect(func() -> void: AudioDirector.play(MenuStyle.SOUND_CONFIRM))
	page.add_child(row)
	_rows[key] = row
	return row


func _add_bindings(page: MenuList) -> void:
	page.add_note(tr("options_bindings_note"))
	for action: String in SettingsSchema.REBINDABLE:
		var row := _row(page, tr("action_" + action), false, "bind:" + action)
		row.pressed.connect(_on_rebind.bind(action))
		_binding_buttons[action] = row
	# El aviso va justo debajo de las teclas para que se vea sin desplazarse hasta el final.
	_bindings_status = MenuStyle.label("", MenuStyle.SMALL_SIZE, MenuStyle.TEXT)
	_bindings_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_bindings_status)


## Espera de una tecla para reasignar: Esc cancela; la tecla se valida en Settings.
func _input(event: InputEvent) -> void:
	if not visible or waiting_action.is_empty():
		return
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var key_event: InputEventKey = event
	var keycode := key_event.physical_keycode
	var action := waiting_action
	waiting_action = ""
	if keycode == KEY_ESCAPE:
		_bindings_status.text = ""
		_refresh()
		return
	if not SettingsSchema.is_allowed_key(keycode):
		_bindings_status.text = tr("options_key_reserved")
		_refresh()
		return
	var owner := Settings.binding_owner(keycode, action)
	var old_label := InputRouter.key_label(action)
	if not Settings.set_binding(action, keycode):
		_bindings_status.text = tr("options_key_in_use")
	elif owner.is_empty():
		_bindings_status.text = (
			tr("options_key_assigned") % [OS.get_keycode_string(keycode), tr("action_" + action)]
		)
	else:
		_bindings_status.text = (
			tr("options_key_swapped")
			% [
				OS.get_keycode_string(keycode),
				tr("action_" + action),
				tr("action_" + owner),
				old_label,
			]
		)
	_refresh()


func _refresh() -> void:
	if _rows.is_empty():
		return
	var quality: OptionRow = _rows["quality"]
	quality.value_label.text = tr(
		QUALITY_KEYS[clampi(Settings.get_int("quality"), 0, QUALITY_KEYS.size() - 1)]
	)
	for spec: Array in NUMBERS:
		var key: String = spec[0]
		var label := (_rows[key] as OptionRow).value_label
		var value := Settings.get_float(key)
		var percent: bool = spec[3]
		label.text = "%d %%" % roundi(value * 100.0) if percent else "%.1f" % value
		if key == "fov":
			label.text = "%d°" % roundi(value)
	for spec: Array in TOGGLES:
		var key: String = spec[0]
		var label := (_rows[key] as OptionRow).value_label
		label.text = tr("option_on") if Settings.get_bool(key) else tr("option_off")
	for action: String in _binding_buttons:
		var label := (_binding_buttons[action] as OptionRow).value_label
		label.text = (
			tr("options_press_key") if action == waiting_action else InputRouter.key_label(action)
		)


func _on_quality() -> void:
	Settings.set_value("quality", (Settings.get_int("quality") + 1) % QUALITY_KEYS.size())


func _on_quality_step(direction: int) -> void:
	var level := clampi(Settings.get_int("quality") + direction, 0, QUALITY_KEYS.size() - 1)
	Settings.set_value("quality", level)


func _on_step(key: String, step: float) -> void:
	Settings.set_value(key, snappedf(Settings.get_float(key) + step, 0.01))


func _on_toggle(key: String) -> void:
	Settings.set_value(key, not Settings.get_bool(key))


func _on_rebind(action: String) -> void:
	if InputRouter.touch_mode:
		_bindings_status.text = tr("options_bindings_keyboard_only")
		return
	waiting_action = action
	_bindings_status.text = tr("options_press_key_hint")
	_refresh()


func _on_reset() -> void:
	for spec: Array in NUMBERS:
		var key: String = spec[0]
		var default_spec: Array = SettingsSchema.FLOATS[key]
		Settings.set_value(key, default_spec[2])
	for spec: Array in TOGGLES:
		var key: String = spec[0]
		Settings.set_value(key, SettingsSchema.BOOLS[key])
	Settings.reset_bindings()
	Settings.reset_touch_layout()
	_bindings_status.text = ""
	_status.text = tr("options_reset_done")


## Editor de la distribución táctil, encima de las opciones.
func _open_editor() -> void:
	_frame.visible = false
	_editor.open()


func _on_editor_closed() -> void:
	_frame.visible = true
	_current.focus_quietly(_rows["action:touch_edit"] as Control)


## Restablecer la distribución: la fila lo confirma en su valor.
func _on_touch_reset() -> void:
	Settings.reset_touch_layout()
	(_rows["action:touch_reset"] as OptionRow).value_label.text = tr("touch_reset_short")


## Borrar datos: primera pregunta; si se acepta, la segunda («Esto no se puede deshacer»).
func _on_delete() -> void:
	_delete_step = 1
	# La pregunta se lee sola: la lista de detrás se esconde mientras dura.
	_frame.visible = false
	_confirm.ask(tr("options_delete_question"), tr("options_delete_accept"), false)


func _on_delete_confirmed() -> void:
	if _delete_step == 1:
		_delete_step = 2
		_confirm.ask(tr("options_delete_final"), tr("options_delete_accept"), true)
		return
	_delete_step = 0
	_frame.visible = true
	SaveStore.delete_all()
	Settings.reset_to_defaults()
	_status.text = tr("start_deleted")
	_root.focus_quietly(_delete_item)
	data_deleted.emit()


func _on_delete_cancelled() -> void:
	_delete_step = 0
	_frame.visible = true
	_root.focus_quietly(_delete_item)


func _layout_later() -> void:
	if not is_queued_for_deletion():
		_layout.call_deferred()


## Título arriba a la izquierda y la lista debajo, con desplazamiento si no cabe.
func _layout() -> void:
	if _frame == null:
		return
	var area := _frame.content.size
	var margin := maxf(_frame.size.x * MenuStyle.SIDE_MARGIN, 16.0)
	var top := maxf(area.y * 0.06, 12.0)
	_heading.position = Vector2(margin, top)
	MenuStyle.fit_heading(_heading, area.x - margin * 2.0)
	var list_top := top + _heading.size.y + 10.0
	var width := minf(area.x - margin * 2.0 + MenuStyle.ROW_PADDING, 640.0)
	_scroll.position = Vector2(margin - MenuStyle.ROW_PADDING, list_top)
	_scroll.size = Vector2(width, maxf(area.y - list_top - top * 0.6, 60.0))
	for page: MenuList in [_root] + _pages.values():
		page.custom_minimum_size = Vector2(width, 0.0)
	_status.custom_minimum_size = Vector2(width - MenuStyle.ROW_PADDING * 2.0, 0.0)
	_bindings_status.custom_minimum_size = Vector2(width - MenuStyle.ROW_PADDING * 2.0, 0.0)
