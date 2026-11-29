extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Borde de validación con entradas hostiles: ajustes corruptos y semilla inválida en la
## URL (el guardado de partida se prueba en test_save_validation.gd). Nada debe romper el
## juego: lo dañado vuelve a su valor por defecto.


func _settings(json: String) -> Dictionary:
	return Validation.parse_settings(json)


func test_settings_defaults_on_garbage() -> void:
	var defaults := SettingsSchema.defaults()
	assert_eq(_settings(""), defaults)
	assert_eq(_settings("{{{"), defaults)
	assert_eq(_settings("[1,2]"), defaults)
	assert_eq(_settings('{"version": 99, "fov": 90}'), defaults, "versión futura")


func test_settings_wrong_types_fall_back() -> void:
	var result := _settings('{"version":1,"fov":"90","reduce_motion":1,"quality":"alta"}')
	assert_eq(result["fov"], 75.0)
	assert_eq(result["reduce_motion"], false, "1 no es booleano")
	assert_eq(result["quality"], SettingsSchema.QUALITY_MEDIUM)


func test_settings_out_of_range_is_clamped() -> void:
	var result := _settings('{"version":1,"fov":500,"volume_master":-3,"quality":9}')
	assert_eq(result["fov"], 100.0)
	assert_eq(result["volume_master"], 0.0)
	assert_eq(result["quality"], SettingsSchema.QUALITY_HIGH)


func test_settings_fractional_int_and_unknown_keys() -> void:
	var result := _settings('{"version":1,"quality":1.5,"admin":true,"__proto__":{}}')
	assert_eq(result["quality"], SettingsSchema.QUALITY_MEDIUM)
	assert_false(result.has("admin"))
	assert_false(result.has("__proto__"))


func test_settings_valid_values_survive() -> void:
	var result := _settings('{"version":2,"fov":90,"reduce_gore":true,"quality":0}')
	assert_eq(result["fov"], 90.0)
	assert_eq(result["reduce_gore"], true)
	assert_eq(result["quality"], SettingsSchema.QUALITY_MINIMUM)


## Los ajustes de la versión 1 no tenían la calidad Mínima: su Baja, Media y Alta (0, 1, 2)
## pasan a ser 1, 2 y 3, y lo inválido vuelve a Media.
func test_settings_version_1_quality_moves_up_one_level() -> void:
	assert_eq(_settings('{"version":1,"quality":0}')["quality"], SettingsSchema.QUALITY_LOW)
	assert_eq(_settings('{"version":1,"quality":1}')["quality"], SettingsSchema.QUALITY_MEDIUM)
	assert_eq(_settings('{"version":1,"quality":2}')["quality"], SettingsSchema.QUALITY_HIGH)
	assert_eq(_settings('{"version":1,"quality":-4}')["quality"], SettingsSchema.QUALITY_LOW)
	assert_eq(_settings('{"version":1,"quality":"x"}')["quality"], SettingsSchema.QUALITY_MEDIUM)
	assert_eq(_settings('{"version":3,"quality":0}')["quality"], SettingsSchema.QUALITY_MEDIUM)


func test_page_flag_is_true_only_for_exact_one() -> void:
	assert_true(Validation.parse_flag("1"))
	for text: String in ["", "0", "true", "1 ", "11", "sí", "<script>"]:
		assert_false(Validation.parse_flag(text), text)


func test_seed_valid() -> void:
	assert_eq(Validation.parse_seed("?seed=123"), 123)
	assert_eq(Validation.parse_seed("?a=1&seed=0"), 0)
	assert_eq(Validation.parse_seed("seed=2147483647"), Validation.SEED_MAX)


func test_seed_hostile() -> void:
	for query: String in [
		"",
		"?seed=",
		"?seed=-5",
		"?seed=+5",
		"?seed=12a",
		"?seed=1e5",
		"?seed=2147483648",
		"?seed=99999999999999",
		"?seed=<script>",
		"?seed=../../",
		"?seed=" + "9".repeat(600),
		"?other=5",
	]:
		assert_eq(Validation.parse_seed(query), -1, "rechaza: " + query.left(40))


func test_id_validation() -> void:
	assert_true(Validation.is_valid_id("police_zombie"))
	assert_false(Validation.is_valid_id("Mayus"))
	assert_false(Validation.is_valid_id("../x"))
	assert_false(Validation.is_valid_id(""))
	assert_false(Validation.is_valid_id("a".repeat(33)))
	assert_false(Validation.is_valid_id(42))


func test_touch_settings_defaults() -> void:
	var settings := _settings("{}")
	assert_false(settings["touch_labels"], "nombres de botones apagados por defecto")
	assert_true(settings["touch_vibration"], "vibración encendida por defecto")
	assert_eq(settings["touch_layout"], {})


func test_touch_layout_valid_positions_survive() -> void:
	var text := '{"version": 2, "touch_layout": {"attack": [0.5, 0.25], "pause": [1, 0]}}'
	var layout: Dictionary = _settings(text)["touch_layout"]
	assert_eq(layout, {"attack": [0.5, 0.25], "pause": [1.0, 0.0]})


func test_touch_layout_hostile_entries_are_dropped() -> void:
	var text := (
		'{"version": 2, "touch_layout": {'
		+ '"attack": "0.5,0.5", "reload": [0.5], "aim": [0.1, 0.2, 0.3], "crouch": [null, 0.5],'
		+ '"throw": ["0.5", 0.5], "interact": {"x": 0.5}, "heal": [true, false],'
		+ '"zombie": [0.5, 0.5], "../x": [0.1, 0.1], "map": [0.5, "1"]}}'
	)
	var layout: Dictionary = _settings(text)["touch_layout"]
	assert_eq(layout, {}, "tipos incorrectos, ids desconocidos y textos fuera")


func test_touch_layout_out_of_range_is_clamped() -> void:
	var text := '{"version": 2, "touch_layout": {"heal": [-3, 7.5], "map": [0.2, 1.0000001]}}'
	var layout: Dictionary = _settings(text)["touch_layout"]
	assert_eq(layout, {"heal": [0.0, 1.0], "map": [0.2, 1.0]})


func test_touch_layout_with_too_many_keys_is_rejected() -> void:
	var entries: Array[String] = []
	for id: String in TouchLayout.KINDS:
		entries.append('"%s": [0.5, 0.5]' % id)
	entries.append('"extra": [0.5, 0.5]')
	var text := '{"version": 2, "touch_layout": {%s}}' % ", ".join(entries)
	assert_eq(_settings(text)["touch_layout"], {}, "más claves que botones: se descarta")
	# Un diccionario ya decodificado con NaN o INF (no salen de JSON, pero sí de código).
	var direct := Validation.parse_touch_layout({"attack": [NAN, 0.5], "reload": [0.5, INF]})
	assert_eq(direct, {})
	assert_eq(Validation.parse_touch_layout({"aim": 5}), {})
