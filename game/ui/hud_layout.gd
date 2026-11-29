class_name HudLayout
extends RefCounted
## Dónde va cada parte del HUD. Con ratón, en su sitio de siempre. Con controles táctiles, nada
## encima de los botones ni de los indicadores: salud y chaleco arriba a la izquierda, objetivo
## arriba al centro, ruido abajo a la izquierda sobre los indicadores del arma y del lanzable
## (que dibujan los controles táctiles), lo recogido a la derecha bajo los botones y los textos
## centrales dentro de la columna libre del centro.

var _hud: Control = null
var _status: VBoxContainer = null
## Nombre -> control movible.
var _parts: Dictionary = {}
## Control -> [anclas, rectángulo] de PC (para volver al dejar el táctil).
var _pc_places: Dictionary = {}
var _touch: bool = false


func _init(hud: Control, status: VBoxContainer, parts: Dictionary) -> void:
	_hud = hud
	_status = status
	_parts = parts
	for name: String in parts:
		var control: Control = parts[name]
		_pc_places[control] = [
			control.anchor_left,
			control.anchor_top,
			control.anchor_right,
			control.anchor_bottom,
			Rect2(
				control.offset_left,
				control.offset_top,
				control.offset_right - control.offset_left,
				control.offset_bottom - control.offset_top
			),
		]


## Coloca para táctil o, si se deja el táctil, vuelve a los sitios de PC.
func apply(touch: bool) -> void:
	if touch:
		_place_touch(TouchMetrics.layout_for(_hud))
	elif _touch:
		_place_pc()
	_touch = touch


func _part(name: String) -> Control:
	var control: Control = _parts[name]
	return control


func _place_pc() -> void:
	var objective := _part("objective") as Label
	if objective.get_parent() != _status:
		objective.reparent(_status, false)
		_status.move_child(objective, _status.get_child_count() - 1)
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	objective.custom_minimum_size = Vector2(560.0, 0.0)
	for control: Control in _pc_places:
		if control == objective:
			continue
		var spec: Array = _pc_places[control]
		control.anchor_left = spec[0]
		control.anchor_top = spec[1]
		control.anchor_right = spec[2]
		control.anchor_bottom = spec[3]
		var rect: Rect2 = spec[4]
		control.offset_left = rect.position.x
		control.offset_top = rect.position.y
		control.offset_right = rect.end.x
		control.offset_bottom = rect.end.y
	_part("weapon").visible = true
	_part("quick_throw").visible = true


func _place_touch(touch: TouchLayout) -> void:
	var short := touch.short_side
	var gap := touch.gap
	var free := touch.center_free_rect()
	var column := Rect2(free.position.x + gap, 0.0, free.size.x - gap * 2.0, 0.0)
	var top := touch.safe.position.y
	var objective := _part("objective") as Label
	if objective.get_parent() != _hud:
		objective.reparent(_hud, false)
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective.custom_minimum_size = Vector2(column.size.x, 0.0)
	_place(objective, Rect2(column.position.x, top, column.size.x, short * 0.04))
	var boss_width := minf(440.0, column.size.x)
	var boss_x := free.get_center().x - boss_width * 0.5
	_place(_part("boss"), Rect2(boss_x, top + short * 0.08, boss_width, 70.0))
	_place(_part("message"), Rect2(column.position.x, top + short * 0.2, column.size.x, 70.0))
	_place(_part("subtitles"), Rect2(column.position.x, top + short * 0.31, column.size.x, 0.0))
	var middle := touch.screen.size.y * 0.5
	_place(_part("prompt"), Rect2(column.position.x, middle + 50.0, column.size.x, 40.0))
	_place(_part("throw_hint"), Rect2(column.position.x, middle + 90.0, column.size.x, 34.0))
	var tips_top := touch.screen.size.y - short * 0.28
	_place(_part("tips"), Rect2(column.position.x, tips_top, column.size.x, 70.0))
	_place(_part("noise"), touch.noise_rect)
	var left_width := minf(330.0, free.position.x - touch.safe.position.x - gap)
	var healing_top := touch.noise_rect.position.y - gap - 70.0
	_place(_part("healing"), Rect2(touch.safe.position.x, healing_top, left_width, 0.0))
	var row_bottom := 0.0
	for id: String in TouchLayout.SECOND_ROW:
		var center: Vector2 = touch.centers[id]
		var radius: float = touch.radii[id]
		row_bottom = maxf(row_bottom, center.y + radius)
	# Debajo del nombre que lleva USAR (texto bajo el botón).
	var caption := TouchMetrics.text_size_for(_hud, 16) * 1.4 + 2.0
	var right_width := minf(400.0, touch.safe.end.x - free.end.x - gap)
	var feed_top := row_bottom + caption + gap
	_place(_part("feed"), Rect2(touch.safe.end.x - right_width, feed_top, right_width, 150.0))
	_part("weapon").visible = false
	_part("quick_throw").visible = false


## Coloca un control con un rectángulo en coordenadas de pantalla (el HUD empieza en el área
## segura).
func _place(control: Control, rect: Rect2) -> void:
	var origin := Vector2(_hud.offset_left, _hud.offset_top)
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.offset_left = rect.position.x - origin.x
	control.offset_top = rect.position.y - origin.y
	control.offset_right = rect.end.x - origin.x
	control.offset_bottom = rect.end.y - origin.y
