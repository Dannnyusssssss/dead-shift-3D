class_name Validation
extends RefCounted
## Borde único de validación: toda entrada externa (guardado, ajustes, URL) pasa por aquí
## antes de llegar a la lógica. Validación por lista blanca: tipo, rango, longitud y formato.
## Lo que no se reconoce se descarta; lo dañado vuelve a su valor por defecto.

## Semilla máxima admitida (entero positivo de 31 bits).
const SEED_MAX: int = 2147483647
## Longitud máxima de la cadena de consulta de la URL que se analiza.
const QUERY_MAX_LENGTH: int = 512
## Zona segura que informa la página: largo máximo del texto y margen máximo por lado.
const SAFE_INSETS_MAX_LENGTH: int = 64
const SAFE_INSET_MAX: float = 0.25
## Formato de los identificadores internos (objetos, zonas, enemigos).
const ID_PATTERN: String = "^[a-z0-9_]{1,32}$"

static var _id_regex: RegEx = null


## Analiza el texto guardado de los ajustes. Nunca falla: lo inválido vuelve al valor por defecto.
static func parse_settings(text: String) -> Dictionary:
	var result: Dictionary = SettingsSchema.defaults()
	var decoded: DataResult = SaveCodec.decode(text, SettingsSchema.VERSION)
	if not decoded.ok:
		return result
	var source: Dictionary = decoded.data
	for key: String in SettingsSchema.FLOATS:
		var spec: Array = SettingsSchema.FLOATS[key]
		var low: float = spec[0]
		var high: float = spec[1]
		var fallback: float = spec[2]
		result[key] = read_float(source, key, low, high, fallback)
	for key: String in SettingsSchema.INTS:
		var spec: Array = SettingsSchema.INTS[key]
		var low: int = spec[0]
		var high: int = spec[1]
		var fallback: int = spec[2]
		result[key] = read_int(source, key, low, high, fallback)
	var raw_version: float = source.get("version", 1.0)
	if int(raw_version) == 1:
		# Versión 1: Baja, Media y Alta eran 0, 1 y 2; ahora la Mínima va delante.
		result["quality"] = read_int(source, "quality", 0, 2, 1) + 1
	for key: String in SettingsSchema.BOOLS:
		var fallback: bool = SettingsSchema.BOOLS[key]
		result[key] = read_bool(source, key, fallback)
	result["bindings"] = parse_bindings(read_dict(source, "bindings"))
	result["touch_layout"] = parse_touch_layout(read_dict(source, "touch_layout"))
	return result


