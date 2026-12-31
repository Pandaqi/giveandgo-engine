extends TestKit
## Shared platformer motion: jump, double jump, coyote time, jump buffer, jump
## cut, wall cling, wall jump, air dash, dash-jump cancel, fast fall and the
## 2D/3D unit-scale parity that lets the same PlayerTune drive a 3D fighter.

const DT := 1.0 / 60.0
const SCALE_3D := 1.0 / 48.0


func _tune() -> PlayerTune:
	var profile := TuningStore.load_default()
	profile.ensure_valid()
	return profile.player


func _make(scale: float = 1.0, tune: PlayerTune = null) -> PlatformerMotion:
	return PlatformerMotion.new(tune if tune != null else _tune(), scale)


func test_jump_double_jump_and_no_triple_jump() -> void:
	var motion := _make()
	motion.jump_held = true
	motion.begin_tick(DT, true, true)
	motion.step(DT)
	assert_eq(motion.jumped_kind, &"jump", "a grounded press jumps")
	assert_almost(motion.rise, -motion.tune.jump_velocity, 0.001, "jump launches up at tuned speed")
	motion.begin_tick(DT, false, false)
	motion.step(DT)
	motion.begin_tick(DT, false, true)
	motion.step(DT)
	assert_eq(motion.jumped_kind, &"air", "a second press in the air is the double jump")
	motion.begin_tick(DT, false, false)
	motion.step(DT)
	motion.begin_tick(DT, false, true)
	motion.step(DT)
	assert_eq(motion.jumped_kind, &"", "no third jump with one air jump")


func test_coyote_time_and_jump_buffer() -> void:
	var tune := _tune()
	var motion := _make(1.0, tune)
	motion.begin_tick(DT, true, false)
	motion.step(DT)
	var frames_in_coyote := int(floor(tune.coyote_time / DT * 0.5))
	for _frame in frames_in_coyote:
		motion.begin_tick(DT, false, false)
		motion.step(DT)
	motion.begin_tick(DT, false, true)
	motion.step(DT)
	assert_eq(motion.jumped_kind, &"jump", "a jump just after leaving the ground still works (coyote time)")
	var late := _make(1.0, tune)
	late.begin_tick(DT, true, false)
	late.step(DT)
	late.air_jumps_left = 0
	var frames_past_coyote := int(ceil(tune.coyote_time / DT)) + 2
	for _frame in frames_past_coyote:
		late.begin_tick(DT, false, false)
		late.step(DT)
	late.jump_held = true
	late.begin_tick(DT, false, true)
	late.step(DT)
	assert_eq(late.jumped_kind, &"", "coyote time expires")
	# Jump buffer: press while falling with no jumps left, the buffered press
	# fires on the landing that follows.
	var buffered := _make(1.0, tune)
	buffered.begin_tick(DT, true, false)
	buffered.step(DT)
	buffered.air_jumps_left = 0
	var past_coyote := int(ceil(tune.coyote_time / DT)) + 1
	for _frame in past_coyote:
		buffered.begin_tick(DT, false, false)
		buffered.step(DT)
	buffered.jump_held = true
	buffered.begin_tick(DT, false, true)
	buffered.step(DT)
	assert_eq(buffered.jumped_kind, &"", "no jump is possible high in the air")
	var buffered_frames := maxi(1, int(floor(tune.jump_buffer_time / DT * 0.5)))
	for _frame in buffered_frames:
		buffered.begin_tick(DT, false, false)
		buffered.step(DT)
	buffered.begin_tick(DT, true, false)
	buffered.step(DT)
	assert_eq(buffered.jumped_kind, &"jump", "a press buffered shortly before landing jumps on landing")


func test_wall_cling_slows_the_fall_and_wall_jump_pushes_away() -> void:
	var tune := _tune()
	var motion := _make(1.0, tune)
	motion.wall_normal = Vector2(1.0, 0.0)
	motion.move_input = Vector2(-1.0, 0.0)
	motion.rise = -motion.scaled(tune.max_fall_speed)
	motion.begin_tick(DT, false, false)
	motion.step(DT)
	assert_true(motion.clinging, "pushing into a wall in the air clings")
	assert_true(motion.rise >= -motion.scaled(tune.wall_slide_speed) - 0.001, "wall cling caps the fall speed")
	motion.jump_held = true
	motion.begin_tick(DT, false, true)
	motion.step(DT)
	assert_eq(motion.jumped_kind, &"wall", "a jump on the wall is a wall jump")
	assert_true(motion.horizontal.x > motion.scaled(100.0), "the wall jump pushes away from the wall")
	assert_true(motion.rise > motion.scaled(100.0), "the wall jump launches upward")
	assert_almost(motion.horizontal.x, motion.scaled(tune.wall_jump_push), 0.001)
	assert_eq(motion.air_jumps_left, tune.air_jumps, "a wall jump refills the air jump")
	assert_false(motion.clinging, "the wall stick keeps the same wall from re-clinging at once")


