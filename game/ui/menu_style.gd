class_name MenuStyle
extends RefCounted
## Estilo de los menús a pantalla completa (inicio, opciones, créditos, páginas legales y
## diálogos): texto pequeño sobre la escena, sin cajas ni bordes, con el rojo solo para el foco,
## el acento del título y las acciones peligrosas. Las letras salen de la fuente que trae el
## motor: la de los títulos se estrecha y se engruesa aquí mismo (no se añade ningún archivo de
## fuente). Los tamaños están en unidades de la interfaz con 720 de alto de referencia; el marco
## de los menús (MenuFrame) los agranda cuando la pantalla es pequeña.

## Paleta. ACCENT es el rojo de las barras y adornos; ACCENT_TEXT, el rojo para letras (el de
## las barras no llega al contraste AA como texto sobre el fondo oscuro; lo comprueba un test).
const BG: Color = Color8(0x0A, 0x0A, 0x0C)
const TEXT: Color = Color8(0xE8, 0xE4, 0xDC)
const TEXT_DIM: Color = Color8(0x8A, 0x86, 0x80)
const ACCENT: Color = Color8(0xB3, 0x12, 0x1B)
const ACCENT_TEXT: Color = Color8(0xE5, 0x48, 0x4D)
const FOCUS_BAR: Color = Color(0.702, 0.071, 0.106, 0.35)
const OVERLAY: Color = Color(0.0, 0.0, 0.0, 0.6)
## Fondo de las páginas con mucho texto (opciones, créditos, legales): el mismo negro, más
## tapado que en los diálogos para leer listas largas sobre la escena.
const PAGE_SHADE: Color = Color(0.0, 0.0, 0.0, 0.78)
## Sombra de las letras: se leen sobre cualquier zona de la escena.
const SHADOW: Color = Color(0.0, 0.0, 0.0, 0.85)

## Tamaños (unidades con 720 de alto): título del juego, título de pantalla, ítems y secundario.
const TITLE_SIZE: int = 80
const HEADING_SIZE: int = 27
const ITEM_SIZE: int = 14
const SMALL_SIZE: int = 10
## Ancho del nombre del juego respecto a la fuente original (TitleHeader lo estrecha).
const TITLE_CONDENSE: float = 0.74
## Espaciado entre letras de los ítems (≈ 0,12 em de ITEM_SIZE).
const ITEM_SPACING: int = 2
## Margen interior a los lados del texto de cada fila (la barra de foco sobresale del texto).
const ROW_PADDING: float = 10.0
## Margen lateral de las listas: fracción del ancho.
const SIDE_MARGIN: float = 0.06
## Tamaño mínimo real (píxeles CSS) del texto más pequeño y del alto de cada fila tocable.
const MIN_TEXT_PX: float = 14.0
const MIN_ROW_PX: float = 48.0

## Movimiento: deslizamiento de la barra, fundidos y separación de la entrada en cascada.
const BAR_SLIDE: float = 0.12
const FADE: float = 0.4
const CASCADE_STEP: float = 0.05
## Parpadeo de la barra al llegar: cuánto baja y cuánto dura. Como mucho uno cada
## FLICKER_MIN_GAP segundos (muy por debajo de 3 destellos por segundo aunque se mantenga una
## flecha pulsada).
const FLICKER_ALPHA: float = 0.45
const FLICKER_TIME: float = 0.09
const FLICKER_MIN_GAP: float = 0.4

## Sonidos de interfaz (canal de efectos): mover el foco, confirmar y volver.
const SOUND_MOVE: String = "ui_select"
const SOUND_CONFIRM: String = "ui_confirm"
const SOUND_BACK: String = "ui_back"

static var _title_font: FontVariation = null
static var _item_font: FontVariation = null


## Fuente de los títulos: la del motor en negrita.
static func title_font() -> Font:
	if _title_font == null:
		_title_font = FontVariation.new()
		_title_font.base_font = ThemeDB.fallback_font
		_title_font.variation_embolden = 0.9
	return _title_font


## Fuente de los ítems: la del motor con algo de espacio entre letras.
static func item_font() -> Font:
	if _item_font == null:
		_item_font = FontVariation.new()
		_item_font.base_font = ThemeDB.fallback_font
		_item_font.spacing_glyph = ITEM_SPACING
	return _item_font


## Etiqueta con el estilo de los menús.
static func label(text: String, font_size: int, color: Color = TEXT) -> Label:
	var made := Label.new()
	made.text = text
	style_label(made, font_size, color)
	return made


static func style_label(target: Label, font_size: int, color: Color = TEXT) -> void:
	target.add_theme_font_size_override("font_size", font_size)
	target.add_theme_color_override("font_color", color)
	target.add_theme_color_override("font_shadow_color", SHADOW)
	target.add_theme_constant_override("shadow_offset_x", 1)
	target.add_theme_constant_override("shadow_offset_y", 1)
	target.add_theme_constant_override("outline_size", 0)


## Botón de texto sin caja: mismo color en todos los estados (el foco lo marca la barra).
static func style_flat_button(button: Button, font_size: int, color: Color = TEXT) -> void:
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = ROW_PADDING
	empty.content_margin_right = ROW_PADDING
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state, empty)
	for key: String in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_hover_pressed_color"
	]:
		button.add_theme_color_override(key, color)
	button.add_theme_color_override("font_disabled_color", TEXT_DIM)
	button.add_theme_color_override("font_outline_color", SHADOW)
	button.add_theme_constant_override("outline_size", 2)
	button.add_theme_font_override("font", item_font())
	button.add_theme_font_size_override("font_size", font_size)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT


## Escala del marco de los menús para que el texto más pequeño mida al menos MIN_TEXT_PX
## píxeles CSS. «css_per_unit»: píxeles CSS que ocupa una unidad de la interfaz sin el marco.
static func layout_scale(css_per_unit: float) -> float:
	if css_per_unit <= 0.0:
		return 1.0
	return maxf(1.0, MIN_TEXT_PX / (SMALL_SIZE * css_per_unit))


## Tamaño del título del juego que cabe en «width» unidades y no pasa de una fracción del alto.
static func title_size_for(width: float, height: float) -> int:
	var by_width := width * 0.17
	var by_height := height * 0.16
	return clampi(floori(minf(by_width, by_height)), 28, TITLE_SIZE)


## Ajusta un título de pantalla a «width»: si no cabe en una línea, pasa a la siguiente por
## palabras (en un celular en vertical, «POLÍTICA DE PRIVACIDAD» no cabe entero).
static func fit_heading(heading: Label, width: float) -> void:
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.custom_minimum_size = Vector2(width, 0.0)
	# Primero el ancho: el alto de un texto que pasa de línea se mide con el ancho actual.
	heading.size = Vector2(width, 0.0)
	heading.size = Vector2(width, heading.get_combined_minimum_size().y)


## Verdadero si el marco es más alto que ancho (celular en vertical): los bloques se apilan.
static func is_portrait(frame_size: Vector2) -> bool:
	return frame_size.y > frame_size.x
