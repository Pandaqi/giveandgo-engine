extends TestKit
## Pure math helpers: wrap, aim, kick launch and arcade scoring.

func test_wrap_value_and_point() -> void:
	assert_almost(WrapMath.wrap_value(-10.0, 100.0), 90.0)
	assert_almost(WrapMath.wrap_value(110.0, 100.0), 10.0)
	assert_almost(WrapMath.wrap_value(30.0, 100.0), 30.0)
	var size := Vector2(1280.0, 704.0)
	var wrapped := WrapMath.wrap_point(Vector2(-32.0, 709.0), size, true, true)
	assert_almost(wrapped.x, 1248.0)
	assert_almost(wrapped.y, 5.0)
	var walled := WrapMath.wrap_point(Vector2(-32.0, 709.0), size, false, false)
	assert_eq(walled, Vector2(-32.0, 709.0))


func test_nearest_delta_and_distance() -> void:
	var size := Vector2(1280.0, 704.0)
	var delta := WrapMath.nearest_delta(Vector2(5.0, 700.0), Vector2(1275.0, 5.0), size, true, true)
	assert_almost(delta.x, -10.0)
	assert_almost(delta.y, 9.0)
	assert_almost(WrapMath.nearest_distance(Vector2(5.0, 700.0), Vector2(1275.0, 5.0), size, true, true), sqrt(181.0))
	var flat := WrapMath.nearest_delta(Vector2(5.0, 700.0), Vector2(1275.0, 5.0), size, false, false)
	assert_almost(flat.x, 1270.0)


func test_aim_math() -> void:
	var none := Vector2.ZERO
	assert_eq(AimMath.resolve(none, none, false, false, Vector2.ZERO, Vector2.LEFT), Vector2.LEFT, "no aim input keeps the last aim")
	assert_eq(AimMath.resolve(Vector2(1.0, 0.0), none, false, false, Vector2.ZERO, Vector2.LEFT), Vector2.RIGHT)
	assert_eq(AimMath.resolve(Vector2(0.0, 1.0), none, false, false, Vector2.ZERO, Vector2.RIGHT), Vector2.DOWN)
	var diagonal := AimMath.resolve(Vector2(1.0, -1.0), none, false, false, Vector2.ZERO, Vector2.RIGHT)
	assert_almost(diagonal.length(), 1.0)
	assert_almost(diagonal.x, diagonal.y * -1.0)
	assert_almost(diagonal.x, 0.7071, 0.001, "keyboard aim is 8-way across the full circle")
	# The right stick aims 360 degrees independently of movement keys.
	assert_eq(AimMath.resolve(Vector2(-1.0, 0.0), Vector2(0.0, 0.6), true, false, Vector2.ZERO, Vector2.RIGHT), Vector2.DOWN)
	# A stick inside the deadzone falls back to the movement keys.
	assert_eq(AimMath.resolve(Vector2(1.0, 0.0), Vector2(0.1, 0.1), true, false, Vector2.ZERO, Vector2.UP), Vector2.RIGHT)
	# Pointer aim wins over everything and is normalized.
	assert_eq(AimMath.resolve(Vector2(-1.0, 0.0), Vector2(1.0, 0.0), true, true, Vector2(3.0, 4.0), Vector2.RIGHT), Vector2(0.6, 0.8))


func test_segment_math_sweeps() -> void:
	assert_true(SegmentMath.swept_overlap(Vector2.ZERO, Vector2(100.0, 0.0), Vector2(50.0, 20.0), 25.0), "a swept body touches a target 20 px off its path")
	assert_false(SegmentMath.swept_overlap(Vector2.ZERO, Vector2(100.0, 0.0), Vector2(50.0, 30.0), 25.0), "a target 30 px off the path is missed")
	assert_false(SegmentMath.swept_overlap(Vector2.ZERO, Vector2(100.0, 0.0), Vector2(140.0, 0.0), 25.0), "a target past the end of the path is missed")
	assert_true(SegmentMath.swept_overlap(Vector2.ZERO, Vector2(100.0, 0.0), Vector2(140.0, 0.0), 45.0))
	assert_almost(SegmentMath.point_distance(Vector2.ZERO, Vector2(10.0, 0.0), Vector2(5.0, 4.0)), 4.0)
	# A wrapped 8 px step across the seam still touches a ball beside it.
	assert_true(SegmentMath.wrapped_swept_overlap(Vector2(8.0, 0.0), Vector2(-2.0, 10.0), 16.0))
	assert_false(SegmentMath.wrapped_swept_overlap(Vector2(8.0, 0.0), Vector2(-2.0, 30.0), 16.0))


