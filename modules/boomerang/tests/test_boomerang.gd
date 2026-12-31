extends TestKit
## Boomerang Phase 0: planar math, the dimension-agnostic flight rules and the
## event table. The same scenario runs in 2D planar space and through a 3D XZ
## adapter to prove the core does not depend on a dimension.


func _to_planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _from_planar(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y)


func _run_throw(flight: BoomerangFlight, targets: Dictionary, frames: int, active_catch: bool = false) -> Dictionary:
	var caught_at := -1
	var perfect := false
	var hits: Array[int] = []
	for frame in frames:
		var events := flight.step(1.0 / 60.0, targets, active_catch)
		for hit: int in events["hits"]:
			hits.append(hit)
		if bool(events["caught"]):
			caught_at = frame
			perfect = bool(events["perfect"])
			break
	return {"caught_at": caught_at, "perfect": perfect, "hits": hits}


func test_math_wrap_delta_crosses_the_short_seam() -> void:
	var delta := BoomerangMath.wrap_delta(Vector2(10.0, 50.0), Vector2(990.0, 60.0), Vector2(1000.0, 100.0))
	assert_almost(delta.x, -20.0, 0.001, "delta goes left across the seam")
	assert_almost(delta.y, 10.0, 0.001, "delta stays direct on an open axis")
	var wrapped := BoomerangMath.wrap_point(Vector2(-15.0, 130.0), Vector2(1000.0, 100.0))
	assert_almost(wrapped.x, 985.0, 0.001)
	assert_almost(wrapped.y, 30.0, 0.001)
	assert_eq(BoomerangMath.aim_direction(Vector2.ZERO), Vector2.RIGHT, "zero aim falls back to right")
	assert_almost(BoomerangMath.homing_speed(400.0, 1000.0, 0.1, 940.0), 500.0, 0.001)
	assert_eq(BoomerangMath.time_to_catch(326.0, 26.0, 300.0), 1.0)


func test_outbound_return_catch_one_hit_per_target() -> void:
	var flight := BoomerangFlight.new()
	flight.hold(Vector2(200.0, 200.0))
	assert_false(flight.recall(), "a held boomerang cannot be recalled")
	flight.launch(Vector2.RIGHT)
	assert_almost(flight.vel.x, flight.outbound_speed, 0.001)
	var targets := {7: Vector2(320.0, 200.0), 8: Vector2(420.0, 200.0)}
	var result := _run_throw(flight, targets, 400)
	assert_true(int(result["caught_at"]) > 0, "the boomerang comes back and is caught")
	assert_eq(flight.hits_this_throw, 2, "each target is hit once on the way out")
	assert_eq(result["hits"], [7, 8], "hits arrive in order")
	assert_true(flight.held, "the catch puts it back in the hand")
	var again := flight.step(1.0 / 60.0, targets)
	assert_eq(again["hits"].size(), 0, "a held boomerang does not hit anything")
	flight.launch(Vector2.LEFT)
	var second := _run_throw(flight, targets, 400)
	assert_true(int(second["caught_at"]) > 0, "a new throw returns again")
	assert_eq(flight.hits_this_throw, 0, "a throw without targets counts no hits")


func test_return_crosses_the_wrap_seam() -> void:
	var flight := BoomerangFlight.new()
	flight.wrap_size = Vector2(640.0, 360.0)
	flight.return_delay = 0.05
	flight.return_accel = 0.0
	flight.owner_pos = Vector2(20.0, 100.0)
	flight.launch(Vector2.LEFT, Vector2(200.0, 100.0))
	var result := _run_throw(flight, {}, 400)
	assert_true(int(result["caught_at"]) > 0, "homing returns across the seam")
	assert_almost(flight.pos.x, 20.0, 0.001, "caught at the owner position")


func test_early_recall_homes_before_the_delay() -> void:
	var flight := BoomerangFlight.new()
	flight.hold(Vector2(100.0, 100.0))
	flight.return_delay = 5.0
	flight.launch(Vector2.RIGHT)
	for _frame in 10:
		flight.step(1.0 / 60.0)
	assert_false(flight.homing, "not homing during the normal delay")
	assert_true(flight.recall(), "empty-hand press recalls the boomerang")
	assert_true(flight.homing, "recall starts homing at once")
	assert_true(flight.time_to_catch() > 0.0, "time to catch is reported while homing")
	assert_false(flight.recall(), "a second press does nothing")
	var result := _run_throw(flight, {}, 200)
	assert_true(int(result["caught_at"]) > 0, "an early recall still returns")


