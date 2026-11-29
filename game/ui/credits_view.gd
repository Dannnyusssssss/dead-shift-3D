class_name CreditsView
extends Control
## Créditos: quién hizo el juego y el inventario de recursos de terceros con su licencia (los
## mismos de docs/LICENSES.md), más el aviso de licencia del motor Godot. Se muestran en la misma
## página de texto que Privacidad y Términos.

signal closed

## Recursos de terceros: clave de texto y licencia (orden de docs/LICENSES.md).
const THIRD_PARTY: Array[Array] = [
	["credits_ambientcg", "CC0 1.0"],
	["credits_quaternius", "CC0 1.0"],
	["credits_kenney", "CC0 1.0"],
]

var _page: TextPageView = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_page = TextPageView.new()
	add_child(_page)
	_page.closed.connect(_on_page_closed)


## Abre los créditos.
func open_credits() -> void:
	visible = true
	_page.open_text(tr("credits_title"), credits_text())


func close() -> void:
	_page.close()


func _on_page_closed() -> void:
	visible = false
	closed.emit()


## Texto completo de los créditos (sin formato, para que se lea con cualquier tamaño de letra).
static func credits_text() -> String:
	var lines: Array[String] = [TranslationServer.translate("credits_made_by"), ""]
	lines.append(TranslationServer.translate("credits_third_party"))
	for entry: Array in THIRD_PARTY:
		var key: String = entry[0]
		lines.append("· %s — %s" % [TranslationServer.translate(key), entry[1]])
	lines.append("")
	lines.append(TranslationServer.translate("credits_engine"))
	lines.append(Engine.get_license_text())
	return "\n".join(lines)
