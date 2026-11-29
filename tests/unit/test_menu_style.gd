extends GutTest
## Estilo de los menús: contraste AA de los textos sobre el fondo (4,5:1; el rojo de las letras
## también, el de las barras no hace falta), escala del marco para que el texto pequeño mida al
## menos 14 px CSS, tamaño del título que cabe, nombre partido en «DEAD SHIFT» y «3D», fecha del
## autoguardado y parpadeo de la linterna del fondo (nunca más de 3 bajadas por segundo).


func test_menu_text_contrast_is_aa() -> void:
	for color: Color in [MenuStyle.TEXT, MenuStyle.TEXT_DIM, MenuStyle.ACCENT_TEXT]:
		assert_gte(UiTheme.contrast(color, MenuStyle.BG), 4.5, str(color))
	assert_lt(
		UiTheme.contrast(MenuStyle.ACCENT, MenuStyle.BG), 4.5, "por eso las letras usan otro rojo"
	)
	# Sobre la barra de foco (rojo al 35 % encima del fondo) el texto sigue leyéndose.
	var bar := MenuStyle.BG.lerp(Color(MenuStyle.FOCUS_BAR, 1.0), MenuStyle.FOCUS_BAR.a)
	assert_gte(UiTheme.contrast(MenuStyle.TEXT, bar), 4.5)


func test_layout_scale_keeps_small_text_readable() -> void:
	assert_eq(MenuStyle.layout_scale(1.5), 1.0, "pantalla grande: sin agrandar")
	var phone := 0.3
	var factor := MenuStyle.layout_scale(phone)
	assert_gt(factor, 1.0)
	assert_almost_eq(
		MenuStyle.SMALL_SIZE * phone * factor, MenuStyle.MIN_TEXT_PX, 0.001, "14 px CSS justos"
	)
	assert_eq(MenuStyle.layout_scale(0.0), 1.0, "sin dato, sin agrandar")


func test_title_size_fits_and_stays_in_range() -> void:
	assert_eq(MenuStyle.title_size_for(1280.0, 720.0), MenuStyle.TITLE_SIZE, "cabe entero")
	var narrow := MenuStyle.title_size_for(240.0, 600.0)
	assert_lt(narrow, MenuStyle.TITLE_SIZE)
	assert_gte(narrow, 28)
	assert_true(MenuStyle.is_portrait(Vector2(300.0, 600.0)))
	assert_false(MenuStyle.is_portrait(Vector2(1280.0, 720.0)))


func test_title_header_splits_the_last_word() -> void:
	assert_eq(TitleHeader.split_name("Dead Shift 3D"), PackedStringArray(["DEAD SHIFT", "3D"]))
	assert_eq(TitleHeader.split_name("Uno"), PackedStringArray(["UNO", ""]))
	var parts := TitleHeader.split_name(Meta.GAME_NAME)
	assert_eq(parts[0] + " " + parts[1], Meta.GAME_NAME.to_upper(), "sale del nombre del juego")


func test_saved_label_shows_local_date_or_nothing() -> void:
	assert_eq(TitleScreen.saved_label(0), "", "sin fecha, sin texto")
	var unix := 1_795_000_000
	var text := TitleScreen.saved_label(unix)
	assert_true(text.begins_with(tr("start_saved_at").split("%")[0]), text)
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var local := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	assert_string_contains(text, "%02d:%02d" % [local["hour"], local["minute"]])
	assert_string_contains(text, str(local["year"]))


func test_flicker_never_passes_three_dips_per_second() -> void:
	for seed_value: int in [1, 2, 3, 11, 99]:
		var pattern := FlickerPattern.new(seed_value)
		var starts: Array[float] = []
		var lit := 0
		var frames := 60 * 120
		var was_dim := false
		for frame: int in frames:
			var level := pattern.step(1.0 / 60.0)
			var dim := level < 1.0
			if dim and not was_dim:
				starts.append(frame / 60.0)
			if not dim:
				lit += 1
			was_dim = dim
		assert_gt(starts.size(), 4, "parpadea de vez en cuando (semilla %d)" % seed_value)
		assert_gt(float(lit) / frames, 0.95, "casi siempre encendida")
		for i: int in range(1, starts.size()):
			assert_gte(starts[i] - starts[i - 1], FlickerPattern.MIN_DIP_GAP, "separación")


func test_flicker_is_reproducible() -> void:
	var a := FlickerPattern.new(5)
	var b := FlickerPattern.new(5)
	for _frame: int in 2000:
		assert_eq(a.step(0.02), b.step(0.02))


func test_backdrop_camera_loops_back_to_start() -> void:
	var start := TitleBackdrop.camera_transform(0.0)
	var loop := TitleBackdrop.camera_transform(TitleBackdrop.CAMERA_PERIOD)
	assert_true(start.origin.is_equal_approx(loop.origin), "vuelve al punto de partida")
	var middle := TitleBackdrop.camera_transform(TitleBackdrop.CAMERA_PERIOD * 0.5)
	assert_almost_eq(
		start.origin.z - middle.origin.z, TitleBackdrop.CAMERA_TRAVEL, 0.01, "avanza y vuelve"
	)


func test_continue_event_kinds() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	assert_true(ContentNotice.is_continue_event(key))
	key.echo = true
	assert_false(ContentNotice.is_continue_event(key), "la repetición no cuenta")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	assert_true(ContentNotice.is_continue_event(touch))
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	assert_true(ContentNotice.is_continue_event(pad))
	assert_false(ContentNotice.is_continue_event(InputEventMouseMotion.new()), "mover no cuenta")
