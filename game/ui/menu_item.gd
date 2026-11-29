class_name MenuItem
extends TapButton
## Ítem de texto de un menú: sin caja, alineado a la izquierda y con fila tocable de al menos
## MenuStyle.MIN_ROW_PX píxeles CSS. Pasar el ratón por encima le da el foco (el foco lo marca la
## barra de la lista). Los peligrosos (borrar datos) van en rojo. Un texto que no cabe a lo ancho
## pasa a la línea siguiente por palabras (nunca ensancha la lista más que la pantalla).


## Prepara el ítem con su texto (ya traducido) en mayúsculas. (Sin fábrica estática que nombre
## a su propia clase: esa referencia a sí mismo impedía liberar los scripts al cerrar el juego.)
func setup(text_value: String, danger: bool = false) -> void:
	text = text_value.to_upper()
	var color := MenuStyle.ACCENT_TEXT if danger else MenuStyle.TEXT
	MenuStyle.style_flat_button(self, MenuStyle.ITEM_SIZE, color)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _ready() -> void:
	super._ready()
	mouse_entered.connect(_on_mouse_entered)


func min_target_px() -> float:
	return MenuStyle.MIN_ROW_PX


func _on_mouse_entered() -> void:
	if is_visible_in_tree() and not disabled and focus_mode != Control.FOCUS_NONE:
		grab_focus()
