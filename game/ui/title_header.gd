class_name TitleHeader
extends Control
## Nombre del juego en la pantalla de inicio: la parte principal grande, condensada y en
## mayúsculas, con la última palabra («3D») más pequeña y en rojo, y una raya roja fina debajo
## como único acento. El nombre sale de Meta.GAME_NAME.

## Grosor y largo (fracción del ancho del nombre) de la raya roja.
const RULE_HEIGHT: float = 3.0
const RULE_LENGTH: float = 0.35
## Separación entre el nombre y «3D».
const TAG_GAP: float = 8.0
## Tamaño mínimo de las letras del nombre.
const MIN_FONT_SIZE: int = 24

var _main: Label = null
var _tag: Label = null
var _rule: ColorRect = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parts := split_name(Meta.GAME_NAME)
	_main = MenuStyle.label(parts[0], MenuStyle.TITLE_SIZE)
	_main.add_theme_font_override("font", MenuStyle.title_font())
	_main.add_theme_constant_override("line_spacing", -8)
	add_child(_main)
	_tag = MenuStyle.label(parts[1], MenuStyle.HEADING_SIZE, MenuStyle.ACCENT_TEXT)
	_tag.add_theme_font_override("font", MenuStyle.title_font())
	add_child(_tag)
	_rule = ColorRect.new()
	_rule.color = MenuStyle.ACCENT
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rule)


## Nombre en mayúsculas separado en la parte principal y la última palabra («DEAD SHIFT»,
## «3D»). Sin espacios, todo va a la parte principal.
static func split_name(game_name: String) -> PackedStringArray:
	var upper := game_name.to_upper()
	var cut := upper.rfind(" ")
	if cut < 0:
		return PackedStringArray([upper, ""])
	return PackedStringArray([upper.substr(0, cut), upper.substr(cut + 1)])


## Ajusta el tamaño de las letras al ancho y alto de la pantalla y, si se da «max_height», a ese
## alto como mucho. Devuelve falso si ni con las letras más pequeñas cabe en «max_height».
func fit(width: float, height: float, max_height: float = INF) -> bool:
	var font_size := MenuStyle.title_size_for(width, height)
	for _attempt: int in 4:
		_fit_size(width, font_size)
		if size.y <= max_height or font_size <= MIN_FONT_SIZE:
			break
		font_size = maxi(int(font_size * max_height / size.y), MIN_FONT_SIZE)
	return size.y <= max_height


## Coloca las piezas con «font_size» (o menos, si no cabe a lo ancho junto con «3D»).
func _fit_size(width: float, start_size: int) -> void:
	var font := MenuStyle.title_font()
	var condense := MenuStyle.TITLE_CONDENSE
	var font_size := start_size
	var main_width := _width_of(_main.text, font_size) * condense
	var tag_size := _tag_size(font_size)
	var tag_width := _width_of(_tag.text, tag_size)
	# Si no cabe junto con «3D», se encoge un poco más.
	if main_width + tag_width + TAG_GAP > width and main_width > 0.0:
		font_size = maxi(int(font_size * width / (main_width + tag_width + TAG_GAP)), MIN_FONT_SIZE)
		main_width = _width_of(_main.text, font_size) * condense
		tag_size = _tag_size(font_size)
		tag_width = _width_of(_tag.text, tag_size)
	_main.add_theme_font_size_override("font_size", font_size)
	_tag.add_theme_font_size_override("font_size", tag_size)
	_main.position = Vector2.ZERO
	_main.size = _main.get_combined_minimum_size()
	_main.scale = Vector2(condense, 1.0)
	_tag.size = _tag.get_combined_minimum_size()
	# «3D» alineado con la parte de arriba de las mayúsculas, pegado a la derecha del nombre.
	var cap_top := font.get_ascent(font_size) - font.get_ascent(tag_size)
	_tag.position = Vector2(main_width + TAG_GAP, cap_top * 0.35)
	var line_y := _main.size.y - font_size * 0.08
	_rule.position = Vector2(2.0, line_y)
	_rule.size = Vector2(maxf(main_width * RULE_LENGTH, 40.0), RULE_HEIGHT)
	size = Vector2(main_width + tag_width + TAG_GAP, line_y + RULE_HEIGHT)


func _width_of(text_value: String, font_size: int) -> float:
	var font := MenuStyle.title_font()
	return font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func _tag_size(font_size: int) -> int:
	return maxi(int(font_size * 0.36), MenuStyle.SMALL_SIZE + 4)
