class_name MenuFrame
extends Control
## Marco de un menú a pantalla completa. Cubre la pantalla y, si es pequeña (celular, ventana
## chica), se agranda entero para que el texto más pequeño mida al menos MenuStyle.MIN_TEXT_PX
## píxeles CSS; así todo lo de dentro se compone en unidades que siempre se leen. «content» es
## la zona libre de muescas (zona segura de la página) donde se colocan los elementos.

## Avisa después de recalcular el tamaño (al girar el celular o cambiar la ventana).
signal layout_changed

## Zona segura dentro del marco: aquí van los elementos del menú.
var content: Control = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)


func _ready() -> void:
	get_viewport().size_changed.connect(refresh)
	refresh()


## Escala que se aplica ahora al marco (1 = sin agrandar).
func layout_factor() -> float:
	return scale.y


## Recalcula escala, tamaño y zona segura.
func refresh() -> void:
	if not is_inside_tree():
		return
	var screen := get_viewport().get_visible_rect().size
	var factor := MenuStyle.layout_scale(_css_per_unit())
	scale = Vector2(factor, factor)
	position = Vector2.ZERO
	size = screen / factor
	var safe := Config.safe_rect(size)
	content.position = safe.position
	content.size = safe.size
	propagate_call("_apply_minimum")
	layout_changed.emit()


## Píxeles CSS que mide una unidad de la interfaz fuera del marco.
func _css_per_unit() -> float:
	var physical := get_viewport().get_final_transform().get_scale().y
	return physical / maxf(DisplayServer.screen_get_scale(), 1.0)
