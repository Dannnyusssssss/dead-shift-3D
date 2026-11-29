class_name OptionRow
extends MenuItem
## Fila de un ajuste en Opciones: el nombre a la izquierda y el valor a la derecha. Con teclado
## o mando, izquierda y derecha cambian el valor (step) y aceptar ejecuta la acción de la fila
## (alternar, cambiar la calidad, esperar una tecla). Las filas numéricas llevan además «−» y
## «+» para ratón y toque (sin foco propio: el foco es siempre la fila).

## Pide cambiar el valor un paso (-1 o 1).
signal stepped(direction: int)

## Ancho reservado a la derecha para el valor (y los «−»/«+» si los hay).
const VALUE_WIDTH: float = 96.0
const STEP_BUTTON_WIDTH: float = 40.0

var value_label: Label = null
var _has_steppers: bool = false


## Prepara la fila con su nombre (ya traducido). Con «steppers», añade «−» y «+».
func setup_row(name_text: String, steppers: bool) -> void:
	text = name_text
	_has_steppers = steppers
	MenuStyle.style_flat_button(self, MenuStyle.ITEM_SIZE, MenuStyle.TEXT)
	# Los nombres van en minúsculas: sin el espacio entre letras de los ítems en mayúsculas.
	remove_theme_font_override("font")
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var reserved := VALUE_WIDTH + (STEP_BUTTON_WIDTH * 2.0 if steppers else 0.0)
	var box := StyleBoxEmpty.new()
	box.content_margin_left = MenuStyle.ROW_PADDING
	box.content_margin_right = reserved + MenuStyle.ROW_PADDING
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, box)
	_build_value(reserved)


func _build_value(reserved: float) -> void:
	var box := HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 0)
	box.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	box.offset_left = -reserved - MenuStyle.ROW_PADDING
	box.offset_right = -MenuStyle.ROW_PADDING
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	if _has_steppers:
		box.add_child(_stepper("−", -1))
	value_label = MenuStyle.label("", MenuStyle.ITEM_SIZE, MenuStyle.TEXT)
	value_label.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.size_flags_vertical = Control.SIZE_FILL
	box.add_child(value_label)
	if _has_steppers:
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(_stepper("+", 1))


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
