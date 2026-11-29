class_name ConfirmDialog
extends Control
## Confirmación de una acción peligrosa: oscurece lo de detrás y muestra la pregunta con dos
## opciones en lista, la segura primero y con el foco (CANCELAR) y la peligrosa después, en rojo.
## Las irreversibles añaden «Esto no se puede deshacer». Esc también cancela.

signal confirmed
signal cancelled

var _frame: MenuFrame = null
var _message: Label = null
var _warning: Label = null
var _list: MenuList = null
var _cancel: MenuItem = null
var _accept: MenuItem = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = MenuStyle.OVERLAY
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_frame = MenuFrame.new()
	add_child(_frame)
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 10)
	_frame.content.add_child(block)
	_message = MenuStyle.label("", MenuStyle.ITEM_SIZE)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	block.add_child(_message)
	_warning = MenuStyle.label(tr("menu_cannot_undo"), MenuStyle.SMALL_SIZE, MenuStyle.ACCENT_TEXT)
	block.add_child(_warning)
	_list = MenuList.new()
	block.add_child(_list)
	_cancel = _list.add_item(tr("menu_cancel"), _on_cancel)
	_accept = _list.add_item("", _on_accept, true)
	_list.back_requested.connect(_on_cancel)
	_frame.layout_changed.connect(_layout.bind(block))


## Muestra la pregunta. «accept_text»: texto de la opción peligrosa (ya traducido).
func ask(message: String, accept_text: String, irreversible: bool) -> void:
	_message.text = message
	_accept.text = accept_text.to_upper()
	_warning.visible = irreversible
	visible = true
	_frame.refresh()
	_list.focus_quietly(_cancel)


func _layout(block: VBoxContainer) -> void:
	var area := _frame.content.size
	var margin := _frame.size.x * MenuStyle.SIDE_MARGIN
	var width := minf(area.x - margin * 2.0, 520.0)
	block.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	block.grow_vertical = Control.GROW_DIRECTION_BOTH
	block.custom_minimum_size = Vector2(width, 0.0)
	block.offset_left = margin
	block.offset_right = margin + width
	block.offset_top = 0.0
	block.offset_bottom = 0.0


func _on_cancel() -> void:
	if not visible:
		return
	visible = false
	cancelled.emit()


func _on_accept() -> void:
	if not visible:
		return
	visible = false
	confirmed.emit()
