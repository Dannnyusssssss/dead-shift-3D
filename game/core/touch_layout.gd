class_name TouchLayout
extends RefCounted
## Distribución de los controles táctiles (lógica pura, sin nodos). Todo se mide en fracciones
## del lado corto de la pantalla: ATACAR (primario, 18 %) abajo a la derecha con un arco de
## secundarios (13 %) alrededor; arriba a la derecha los pequeños (10 % visibles, zona táctil del
## 12 %) y una fila de secundarios debajo; abajo a la izquierda los indicadores del arma y del
## lanzable. El 40 % central del ancho y la franja central del alto quedan libres. Ninguna zona
## táctil baja del mínimo (48 px CSS) y entre zonas queda al menos el 2 % del lado corto.
## Si el grupo no cabe en su esquina sin invadir el centro, se encoge (sin bajar del mínimo).

const PRIMARY: int = 0
const SECONDARY: int = 1
const SMALL: int = 2
## Diámetro visible y de la zona táctil de cada tipo, como fracción del lado corto.
const VISIBLE_FRACTION: Array[float] = [0.18, 0.13, 0.10]
const TOUCH_FRACTION: Array[float] = [0.18, 0.13, 0.12]
## Separación mínima entre zonas táctiles (fracción del lado corto).
const GAP_FRACTION: float = 0.02
## Zona táctil mínima en píxeles CSS (guías de Apple y Google: 44–48 pt).
const MIN_TARGET_CSS: float = 48.0
## Parte central del ancho libre de botones.
const CENTER_FREE_WIDTH: float = 0.4
## Franja central del alto libre de botones (desde y hasta, como fracción del alto).
const BAND_TOP: float = 0.4
const BAND_BOTTOM: float = 0.6
## Margen del área segura (fracción del ancho y del alto).
const SAFE_MARGIN: float = 0.02
## Radio de la palanca y tamaño del pomo (fracción del lado corto).
const STICK_RADIUS: float = 0.11
const KNOB_FRACTION: float = 0.09
## Indicadores del arma y del lanzable: ancho y alto (fracción del lado corto).
const WEAPON_WIDTH: float = 0.44
const THROWABLE_WIDTH: float = 0.3
const INDICATOR_HEIGHT: float = 0.11
## Alto de la línea del ruido (fracción del lado corto).
const NOISE_HEIGHT: float = 0.05
## Paso con el que se encoge el grupo si no cabe, y el mínimo al que llega.
const FIT_STEP: float = 0.05
const FIT_MIN: float = 0.5

## Botones: identificador -> tipo. El orden es el de dibujo y el de búsqueda de toques.
const KINDS: Dictionary = {
	"attack": PRIMARY,
	"reload": SECONDARY,
	"aim": SECONDARY,
	"crouch": SECONDARY,
	"throw": SECONDARY,
	"interact": SECONDARY,
	"heal": SECONDARY,
	"flashlight": SECONDARY,
	"inventory": SMALL,
	"map": SMALL,
	"pause": SMALL,
}
## Arco alrededor de ATACAR: identificador -> [anillo, ángulo en grados (90 = arriba, 180 =
## izquierda)].
const ARC: Dictionary = {
	"reload": [1, 90.0],
	"aim": [1, 180.0],
	"crouch": [2, 145.0],
	"throw": [2, 180.0],
}
## Filas de arriba a la derecha, de derecha a izquierda.
const TOP_ROW: Array[String] = ["pause", "map", "inventory"]
const SECOND_ROW: Array[String] = ["interact", "heal", "flashlight"]

## Lado corto y separación en unidades de la interfaz.
var short_side: float = 0.0
var gap: float = 0.0
## Zona táctil mínima en unidades de la interfaz.
var min_target: float = 0.0
## Área segura usada (sin muescas y con margen).
var safe: Rect2 = Rect2()
## Pantalla completa.
var screen: Rect2 = Rect2()
## Botón -> centro, radio de la zona táctil y radio visible.
var centers: Dictionary = {}
var radii: Dictionary = {}
var visible_radii: Dictionary = {}
## Objetivo «Cancelar» del lanzamiento (solo se ve mientras se mantiene LANZAR).
var cancel_center: Vector2 = Vector2.ZERO
var cancel_radius: float = 0.0
## Indicadores (toque) y la línea del ruido, abajo a la izquierda.
var weapon_rect: Rect2 = Rect2()
var throwable_rect: Rect2 = Rect2()
var noise_rect: Rect2 = Rect2()
var stick_radius: float = 0.0
var knob_size: float = 0.0
## Escala aplicada al grupo para que quepa (1 = sin encoger).
var fit: float = 1.0


## Calcula la distribución para una pantalla «screen_size» (unidades de la interfaz) con su área
## segura «safe_area», «css_per_unit» píxeles CSS por unidad, la escala del jugador y las
## posiciones propias (botón -> Vector2 de 0 a 1 dentro del área segura) ya validadas.
static func build(
	screen_size: Vector2,
	safe_area: Rect2,
	css_per_unit: float,
	player_scale: float,
	custom: Dictionary = {}
) -> TouchLayout:
	var layout := TouchLayout.new()
	layout._compute(screen_size, safe_area, css_per_unit, player_scale, custom)
	return layout


