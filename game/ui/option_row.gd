class_name OptionRow
extends MenuItem
## Fila de un ajuste en Opciones: el nombre a la izquierda y el valor a la derecha. Con teclado
## o mando, izquierda y derecha cambian el valor (step) y aceptar ejecuta la acción de la fila
## (alternar, cambiar la calidad, esperar una tecla). Las filas numéricas llevan además «−» y
## «+» para ratón y toque (sin foco propio: el foco es siempre la fila). Si la fila es estrecha
## (celular en vertical) y al nombre no le queda sitio, el valor y sus «−»/«+» pasan a una
## segunda línea, alineados a la derecha.

## Pide cambiar el valor un paso (-1 o 1).
signal stepped(direction: int)

## Ancho reservado a la derecha para el valor (y los «−»/«+» si los hay).
const VALUE_WIDTH: float = 96.0
const STEP_BUTTON_WIDTH: float = 40.0
## Ancho mínimo del nombre en una sola línea; por debajo, la fila pasa a dos líneas.
const MIN_NAME_WIDTH: float = 160.0

var value_label: Label = null
## Verdadero si la fila está en dos líneas (nombre arriba, valor debajo).
var compact: bool = false
var _has_steppers: bool = false
var _value_box: HBoxContainer = null
var _style: StyleBoxEmpty = null
var _reserved: float = 0.0


## Prepara la fila con su nombre (ya traducido). Con «steppers», añade «−» y «+».
func setup_row(name_text: String, steppers: bool) -> void:
	text = name_text
	_has_steppers = steppers
	MenuStyle.style_flat_button(self, MenuStyle.ITEM_SIZE, MenuStyle.TEXT)
	# Los nombres van en minúsculas: sin el espacio entre letras de los ítems en mayúsculas.
	remove_theme_font_override("font")
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reserved = VALUE_WIDTH + (STEP_BUTTON_WIDTH * 2.0 if steppers else 0.0)
	_style = StyleBoxEmpty.new()
	_style.content_margin_left = MenuStyle.ROW_PADDING
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, _style)
	_build_value()
	_apply_layout()
	# Los «−»/«+» toman su alto táctil al entrar en pantalla: la segunda línea los sigue.
	_value_box.minimum_size_changed.connect(_apply_layout)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _style != null:
		var narrow := size.x - _reserved - MenuStyle.ROW_PADDING * 2.0 < MIN_NAME_WIDTH
		if narrow != compact:
			compact = narrow
			_apply_layout()


## Coloca el valor a la derecha (una línea) o debajo del nombre (dos líneas).
func _apply_layout() -> void:
	var line := _value_box.get_combined_minimum_size().y
	_style.content_margin_right = (
		MenuStyle.ROW_PADDING if compact else _reserved + MenuStyle.ROW_PADDING
	)
	_style.content_margin_bottom = line if compact else 0.0
	if compact:
		_value_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_value_box.offset_top = -line
		_value_box.offset_bottom = 0.0
		_value_box.offset_left = MenuStyle.ROW_PADDING
	else:
		_value_box.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		_value_box.offset_top = 0.0
		_value_box.offset_bottom = 0.0
		_value_box.offset_left = -_reserved - MenuStyle.ROW_PADDING
	_value_box.offset_right = -MenuStyle.ROW_PADDING
	update_minimum_size()


func _build_value() -> void:
	_value_box = HBoxContainer.new()
	_value_box.alignment = BoxContainer.ALIGNMENT_END
	_value_box.add_theme_constant_override("separation", 0)
	_value_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_value_box)
	if _has_steppers:
		_value_box.add_child(_stepper("−", -1))
	value_label = MenuStyle.label("", MenuStyle.ITEM_SIZE, MenuStyle.TEXT)
	value_label.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.size_flags_vertical = Control.SIZE_FILL
	_value_box.add_child(value_label)
	if _has_steppers:
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_value_box.add_child(_stepper("+", 1))


func _stepper(glyph: String, direction: int) -> TapButton:
	var button := TapButton.new()
	button.text = glyph
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(STEP_BUTTON_WIDTH, 0.0)
	MenuStyle.style_flat_button(button, MenuStyle.ITEM_SIZE, MenuStyle.TEXT_DIM)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(
		func() -> void:
			grab_focus()
			stepped.emit(direction)
	)
	return button


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		accept_event()
		stepped.emit(-1)
		return
	if event.is_action_pressed("ui_right", true):
		accept_event()
		stepped.emit(1)
		return
	super._gui_input(event)
