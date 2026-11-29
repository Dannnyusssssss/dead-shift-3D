extends GutTest
## Rastreador de dedos: el desplazamiento sale de la posición anterior del mismo dedo (nunca de
## otro), un dedo no visto empieza en cero y los saltos enormes se recortan.


func test_delta_is_per_finger() -> void:
	var tracker := TouchTracker.new()
	tracker.down(0, Vector2(100.0, 500.0))
	tracker.down(1, Vector2(1500.0, 400.0))
	assert_eq(tracker.move(1, Vector2(1510.0, 395.0)), Vector2(10.0, -5.0))
	assert_eq(tracker.move(0, Vector2(120.0, 500.0)), Vector2(20.0, 0.0))
	assert_eq(tracker.move(1, Vector2(1512.0, 395.0)), Vector2(2.0, 0.0), "no usa el otro dedo")


func test_unknown_finger_starts_at_zero() -> void:
	var tracker := TouchTracker.new()
	assert_eq(tracker.move(3, Vector2(50.0, 50.0)), Vector2.ZERO)
	assert_eq(tracker.move(3, Vector2(55.0, 50.0)), Vector2(5.0, 0.0))


func test_huge_jump_is_clamped_and_up_forgets() -> void:
	var tracker := TouchTracker.new()
	tracker.max_step = 100.0
	tracker.down(0, Vector2.ZERO)
	assert_almost_eq(tracker.move(0, Vector2(1000.0, 0.0)).length(), 100.0, 0.001)
	tracker.up(0)
	assert_false(tracker.has(0))
	assert_eq(
		tracker.move(0, Vector2(10.0, 10.0)), Vector2.ZERO, "tras levantarse empieza de nuevo"
	)
