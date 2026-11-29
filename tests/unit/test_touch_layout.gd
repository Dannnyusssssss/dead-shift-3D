extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Distribución táctil: en cada pantalla horizontal (píxeles CSS), con la escala del jugador entre
## 80 y 130 %, con la interfaz ampliada y con muescas, ningún botón ni indicador queda en el 40 %
## central del ancho ni en la franja central del alto, fuera del área segura, por debajo de
## 48 px CSS o sin el 2 % de separación. También la histéresis de correr y la rueda de armas.

## Pantallas en píxeles CSS.
const SCREENS: Array[Vector2] = [
	Vector2(800, 360),
	Vector2(915, 412),
	Vector2(1280, 720),
	Vector2(1920, 1080),
	Vector2(2400, 1080),
	Vector2(1024, 768),
]
const BASE: Vector2 = Vector2(1280.0, 720.0)
const NO_INSETS: Array[float] = [0.0, 0.0, 0.0, 0.0]


## Distribución de una pantalla CSS con la escala del proyecto («expand») y de la interfaz.
func _layout(
	css: Vector2, player_scale: float, ui_scale: float, insets: Array[float]
) -> TouchLayout:
	var css_per_unit := minf(css.x / BASE.x, css.y / BASE.y) * ui_scale
	var screen := css / css_per_unit
	var safe := TouchLayout.safe_area_for(screen, PackedFloat32Array(insets))
	return TouchLayout.build(screen, safe, css_per_unit, player_scale)


func test_default_layout_fits_every_screen() -> void:
	var failures: Array[String] = []
	for css: Vector2 in SCREENS:
		for player_scale: float in [0.8, 1.0, 1.3]:
			for ui_scale: float in [1.0, 1.5]:
				var layout := _layout(css, player_scale, ui_scale, NO_INSETS)
				for problem: String in layout.problems():
					failures.append("%s ×%.1f ui %.1f: %s" % [css, player_scale, ui_scale, problem])
	assert_eq(failures.size(), 0, "\n".join(failures.slice(0, 30)))


func test_layout_respects_notch_and_gesture_bar() -> void:
	var failures: Array[String] = []
	# Muesca a la izquierda o a la derecha y barra de gestos abajo.
	var cases: Array = [[0.05, 0.0, 0.0, 0.04], [0.0, 0.0, 0.05, 0.04], [0.04, 0.02, 0.04, 0.05]]
	for css: Vector2 in SCREENS:
		for raw: Array in cases:
			var insets: Array[float] = []
			insets.assign(raw)
			var layout := _layout(css, 1.0, 1.0, insets)
			var notch := TouchLayout.safe_area_for(layout.screen.size, PackedFloat32Array(insets))
			assert_eq(layout.safe, notch)
			for problem: String in layout.problems():
				failures.append("%s %s: %s" % [css, raw, problem])
	assert_eq(failures.size(), 0, "\n".join(failures.slice(0, 30)))


func test_sizes_follow_short_side_with_minimum() -> void:
	var layout := _layout(Vector2(1920, 1080), 1.0, 1.0, NO_INSETS)
	var short := layout.short_side
	assert_almost_eq(layout.radii["attack"] * 2.0, short * 0.18, 0.5)
	assert_almost_eq(layout.radii["reload"] * 2.0, short * 0.13, 0.5)
	assert_almost_eq(layout.radii["pause"] * 2.0, short * 0.12, 0.5, "zona táctil del 12 %")
	assert_almost_eq(layout.visible_radii["pause"] * 2.0, short * 0.10, 0.5, "10 % visible")
	# En un celular pequeño y al 80 % ninguna zona baja de 48 px CSS.
	var phone := _layout(Vector2(800, 360), 0.8, 1.0, NO_INSETS)
	var css_per_unit := 0.5
	for id: String in TouchLayout.KINDS:
		var radius: float = phone.radii[id]
		assert_gte(radius * 2.0 * css_per_unit, 47.99, id)
	assert_gte(phone.weapon_rect.size.y * css_per_unit, 47.99)
	assert_gte(phone.throwable_rect.size.y * css_per_unit, 47.99)


func test_indicators_are_separated() -> void:
	for css: Vector2 in SCREENS:
		var layout := _layout(css, 1.0, 1.0, NO_INSETS)
		var gap := layout.weapon_rect.position.y - layout.throwable_rect.end.y
		assert_gte(gap, layout.short_side * 0.02 - 0.01, "arma y lanzable separados en %s" % css)
		assert_false(layout.weapon_rect.intersects(layout.throwable_rect))
		assert_false(layout.noise_rect.intersects(layout.throwable_rect), "ruido sobre el lanzable")
		assert_false(layout.noise_rect.intersects(layout.weapon_rect), "ruido sobre el arma")


func test_custom_position_moves_button_inside_safe_area() -> void:
	var css := Vector2(1280, 720)
	var safe := TouchLayout.safe_area_for(css, PackedFloat32Array(NO_INSETS))
	var custom := {"heal": Vector2(1.0, 1.0)}
	var layout := TouchLayout.build(css, safe, 1.0, 1.0, custom)
	var radius: float = layout.radii["heal"]
	assert_eq(layout.centers["heal"], safe.end - Vector2.ONE * radius, "pegado al borde, dentro")
	assert_true(layout.allows("heal", layout.centers["attack"] + Vector2(0, -1)) == false)
	assert_false(layout.allows("heal", css * 0.5), "el centro está prohibido")


func test_sprint_hysteresis_and_cone() -> void:
	var sprint := StickSprint.new()
	var radius := 100.0
	assert_false(sprint.update(Vector2(0, -110), radius), "dentro del aro no corre")
	assert_true(sprint.update(Vector2(0, -120), radius), "más allá de 1,15 corre")
	assert_true(sprint.update(Vector2(0, -100), radius), "entre 0,95 y 1,15 sigue")
	assert_false(sprint.update(Vector2(0, -90), radius), "bajo 0,95 para")
	var tilted := Vector2(0, -130).rotated(deg_to_rad(40.0))
	assert_false(sprint.update(tilted, radius), "a 40° no empieza")
	assert_true(sprint.update(Vector2(0, -130), radius))
	assert_true(sprint.update(tilted, radius), "a 40° sigue (sale a 50°)")
	assert_false(sprint.update(Vector2(0, -130).rotated(deg_to_rad(55.0)), radius))
	assert_false(sprint.update(Vector2(0, 130), radius), "hacia atrás nunca")


func test_radial_pick_sectors_and_dead_zone() -> void:
	assert_eq(RadialPick.pick(Vector2(0, -5), 3, 20.0), -1, "zona muerta")
	assert_eq(RadialPick.pick(Vector2(0, -50), 3, 20.0), 0, "arriba el primero")
	assert_eq(RadialPick.pick(Vector2(50, 30), 3, 20.0), 1, "abajo a la derecha el segundo")
	assert_eq(RadialPick.pick(Vector2(-50, 30), 3, 20.0), 2)
	assert_eq(RadialPick.pick(Vector2(50, 0), 4, 20.0), 1)
	assert_eq(RadialPick.pick(Vector2(50, 0), 0, 20.0), -1)
	assert_almost_eq(RadialPick.direction(1, 4).x, 1.0, 0.0001)