func test_kick_math() -> void:
	var flat := KickMath.aimed_direction(Vector2.RIGHT, 0.3)
	assert_almost(flat.length(), 1.0)
	assert_true(flat.y < 0.0, "sideways shots lift a little")
	assert_true(KickMath.aimed_direction(Vector2.UP, 0.3).y <= -0.99)
	var launch := KickMath.launch_velocity(Vector2.RIGHT, 0.0, 500.0, Vector2(100.0, 0.0), 0.5)
	assert_almost(launch.x, 550.0)
	assert_almost(launch.y, 0.0)


func test_score_rules() -> void:
	assert_eq(ScoreRules.chain_multiplier(0, 7), 1)
	assert_eq(ScoreRules.chain_multiplier(3, 7), 4)
	assert_eq(ScoreRules.chain_multiplier(50, 7), 8, "chain bonus is capped")
	assert_eq(ScoreRules.target_score(100, 2, 7), 300)
	assert_eq(ScoreRules.time_bonus(12.9, 5), 60)
	assert_eq(ScoreRules.time_bonus(-3.0, 5), 0)


func test_aim_assist_pull_snap_and_strength() -> void:
	var tune := TuningStore.load_default().player
	var origin := Vector2(100.0, 100.0)
	var up := Vector2.UP
	# A target about 2 degrees off the aim line, 80 px away: pulled gently toward it.
	var target := origin + up.rotated(deg_to_rad(2.0)) * 80.0
	var targets: Array[Vector2] = [target]
	var full := AimAssist.adjust(origin, up, targets, 1.0, tune)
	assert_eq(AimAssist.adjust(origin, up, targets, 0.0, tune), up, "zero strength leaves the aim exactly as it was")
	assert_almost(full.length(), 1.0)
	assert_true(full.x > 0.0, "the aim moves toward the target")
	# Error = degrees still left between the helped direction and the target.
	var error_of := func(dir: Vector2) -> float: return 2.0 - rad_to_deg(acos(clampf(dir.dot(up), -1.0, 1.0)))
	var full_error: float = error_of.call(full)
	assert_true(full_error > 0.5 and full_error < 1.5, "the pull is subtle at full strength (2 -> %.2f degrees of error left)" % full_error)
	var half_error: float = error_of.call(AimAssist.adjust(origin, up, targets, 0.5, tune))
	assert_true(half_error > full_error and half_error < 1.8, "half strength pulls less than full strength (%.2f vs %.2f degrees of error left)" % [half_error, full_error])
	# Outside the cone, out of range: nothing happens.
	var wide_list: Array[Vector2] = [origin + up.rotated(deg_to_rad(tune.aim_assist_degrees + 2.0)) * 80.0]
	assert_eq(AimAssist.adjust(origin, up, wide_list, 1.0, tune), up, "a target outside the cone is ignored")
	var far_list: Array[Vector2] = [origin + up.rotated(deg_to_rad(2.0)) * (tune.aim_assist_range + 50.0)]
	assert_eq(AimAssist.adjust(origin, up, far_list, 1.0, tune), up, "a target out of range is ignored")
	# The target nearest to the aim line wins, even on the other side.
	var two: Array[Vector2] = [target, origin + up.rotated(deg_to_rad(-1.5)) * 60.0]
	assert_true(AimAssist.adjust(origin, up, two, 1.0, tune).x < 0.0, "the best-aligned target wins")
	# The release snap removes more error inside its tighter cone; zero strength never snaps.
	var release := AimAssist.release_adjust(origin, up, targets, 1.0, tune)
	var release_error: float = error_of.call(release)
	assert_true(release_error < full_error, "the release snap removes more error than the hold pull (%.2f vs %.2f degrees left)" % [release_error, full_error])
	assert_true(release_error > 0.1, "the release snap is still a nudge, not a lock-on (%.2f degrees left)" % release_error)
	assert_eq(AimAssist.release_adjust(origin, up, targets, 0.0, tune), up, "no aim helper means no release snap")
	var release_wide: Array[Vector2] = [origin + up.rotated(deg_to_rad(tune.aim_release_degrees + 3.0)) * 60.0]
	assert_eq(AimAssist.release_adjust(origin, up, release_wide, 1.0, tune), up, "the release snap uses a tighter cone than the hold pull")
	# A target across the horizontal wrap seam is handled like a near one.
	var seam_far: Array[Vector2] = [Vector2(1010.0, 100.0)]
	assert_eq(AimAssist.adjust(Vector2(10.0, 100.0), Vector2.LEFT, seam_far, 1.0, tune, Vector2(1024.0, 576.0), true, false), Vector2.LEFT)
	var seam_off: Array[Vector2] = [Vector2(1010.0, 104.0)]
	var seam_dir := AimAssist.adjust(Vector2(10.0, 100.0), Vector2.LEFT, seam_off, 1.0, tune, Vector2(1024.0, 576.0), true, false)
	assert_true(seam_dir.y > 0.0 and seam_dir.x < -0.9, "a target across the wrap seam pulls the aim (dir=%s)" % str(seam_dir))