## Área segura con margen dentro de una pantalla y sus márgenes por muescas (izquierda, arriba,
## derecha, abajo, como fracción).
static func safe_area_for(screen_size: Vector2, insets: PackedFloat32Array) -> Rect2:
	var full := Rect2(Vector2.ZERO, screen_size)
	if insets.size() == 4:
		full = Rect2(
			screen_size.x * insets[0],
			screen_size.y * insets[1],
			screen_size.x * (1.0 - insets[0] - insets[2]),
			screen_size.y * (1.0 - insets[1] - insets[3])
		)
	var margin := screen_size * SAFE_MARGIN
	return full.grow_individual(-margin.x, -margin.y, -margin.x, -margin.y)


## Botón cuya zona táctil contiene «at» entre los que se pueden tocar, o "".
func button_at(at: Vector2, active: Array[String]) -> String:
	for id: String in active:
		if not centers.has(id):
			continue
		var center: Vector2 = centers[id]
		var radius: float = radii[id]
		if at.distance_to(center) <= radius:
			return id
	return ""


## Rectángulo de la zona táctil de un botón.
func touch_rect(id: String) -> Rect2:
	var radius: float = radii.get(id, 0.0)
	var center: Vector2 = centers.get(id, Vector2.ZERO)
	return Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)


## Problemas de la distribución (vacío si todo cumple): fuera del área segura, en el centro
## libre o en la franja central, más pequeño que el mínimo, o sin la separación con otro.
func problems() -> Array[String]:
	var found: Array[String] = []
	var zones := _zones()
	var free := center_free_rect()
	var band := band_rect()
	for name: String in zones:
		var rect: Rect2 = zones[name]
		if not safe.grow(0.5).encloses(rect):
			found.append("%s fuera del área segura %s" % [name, rect])
		if rect.intersects(free):
			found.append("%s en el centro libre %s" % [name, rect])
		if rect.intersects(band) and name != "cancel" and name != "noise":
			found.append("%s en la franja central %s" % [name, rect])
		if minf(rect.size.x, rect.size.y) < min_target - 0.01 and name != "noise":
			found.append(
				"%s más pequeño que el mínimo (%.1f < %.1f)" % [name, rect.size.y, min_target]
			)
	var names: Array = zones.keys()
	for i: int in names.size():
		for j: int in range(i + 1, names.size()):
			var a: String = names[i]
			var b: String = names[j]
			if _too_close(a, b, zones):
				found.append("%s y %s sin separación" % [a, b])
	return found


## Verdadero si el botón «id» puede ir con su centro en «center» (editor de distribución): dentro
## del área segura, fuera del centro libre y de la franja central y separado de los demás.
func allows(id: String, center: Vector2) -> bool:
	if not centers.has(id):
		return false
	var radius: float = radii[id]
	var rect := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	if not safe.grow(0.5).encloses(rect):
		return false
	if rect.intersects(center_free_rect()) or rect.intersects(band_rect()):
		return false
	for other: String in centers:
		if other == id:
			continue
		var other_radius: float = radii[other]
		var other_center: Vector2 = centers[other]
		if center.distance_to(other_center) < radius + other_radius + gap - 0.01:
			return false
	for rect_zone: Rect2 in [weapon_rect, throwable_rect, noise_rect]:
		if rect.grow(gap * 0.5).intersects(rect_zone.grow(gap * 0.5)):
			return false
	return true


## Posición propia (0 a 1 dentro del área segura) que corresponde a un centro en pantalla.
func fraction_of(center: Vector2) -> Vector2:
	var size := Vector2(maxf(safe.size.x, 1.0), maxf(safe.size.y, 1.0))
	var fraction := (center - safe.position) / size
	return Vector2(clampf(fraction.x, 0.0, 1.0), clampf(fraction.y, 0.0, 1.0))


## El 40 % central del ancho (toda la altura).
func center_free_rect() -> Rect2:
	var width := screen.size.x * CENTER_FREE_WIDTH
	return Rect2(
		screen.position.x + (screen.size.x - width) * 0.5, screen.position.y, width, screen.size.y
	)


## La franja central del alto (todo el ancho).
func band_rect() -> Rect2:
	var top := screen.position.y + screen.size.y * BAND_TOP
	return Rect2(screen.position.x, top, screen.size.x, screen.size.y * (BAND_BOTTOM - BAND_TOP))


func _compute(
	screen_size: Vector2,
	safe_area: Rect2,
	css_per_unit: float,
	player_scale: float,
	custom: Dictionary
) -> void:
	screen = Rect2(Vector2.ZERO, screen_size)
	safe = safe_area
	short_side = minf(screen_size.x, screen_size.y)
	gap = short_side * GAP_FRACTION
	min_target = MIN_TARGET_CSS / maxf(css_per_unit, 0.01)
	stick_radius = maxf(short_side * STICK_RADIUS, min_target)
	knob_size = maxf(short_side * KNOB_FRACTION, min_target * 0.8)
	fit = 1.0
	while true:
		_place(player_scale * fit)
		if _corners_fit() or fit <= FIT_MIN + 0.001:
			break
		fit -= FIT_STEP
	_place_indicators()
	for id: String in custom:
		if centers.has(id):
			var fraction: Vector2 = custom[id]
			var radius: float = radii[id]
			var center := safe.position + safe.size * fraction
			var low := safe.position + Vector2.ONE * radius
			var high := safe.end - Vector2.ONE * radius
			centers[id] = Vector2(
				clampf(center.x, low.x, maxf(low.x, high.x)),
				clampf(center.y, low.y, maxf(low.y, high.y))
			)


