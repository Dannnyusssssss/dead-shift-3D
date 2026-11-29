class_name ContentNotice
extends Control
## Aviso de edad orientativa y contenido antes del menú, en una pantalla aparte y una sola vez
## por sesión. Sigue con cualquier tecla, clic, botón del mando o toque (ese gesto también deja
## al navegador arrancar el audio) y funde a negro.

signal finished

## Segundos antes de aceptar la tecla (que un toque al cargar no lo salte sin leerlo).
const ARM_DELAY: float = 0.6

## Verdadero cuando ya se mostró en esta sesión (no se repite al volver al menú).
static var shown: bool = false

var _block: VBoxContainer = null
var _armed: bool = false
var _leaving: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = MenuStyle.BG
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	var frame := MenuFrame.new()
	add_child(frame)
	_block = VBoxContainer.new()
	_block.add_theme_constant_override("separation", 18)
	frame.content.add_child(_block)
	var notice := MenuStyle.label(tr("start_content_notice"), MenuStyle.ITEM_SIZE)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_block.add_child(notice)
	var key := "notice_continue_touch" if Config.is_touch else "notice_continue"
	_block.add_child(MenuStyle.label(tr(key), MenuStyle.SMALL_SIZE, MenuStyle.TEXT_DIM))
	frame.layout_changed.connect(_layout.bind(frame))
	_layout(frame)
	_block.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_block, "modulate:a", 1.0, MenuStyle.FADE)
	get_tree().create_timer(ARM_DELAY).timeout.connect(func() -> void: _armed = true)


## Bloque centrado en vertical y pegado al margen izquierdo (crece por igual arriba y abajo).
func _layout(frame: MenuFrame) -> void:
	var area := frame.content.size
	var margin := frame.size.x * MenuStyle.SIDE_MARGIN
	var width := minf(area.x - margin * 2.0, 620.0)
	_block.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_block.grow_vertical = Control.GROW_DIRECTION_BOTH
	_block.custom_minimum_size = Vector2(width, 0.0)
	_block.offset_left = margin
	_block.offset_right = margin + width
	_block.offset_top = 0.0
	_block.offset_bottom = 0.0


## Verdadero si el evento cuenta como «pulsar para seguir».
static func is_continue_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.is_pressed() and not event.is_echo()
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		return event.is_pressed()
	if event is InputEventJoypadButton:
		return event.is_pressed()
	return false


func _input(event: InputEvent) -> void:
	if not is_continue_event(event):
		return
	get_viewport().set_input_as_handled()
	if _armed:
		dismiss()


## Funde a negro y avisa de que terminó.
func dismiss() -> void:
	if _leaving:
		return
	_leaving = true
	shown = true
	AudioDirector.play(MenuStyle.SOUND_CONFIRM)
	var tween := create_tween()
	tween.tween_property(_block, "modulate:a", 0.0, MenuStyle.FADE)
	await tween.finished
	finished.emit()