func test_dash_ignores_gravity_ends_with_grace_and_cancels_into_a_jump() -> void:
	var tune := _tune()
	var motion := _make(1.0, tune)
	motion.begin_tick(DT, true, false)
	motion.move_input = Vector2(1.0, 0.0)
	motion.dash_pressed = true
	motion.step(DT)
	assert_true(motion.started_dash, "a press dashes")
	assert_almost(motion.horizontal.x, motion.scaled(tune.dash_speed), 0.01, "dash launches along the aim")
	assert_true(motion.in_dash_window(), "the dash window is open")
	var dash_frames := int(ceil(tune.dash_time / DT))
	for _frame in dash_frames:
		motion.begin_tick(DT, false, false)
		motion.step(DT)
	assert_false(motion.in_dash(), "the dash ends after its time")
	assert_true(motion.dash_just_ended, "the dash end is reported")
	assert_true(motion.dash_grace_left > 0.0, "the post-dash grace window opens")
	assert_almost(motion.horizontal.x, motion.scaled(tune.dash_speed) * tune.dash_end_retain, 0.01, "the dash keeps part of its speed")
	# Dash-jump cancel turns the dash around into an air jump.
	var cancel := _make(1.0, tune)
	cancel.jump_held = true
	cancel.begin_tick(DT, true, true)
	cancel.step(DT)
	for _frame in 2:
		cancel.begin_tick(DT, false, false)
		cancel.step(DT)
	cancel.move_input = Vector2(1.0, 0.0)
	cancel.dash_pressed = true
	cancel.step(DT)
	cancel.move_input = Vector2(-1.0, 0.0)
	cancel.begin_tick(DT, false, true)
	cancel.step(DT)
	assert_eq(cancel.jumped_kind, &"air", "jump during a dash cancels it into the air jump")
	assert_true(cancel.horizontal.x < 0.0, "the cancel turns the dash momentum around at once")
	assert_true(cancel.rise > 0.0, "the cancel still jumps up")
	assert_true(cancel.air_cancel_left > 0.0, "the cancel opens the full air control window")


func test_fast_fall_and_jump_cut() -> void:
	var tune := _tune()
	var plain := _make(1.0, tune)
	var fast := _make(1.0, tune)
	plain.begin_tick(DT, false, false)
	plain.step(DT)
	fast.begin_tick(DT, false, false)
	fast.fast_fall = true
	fast.step(DT)
	for _frame in 13:
		plain.begin_tick(DT, false, false)
		plain.step(DT)
		fast.begin_tick(DT, false, false)
		fast.fast_fall = true
		fast.step(DT)
	assert_true(fast.rise < plain.rise - plain.scaled(20.0), "fast fall drops faster")
	var cut_tune := _tune()
	cut_tune.jump_cut_multiplier = 0.5
	var cut := _make(1.0, cut_tune)
	cut.jump_held = true
	cut.begin_tick(DT, true, true)
	cut.step(DT)
	var full_rise := cut.rise
	cut.jump_held = false
	cut.begin_tick(DT, false, false)
	cut.step(DT)
	assert_true(cut.rise < full_rise * 0.6, "releasing jump early cuts the jump")


func test_2d_and_3d_unit_scale_give_the_same_jump() -> void:
	var tune := _tune()
	var flat := _make(1.0, tune)
	var space := _make(SCALE_3D, tune)
	flat.move_input = Vector2(1.0, 0.0)
	space.move_input = Vector2(1.0, 0.0)
	flat.jump_held = true
	space.jump_held = true
	flat.begin_tick(DT, true, true)
	space.begin_tick(DT, true, true)
	flat.step(DT)
	space.step(DT)
	var flat_y := 0.0
	var space_y := 0.0
	var flat_run := 0.0
	var space_run := 0.0
	for _frame in 20:
		flat.begin_tick(DT, false, false)
		space.begin_tick(DT, false, false)
		flat.step(DT)
		space.step(DT)
		flat_y += flat.rise * DT
		space_y += space.rise * DT
		flat_run += flat.horizontal.x * DT
		space_run += space.horizontal.x * DT
	assert_true(flat_y > 0.0, "the 2D jump leaves the ground")
	assert_almost(space_y, flat_y * SCALE_3D, 0.0001, "the 3D jump reaches the same height in metres")
	assert_almost(space.horizontal.x, flat.horizontal.x * SCALE_3D, 0.0001, "the 3D run speed is the scaled 2D speed")
	assert_almost(space_run, flat_run * SCALE_3D, 0.0001, "the 3D run distance matches the scaled 2D run")