## Coloca los botones con los tamaños de la escala «size_scale».
func _place(size_scale: float) -> void:
	for id: String in KINDS:
		var kind: int = KINDS[id]
		var touch := maxf(TOUCH_FRACTION[kind] * short_side * size_scale, min_target)
		radii[id] = touch * 0.5
		visible_radii[id] = touch * 0.5 * VISIBLE_FRACTION[kind] / TOUCH_FRACTION[kind]
	var primary: float = radii["attack"]
	var secondary: float = radii["reload"]
	var attack := safe.end - Vector2(primary, primary)
	centers["attack"] = attack
	# Anillo 1: dos botones (arriba e izquierda) sin tocarse ni tocar ATACAR; anillo 2, por fuera.
	var ring1 := maxf(primary + gap + secondary, (secondary * 2.0 + gap) / sqrt(2.0))
	ring1 += 1.0
	var ring2 := ring1 + secondary * 2.0 + gap + 1.0
	for id: String in ARC:
		var spec: Array = ARC[id]
		var ring: int = spec[0]
		var degrees: float = spec[1]
		var angle := deg_to_rad(degrees)
		var distance := ring1 if ring == 1 else ring2
		centers[id] = attack + Vector2(cos(angle), -sin(angle)) * distance
	var small: float = radii["pause"]
	var x := safe.end.x - small
	for id: String in TOP_ROW:
		centers[id] = Vector2(x, safe.position.y + small)
		x -= small * 2.0 + gap
	var row_y := safe.position.y + small * 2.0 + gap + secondary
	x = safe.end.x - secondary
	for id: String in SECOND_ROW:
		centers[id] = Vector2(x, row_y)
		x -= secondary * 2.0 + gap
	cancel_radius = secondary
	cancel_center = Vector2(attack.x + primary - secondary, screen.size.y * 0.5)


func _place_indicators() -> void:
	var height := maxf(short_side * INDICATOR_HEIGHT, min_target)
	var limit := screen.size.x * (0.5 - CENTER_FREE_WIDTH * 0.5) - safe.position.x - gap
	var weapon_width := clampf(short_side * WEAPON_WIDTH, min_target, maxf(limit, min_target))
	var throw_width := clampf(short_side * THROWABLE_WIDTH, min_target, weapon_width)
	weapon_rect = Rect2(safe.position.x, safe.end.y - height, weapon_width, height)
	throwable_rect = Rect2(
		safe.position.x, weapon_rect.position.y - gap - height, throw_width, height
	)
	var noise_height := short_side * NOISE_HEIGHT
	noise_rect = Rect2(
		safe.position.x, throwable_rect.position.y - gap - noise_height, weapon_width, noise_height
	)


## Verdadero si los botones de las esquinas quedan fuera del centro libre y de la franja.
func _corners_fit() -> bool:
	var free := center_free_rect()
	var band := band_rect()
	for id: String in centers:
		var rect := touch_rect(id)
		if rect.intersects(free) or rect.intersects(band) or not safe.grow(0.5).encloses(rect):
			return false
	return true


## Zonas que se comprueban: botones (círculos en su cuadrado), Cancelar e indicadores.
func _zones() -> Dictionary:
	var zones: Dictionary = {}
	for id: String in centers:
		zones[id] = touch_rect(id)
	zones["cancel"] = Rect2(
		cancel_center - Vector2.ONE * cancel_radius, Vector2.ONE * cancel_radius * 2.0
	)
	zones["weapon"] = weapon_rect
	zones["throwable"] = throwable_rect
	zones["noise"] = noise_rect
	return zones


## Dos zonas sin la separación mínima: los botones se miden como círculos y los indicadores
## como rectángulos.
func _too_close(a: String, b: String, zones: Dictionary) -> bool:
	var need := gap - 0.01
	if _is_circle(a) and _is_circle(b):
		var ca := _circle_center(a)
		var cb := _circle_center(b)
		return ca.distance_to(cb) < _circle_radius(a) + _circle_radius(b) + need
	var ra: Rect2 = zones[a]
	var rb: Rect2 = zones[b]
	return ra.grow(need * 0.5).intersects(rb.grow(need * 0.5))


func _is_circle(name: String) -> bool:
	return centers.has(name) or name == "cancel"


func _circle_center(name: String) -> Vector2:
	if name == "cancel":
		return cancel_center
	var center: Vector2 = centers[name]
	return center


func _circle_radius(name: String) -> float:
	if name == "cancel":
		return cancel_radius
	var radius: float = radii[name]
	return radius