## Posiciones propias de los botones táctiles: botón -> [x, y], fracciones de 0 a 1 del área
## segura. Solo botones conocidos y pares de números finitos (lo que se sale se ajusta al
## límite); con más claves que botones se descarta todo (no es un guardado del juego).
static func parse_touch_layout(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	if source.size() > TouchLayout.KINDS.size():
		return result
	for key: Variant in source:
		if not key is String or not TouchLayout.KINDS.has(key):
			continue
		var raw: Variant = source[key]
		if not raw is Array:
			continue
		var pair: Array = raw
		if pair.size() != 2:
			continue
		var numbers: Array[float] = []
		for value: Variant in pair:
			if not (value is float or value is int):
				break
			var number: float = value
			if is_nan(number) or is_inf(number):
				break
			numbers.append(clampf(number, 0.0, 1.0))
		if numbers.size() == 2:
			var id: String = key
			result[id] = [numbers[0], numbers[1]]
	return result


## Mejores notas por dificultad. Versión 1: una sola nota (se jugaba en Fácil); versión 2:
## {"grades": {dificultad: letra}}. Solo dificultades conocidas y letras válidas; nunca falla.
static func parse_best(text: String, difficulties: Array[String], version: int) -> Dictionary:
	var result: Dictionary = {}
	var decoded: DataResult = SaveCodec.decode(text, version)
	if not decoded.ok:
		return result
	var source: Dictionary = decoded.data
	var raw_version: float = source.get("version", 1.0)
	if int(raw_version) == 1:
		var grade: Variant = source.get("grade")
		if grade is String and RunStats.GRADES.has(grade) and difficulties.has(Difficulty.EASY):
			result[Difficulty.EASY] = grade
		return result
	var grades := read_dict(source, "grades")
	for difficulty_id: String in difficulties:
		var grade: Variant = grades.get(difficulty_id)
		if grade is String and RunStats.GRADES.has(grade):
			result[difficulty_id] = grade
	return result


## Teclas reasignadas: solo acciones reasignables y teclas permitidas, y ninguna tecla usada
## por dos acciones (contando las de fábrica de las acciones no reasignadas). Ante un conflicto
## gana la acción que va antes en SettingsSchema.REBINDABLE; la otra vuelve a su tecla de fábrica.
static func parse_bindings(source: Dictionary) -> Dictionary:
	var wanted: Dictionary = {}
	for action: String in SettingsSchema.REBINDABLE:
		var raw: Variant = source.get(action)
		if not (raw is float or raw is int):
			continue
		var number: float = raw
		if is_nan(number) or is_inf(number) or number != floorf(number):
			continue
		var keycode := int(number)
		if SettingsSchema.is_allowed_key(keycode):
			wanted[action] = keycode
	var used: Array[int] = []
	for action: String in SettingsSchema.REBINDABLE:
		if not wanted.has(action):
			var defaults: Array = SettingsSchema.DEFAULT_BINDINGS[action]
			for keycode: Variant in defaults:
				var key_value: int = keycode
				used.append(key_value)
	var result: Dictionary = {}
	for action: String in SettingsSchema.REBINDABLE:
		if not wanted.has(action):
			continue
		var keycode: int = wanted[action]
		if used.has(keycode):
			continue
		used.append(keycode)
		result[action] = keycode
	return result


## Extrae el parámetro "seed" de una cadena de consulta de URL ("?seed=123").
## Devuelve -1 si no existe o no es válido (solo dígitos, dentro del rango).
static func parse_seed(query: String) -> int:
	if query.length() > QUERY_MAX_LENGTH:
		return -1
	var trimmed := query.trim_prefix("?")
	for pair: String in trimmed.split("&", false):
		var parts: PackedStringArray = pair.split("=", true, 1)
		if parts.size() != 2 or parts[0] != "seed":
			continue
		var value: String = parts[1]
		if value.is_empty() or value.length() > 10 or not value.is_valid_int():
			return -1
		if value.begins_with("-") or value.begins_with("+"):
			return -1
		var number := value.to_int()
		if number < 0 or number > SEED_MAX:
			return -1
		return number
	return -1


## Márgenes de la zona segura de la pantalla (muescas y bordes curvos) que escribe la página:
## «izquierda,arriba,derecha,abajo» como fracciones del ancho o alto. Cuatro números entre 0 y
## SAFE_INSET_MAX; si algo no encaja, sin márgenes (nunca se ejecuta ni interpreta otra cosa).
## Marca de sí o no que escribe la página: solo «1» exacto es verdadero; todo lo demás, falso.
static func parse_flag(text: String) -> bool:
	return text == "1"


static func parse_safe_insets(text: String) -> PackedFloat32Array:
	var none := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if text.is_empty() or text.length() > SAFE_INSETS_MAX_LENGTH:
		return none
	var parts := text.split(",", true)
	if parts.size() != 4:
		return none
	var result := PackedFloat32Array()
	for part: String in parts:
		if not part.is_valid_float():
			return none
		var value := part.to_float()
		if is_nan(value) or value < 0.0 or value > SAFE_INSET_MAX:
			return none
		result.append(value)
	return result


## Comprueba si un texto es un identificador interno válido.
static func is_valid_id(value: Variant) -> bool:
	if not value is String:
		return false
	if _id_regex == null:
		_id_regex = RegEx.create_from_string(ID_PATTERN)
	var text: String = value
	return _id_regex.search(text) != null


## Lee un número decimal; si no es número o no es finito devuelve el valor por defecto,
## y si está fuera de rango lo ajusta al límite.
static func read_float(
	source: Dictionary, key: String, min_value: float, max_value: float, fallback: float
) -> float:
	var raw: Variant = source.get(key)
	if not (raw is float or raw is int):
		return fallback
	var number: float = raw
	if is_nan(number) or is_inf(number):
		return fallback
	return clampf(number, min_value, max_value)


## Lee un entero; JSON solo tiene decimales, así que exige que no tenga parte fraccionaria.
static func read_int(
	source: Dictionary, key: String, min_value: int, max_value: int, fallback: int
) -> int:
	var raw: Variant = source.get(key)
	if not (raw is float or raw is int):
		return fallback
	var number: float = raw
	if is_nan(number) or is_inf(number) or number != floorf(number):
		return fallback
	if number < float(min_value):
		return min_value
	if number > float(max_value):
		return max_value
	return int(number)


## Lee un booleano estricto (no acepta 0, 1 ni textos).
static func read_bool(source: Dictionary, key: String, fallback: bool) -> bool:
	var raw: Variant = source.get(key)
	if raw is bool:
		return raw
	return fallback


## Lee un identificador; si no es válido devuelve "".
static func read_id(source: Dictionary, key: String) -> String:
	var raw: Variant = source.get(key)
	if is_valid_id(raw):
		return raw
	return ""


## Lee un subdiccionario; si no lo es devuelve uno vacío.
static func read_dict(source: Dictionary, key: String) -> Dictionary:
	var raw: Variant = source.get(key)
	if raw is Dictionary:
		return raw
	return {}


## Lee una lista de identificadores válidos, sin repetidos y con un máximo de elementos.
static func read_id_list(source: Dictionary, key: String, max_items: int) -> Array[String]:
	var result: Array[String] = []
	var raw: Variant = source.get(key)
	if not raw is Array:
		return result
	var list: Array = raw
	for item: Variant in list:
		if result.size() >= max_items:
			break
		if is_valid_id(item):
			var text: String = item
			if not result.has(text):
				result.append(text)
	return result