func test_perfect_catch_window() -> void:
	var flight := BoomerangFlight.new()
	flight.hold(Vector2(300.0, 100.0))
	flight.return_delay = 0.0
	flight.return_accel = 0.0
	flight.catch_radius = 20.0
	flight.perfect_window = 0.16
	flight.launch(Vector2.RIGHT)
	flight.home_speed = 400.0
	flight.homing = true
	flight.pos = Vector2(230.0, 100.0)
	assert_true(BoomerangMath.in_perfect_window(70.0, 20.0, 400.0, 0.16), "70 px is inside the perfect band")
	assert_false(BoomerangMath.in_perfect_window(150.0, 20.0, 400.0, 0.16), "150 px is too early for perfect")
	var perfect_result := {"caught": false, "perfect": false}
	for _frame in 60:
		perfect_result = flight.step(1.0 / 60.0, {}, true)
		if bool(perfect_result["caught"]):
			break
	assert_true(bool(perfect_result["caught"]), "the throw is caught")
	assert_true(bool(perfect_result["perfect"]), "a catch inside the timed band with an active catch press is perfect")
	flight.launch(Vector2.RIGHT)
	flight.home_speed = 400.0
	flight.homing = true
	flight.pos = Vector2(230.0, 100.0)
	var plain_result := {"caught": false, "perfect": false}
	for _frame in 60:
		plain_result = flight.step(1.0 / 60.0)
		if bool(plain_result["caught"]):
			break
	assert_true(bool(plain_result["caught"]), "a plain homing return is still caught")
	assert_false(bool(plain_result["perfect"]), "a plain homing return without an active catch press is not perfect")
	flight.launch(Vector2.RIGHT)
	flight.home_speed = 400.0
	flight.homing = true
	flight.pos = Vector2(290.0, 100.0)
	var normal_result := flight.step(1.0 / 60.0)
	assert_true(bool(normal_result["caught"]), "a return already inside the catch radius is still a catch")
	assert_false(bool(normal_result["perfect"]), "a catch that never crossed the band is not perfect")


func test_same_rules_in_2d_and_3d_xz_space() -> void:
	var flat := BoomerangFlight.new()
	flat.outbound_speed = 240.0
	flat.return_delay = 0.4
	flat.hold(Vector2(100.0, 150.0))
	flat.launch(Vector2(1.0, 0.4))
	var targets_2d := {1: Vector2(137.1, 164.8), 2: Vector2(174.3, 179.7)}
	var result_2d := _run_throw(flat, targets_2d, 400)
	var space := BoomerangFlight.new()
	space.outbound_speed = 240.0
	space.return_delay = 0.4
	space.hold(_to_planar(Vector3(100.0, 0.0, 150.0)))
	space.launch(_to_planar(Vector3(1.0, 0.0, 0.4)))
	var targets_3d := {1: Vector3(137.1, 0.0, 164.8), 2: Vector3(174.3, 0.0, 179.7)}
	var targets_for_flight := {}
	for id: int in targets_3d.keys():
		targets_for_flight[id] = _to_planar(targets_3d[id])
	var result_3d := _run_throw(space, targets_for_flight, 400)
	assert_eq(result_2d["hits"], result_3d["hits"], "the same targets are hit in both spaces")
	assert_eq(result_2d["hits"], [1, 2], "both targets were hit")
	assert_true(int(result_2d["caught_at"]) > 0 and int(result_3d["caught_at"]) > 0, "both throws return")
	assert_eq(result_2d, result_3d, "identical settings give identical 2D and 3D results")
	assert_almost(space.pos.x, 100.0, 0.001, "3D X plan matches")
	assert_almost(space.pos.y, 150.0, 0.001, "3D Z plan matches")
	var flat_again := BoomerangFlight.new()
	flat_again.outbound_speed = 240.0
	flat_again.return_delay = 0.4
	flat_again.hold(Vector2(100.0, 150.0))
	flat_again.launch(Vector2(1.0, 0.4))
	var result_same := _run_throw(flat_again, targets_2d, 400)
	assert_eq(result_same, result_2d, "repeating the 2D run is deterministic")


func test_event_table_scoring() -> void:
	var table := BoomerangEvents.default_table()
	assert_true(table.has(&"perfect"))
	assert_eq(table.title(&"perfect"), "PERFECT!")
	assert_eq(table.points(&"target"), 100)
	assert_eq(table.points(&"target", 3), 300, "points scale with the combo index")
	assert_eq(table.points(&"target", 0), 100, "combo index is at least one")
	assert_almost(table.charge(&"pinball"), 0.35)
	assert_eq(table.points(&"missing"), 0, "unknown rows score nothing")
