class_name TextPageView
extends Control
## Página de texto a pantalla completa con el estilo de los menús (Privacidad, Términos y, por
## herencia, Créditos): título arriba a la izquierda, el texto debajo (se desplaza con rueda,
## teclado o arrastrando) y ATRÁS abajo a la izquierda. Esc o el botón de cancelar del mando
## también cierran. El texto sale de las claves de texto, sin formato, para que se lea con
## cualquier tamaño de letra.

signal closed

## Párrafos de cada página (claves de texto, en orden).
const PRIVACY_KEYS: Array[String] = [
	"privacy_1",
	"privacy_2",
	"privacy_3",
	"privacy_4",
	"privacy_5",
	"privacy_6",
	"privacy_7",
	"privacy_8",
]
const TERMS_KEYS: Array[String] = ["terms_1", "terms_2", "terms_3", "terms_4", "terms_5", "terms_6"]
## Ancho máximo del texto (unidades): líneas cómodas de leer.
const TEXT_WIDTH: float = 720.0

var _frame: MenuFrame = null
var _title: Label = null
var _text: RichTextLabel = null
var _list: MenuList = null
var _back: MenuItem = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(MenuStyle.BG, 0.94)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_frame = MenuFrame.new()
	add_child(_frame)
	_title = MenuStyle.label("", MenuStyle.HEADING_SIZE)
	_title.add_theme_font_override("font", MenuStyle.title_font())
	_frame.content.add_child(_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = false
	_text.scroll_active = true
	_text.focus_mode = Control.FOCUS_ALL
	_text.add_theme_font_size_override("normal_font_size", MenuStyle.ITEM_SIZE)
	_text.add_theme_color_override("default_color", MenuStyle.TEXT)
	_text.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_frame.content.add_child(_text)
	_list = MenuList.new()
	_frame.content.add_child(_list)
	_back = _list.add_item(tr("menu_back"), close)
	_list.back_requested.connect(close)
	_frame.layout_changed.connect(_layout)


## Abre la página con un título y sus párrafos (claves de texto).
func open(title_key: String, keys: Array[String]) -> void:
	open_text(tr(title_key), page_text(keys))


## Abre la página con un título y un texto ya preparados.
func open_text(title_text: String, body: String) -> void:
	_title.text = title_text.to_upper()
	_text.text = body
	visible = true
	_frame.refresh()
	_text.scroll_to_line(0)
	_list.focus_quietly(_back)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


## Esc con el foco en el texto (la lista ya atiende el suyo).
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioDirector.play(MenuStyle.SOUND_BACK)
		close()


func _layout() -> void:
	var area := _frame.content.size
	var margin := maxf(_frame.size.x * MenuStyle.SIDE_MARGIN, 16.0)
	var top := maxf(area.y * 0.06, 12.0)
	_title.position = Vector2(margin, top)
	_title.size = _title.get_combined_minimum_size()
	_list.custom_minimum_size = Vector2(200.0, 0.0)
	var list_size := _list.get_combined_minimum_size()
	_list.size = list_size
	_list.position = Vector2(margin - MenuStyle.ROW_PADDING, area.y - top * 0.6 - list_size.y)
	var text_top := top + _title.size.y + 12.0
	_text.position = Vector2(margin, text_top)
	_text.size = Vector2(
		minf(area.x - margin * 2.0, TEXT_WIDTH), maxf(_list.position.y - text_top - 8.0, 40.0)
	)


## Texto de una página: sus párrafos separados por una línea en blanco y la fecha al final.
static func page_text(keys: Array[String]) -> String:
	var paragraphs: Array[String] = []
	for key: String in keys:
		paragraphs.append(TranslationServer.translate(key))
	paragraphs.append(TranslationServer.translate("legal_updated"))
	return "\n\n".join(paragraphs)
