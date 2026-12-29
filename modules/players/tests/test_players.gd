extends TestKit
## Platforming feel: run, jump, double jump, wall cling, wall jump, air dash,
## automatic body kicks, swept dash-catch, 360 degree aiming, hold-to-aim /
## release-to-throw and the ground shadow. Input comes from PlayerIntent,
## physics is stepped by hand.

const TS := 32
const DT := 1.0 / 60.0
## Default compact player (28 x 28) stands on the 160 px floor at y = 146.
const FLOOR_STAND_Y := 146.0

var _jumps: Array[StringName] = []
var _dashes: Array[Vector2] = []
var _kicks: int = 0
var _catches: int = 0
var _throws: int = 0


func _room_grid() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 8
	spec.rows = 4
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.rows = 6
	spec.solid_rows = PackedStringArray(["########", "#......#", "#......#", "#......#", "#......#", "########"])
	return ArenaGrid.from_spec(spec)


func _make_player(grid: ArenaGrid, tune: PlayerTune = null, spawn: Vector2 = Vector2(64.0, 140.0)) -> Player:
	var profile := TuningStore.load_default()
	var player := Player.new()
	track(player)
	player.setup(0, tune if tune != null else profile.player, profile.ball)
	player.bind_arena(grid)
	player.set_balls([])
	player.reset_for_round(spawn)
	player.jumped.connect(func(_slot: int, _position: Vector2, kind: StringName) -> void:
		_jumps.append(kind))
	player.dashed.connect(func(_slot: int, _position: Vector2, direction: Vector2) -> void:
		_dashes.append(direction))
	player.kicked_ball.connect(func(_slot: int, _position: Vector2) -> void:
		_kicks += 1)
	player.caught_ball.connect(func(_slot: int, _position: Vector2) -> void:
		_catches += 1)
	player.threw_ball.connect(func(_slot: int, _position: Vector2) -> void:
		_throws += 1)
	return player


func _step(player: Player, frames: int) -> void:
	for _frame in frames:
		player._physics_process(DT)


func _classic_tune() -> PlayerTune:
	for path in TuningStore.list_preset_paths():
		if TuningStore.preset_label(path).to_lower() == "classic":
			var profile := TuningStore.load_profile(path)
			if profile != null:
				return profile.player
	return null


func test_lands_and_runs_on_floor() -> void:
	var player := _make_player(_room_grid())
	_step(player, 20)
	assert_true(player.is_on_floor_state(), "player lands on the floor (pos=%s vel=%s)" % [str(player.global_position), str(player.velocity)])
	assert_almost(player.global_position.y, FLOOR_STAND_Y, 0.2)
	var start_x := player.global_position.x
	player.intent.move_x = 1.0
	_step(player, 12)
	assert_true(player.velocity.x > 100.0, "holding right accelerates the player")
	assert_true(player.global_position.x > start_x + 20.0, "player runs right")
	assert_true(player.get_aim_direction().x > 0.5)


func test_jump_double_jump_and_no_triple_jump() -> void:
	var player := _make_player(_room_grid())
	_step(player, 20)
	player.intent.jump_held = true
	player.intent.jump_pressed = true
	_step(player, 1)
	assert_eq(_jumps, [&"jump"])
	player.intent.jump_pressed = false
	_step(player, 2)
	assert_false(player.is_on_floor_state())
	assert_true(player.velocity.y < -100.0, "jump launches upward")
	player.intent.jump_pressed = true
	_step(player, 1)
	player.intent.jump_pressed = false
	assert_eq(_jumps, [&"jump", &"air"], "second jump in the air is a double jump")
	_step(player, 2)
	player.intent.jump_pressed = true
	_step(player, 1)
	player.intent.jump_pressed = false
	assert_eq(_jumps, [&"jump", &"air"], "no third jump with one air jump")
	player.intent.jump_held = false


func test_classic_tune_has_no_air_jump_and_no_dash() -> void:
	var tune := _classic_tune()
	assert_true(tune != null, "classic preset exists")
	if tune == null:
		return
	var player := _make_player(_room_grid(), tune)
	_step(player, 20)
	player.intent.jump_held = true
	player.intent.jump_pressed = true
	_step(player, 1)
	player.intent.jump_pressed = false
	assert_eq(_jumps, [&"jump"])
	_step(player, 3)
	player.intent.jump_pressed = true
	_step(player, 1)
	player.intent.jump_pressed = false
	assert_eq(_jumps, [&"jump"], "classic tune cannot jump in the air")
	player.intent.dash_pressed = true
	_step(player, 1)
	assert_true(_dashes.is_empty(), "classic tune cannot air dash")


func test_wall_cling_and_wall_jump() -> void:
	var profile := TuningStore.load_default()
	var player := _make_player(_room_grid(), null, Vector2(43.5, 100.0))
	player.intent.move_x = -1.0
	_step(player, 15)
	assert_almost(player.global_position.x, 32.0 + player.half_extents().x, 0.2, "player pressed against the left wall")
	assert_false(player.is_on_floor_state())
	assert_true(player.velocity.y > 0.0, "player is sliding down")
	assert_true(player.velocity.y <= profile.player.wall_slide_speed + 0.5, "wall cling slows the slide: vy=%f" % player.velocity.y)
	player.intent.jump_held = true
	player.intent.jump_pressed = true
	_step(player, 1)
	assert_eq(_jumps, [&"wall"], "wall jump reports kind wall")
	assert_true(player.velocity.x > 100.0, "wall jump pushes away from the wall")
	assert_true(player.velocity.y < -100.0, "wall jump launches upward")
	player.intent.jump_pressed = false


func test_air_dash_moves_fast_and_ignores_gravity_while_active() -> void:
	var profile := TuningStore.load_default()
	var player := _make_player(_room_grid(), null, Vector2(128.0, 100.0))
	player.intent.move_x = 1.0
	_step(player, 3)
	var before_x := player.global_position.x
	player.intent.dash_pressed = true
	_step(player, 1)
	player.intent.dash_pressed = false
	assert_eq(_dashes.size(), 1, "dash signal fired once")
	if _dashes.size() == 1:
		assert_almost(_dashes[0].x, 1.0, 0.01)
		assert_almost(_dashes[0].y, 0.0, 0.01)
	assert_almost(player.velocity.x, profile.player.dash_speed, 1.0, "dash uses dash speed")
	_step(player, 14)
	assert_true(player.global_position.x - before_x > 60.0, "dash covered ground")


func _ball_on_floor(grid: ArenaGrid, at: Vector2) -> Ball:
	var profile := TuningStore.load_default()
	var ball := Ball.new()
	track(ball)
	ball.setup(profile.ball, BallSpec.new(), grid)
	ball.reset_at(at)
	return ball


func test_running_into_ball_kicks_it_automatically() -> void:
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(150.0, 143.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, null, Vector2(100.0, 143.0))
	player.set_balls(balls)
	_step(player, 4)
	assert_false(player.is_holding(), "touching the ball does not catch it")
	assert_eq(_kicks, 0, "no contact yet")
	player.intent.move_x = 1.0
	_step(player, 10)
	assert_true(_kicks >= 1, "the round body kicks the ball on contact")
	assert_eq(ball.last_touch_slot, 0, "the kick credits the running player")
	assert_true(ball.is_free())
	assert_true(ball.velocity.x > 400.0, "ball carries the run speed and push: %s" % str(ball.velocity))
	assert_true(ball.can_be_caught_by(0), "a body kick never locks the player out of catching the ball")


func test_ball_rolling_into_still_player_bounces_off() -> void:
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(140.0, 143.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, null, Vector2(100.0, 143.0))
	player.set_balls(balls)
	_step(player, 4)
	ball.velocity = Vector2(-300.0, 0.0)
	for step in 8:
		if _kicks >= 1:
			break
		ball.global_position.x -= 5.0
		_step(player, 1)
	assert_true(_kicks >= 1, "a ball hitting the body bounces off")
	assert_true(ball.velocity.x > 100.0, "ball leaves along the contact normal: %s" % str(ball.velocity))
	assert_eq(ball.last_touch_slot, 0)


func test_dash_through_ball_catches_it() -> void:
	var profile := TuningStore.load_default()
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(170.0, 143.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, null, Vector2(100.0, 143.0))
	player.set_balls(balls)
	_step(player, 4)
	player.intent.move_x = 1.0
	player.intent.dash_pressed = true
	_step(player, 1)
	player.intent.dash_pressed = false
	_step(player, 5)
	assert_eq(_catches, 1, "dash through the ball catches it")
	assert_eq(_kicks, 0, "a dashing player catches instead of kicking")
	assert_true(player.is_holding(), "player holds the caught ball")
	assert_eq(player.get_held_ball(), ball)
	assert_false(ball.is_free(), "held ball is not free")
	assert_true(_dashes.size() == 1, "the catch used one dash")
	assert_true(player.dash_invulnerable_left >= 0.0)
	assert_almost(ball.global_position.x, player.global_position.x + profile.player.hold_offset.x + profile.player.hold_aim_shift, 2.0, "held ball sits on the aim offset")


func test_dash_while_holding_throws_without_dashing() -> void:
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(150.0, 143.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, null, Vector2(100.0, 143.0))
	player.set_balls(balls)
	_step(player, 4)
	player.intent.move_x = 1.0
	player.intent.dash_pressed = true
	_step(player, 1)
	player.intent.dash_pressed = false
	_step(player, 3)
	assert_true(player.is_holding(), "close dash catches the ball")
	_step(player, 12)
	assert_true(player.is_holding(), "the ball stays held after the dash ends")
	var dashes_before := _dashes.size()
	var speed_before := player.velocity.x
	player.intent.move_x = 1.0
	player.intent.move_y = 0.0
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 1)
	assert_eq(_throws, 0, "holding the throw button only enters aim mode")
	assert_true(player.is_aiming(), "aim mode is active while the throw button is held")
	player.intent.dash_pressed = false
	player.intent.dash_held = false
	_step(player, 1)
	assert_eq(_throws, 1, "releasing the throw button throws the ball")
	assert_true(ball.is_free())
	assert_false(player.is_holding())
	assert_true(ball.velocity.x > 400.0, "throw launches along the aim: %s" % str(ball.velocity))
	assert_eq(_dashes.size(), dashes_before, "throwing does not dash the player")
	assert_true(player.velocity.x <= maxf(speed_before, 260.0) + 1.0, "no dash burst on a throw: %f" % player.velocity.x)
	assert_false(ball.can_be_caught_by(0), "own throw cannot be re-caught during the lockout")


func test_aim_mode_uses_movement_keys_for_360_degree_aim() -> void:
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(150.0, 143.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, null, Vector2(100.0, 143.0))
	player.set_balls(balls)
	_step(player, 4)
	player.intent.move_x = 1.0
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 1)
	player.intent.dash_pressed = false
	player.intent.dash_held = false
	_step(player, 4)
	assert_true(player.is_holding(), "dash caught the ball")
	player.intent.move_x = 0.0
	_step(player, 14)
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 1)
	player.intent.dash_pressed = false
	assert_true(player.is_aiming(), "holding the throw button enters aim mode")
	var x_before := player.global_position.x
	player.intent.move_x = 0.0
	player.intent.move_y = -1.0
	_step(player, 10)
	assert_almost(player.get_aim_direction().y, -1.0, 0.01, "movement keys aim straight up while aiming")
	assert_almost(player.global_position.x, x_before, 1.0, "the player does not run while steering the aim with movement keys")
	var indicator := player.get_node("AimIndicator") as PlayerAimIndicator
	assert_true(indicator != null and indicator.is_shown(), "the aim arrow is shown while aiming")
	assert_true(indicator != null and indicator.aim_length() > 40.0, "the aim arrow has a visible length")
	player.intent.move_y = 0.0
	player.intent.move_x = -1.0
	_step(player, 1)
	var partial_x := player.get_aim_direction().x
	assert_true(partial_x < -0.05 and partial_x > -0.6, "keyboard aim smooths toward the new direction (x=%.3f)" % partial_x)
	_step(player, 12)
	assert_almost(player.get_aim_direction().x, -1.0, 0.01, "aim updates to the new key direction after the turn finishes")
	player.intent.move_x = 0.0
	player.intent.dash_held = false
	_step(player, 1)
	assert_false(player.is_holding(), "releasing throws the ball")
	assert_true(ball.velocity.x < -200.0, "throw flies along the aim: %s" % str(ball.velocity))
	assert_false(indicator.is_shown() if indicator != null else true, "the aim arrow hides after the throw")
	assert_true(player.did_catch and player.did_aim and player.did_throw, "tutorial flags record catch, aim and throw")


func test_dash_catch_covers_the_end_of_the_dash_with_a_grace_window() -> void:
	var grid := _room_grid()
	# The room is 256 px wide (walls at 0 and 256). From x=60 a dash covers at
	# most ~90 px; a ball at 186 is just out of reach during the dash itself.
	var ball := _ball_on_floor(grid, Vector2(186.0, 143.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, null, Vector2(60.0, 143.0))
	player.set_balls(balls)
	_step(player, 4)
	player.intent.dash_pressed = true
	_step(player, 1)
	player.intent.dash_pressed = false
	_step(player, 14)
	assert_true(player.is_holding(), "dash-catch still catches right after the dash ends (player x=%.1f ball x=%.1f)" % [player.global_position.x, ball.global_position.x])
	assert_eq(_kicks, 0, "a ball in the dash grace window is caught, not kicked")


func test_carrying_a_ball_does_not_root_keyboard_or_gamepad_players() -> void:
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(150.0, 143.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, null, Vector2(100.0, 143.0))
	player.set_balls(balls)
	_step(player, 4)
	player.intent.move_x = 1.0
	player.intent.dash_pressed = true
	_step(player, 1)
	player.intent.dash_pressed = false
	_step(player, 4)
	assert_true(player.is_holding(), "dash caught the ball")
	player.intent.move_x = 0.0
	_step(player, 14)
	assert_true(player.is_holding() and not player.is_aiming(), "carrying without the throw button is not aim mode")
	var start_x := player.global_position.x
	player.intent.move_x = -1.0
	_step(player, 8)
	assert_true(player.global_position.x < start_x - 6.0, "a keyboard player carrying a ball still walks")
	player.intent.move_x = 0.0
	_step(player, 10)
	player.intent.has_aim_stick = true
	player.intent.aim_x = 0.0
	player.intent.aim_y = 0.0
	var mid_x := player.global_position.x
	player.intent.move_x = 1.0
	_step(player, 8)
	assert_true(player.global_position.x > mid_x + 6.0, "a gamepad player with a centred right stick still walks while carrying")
	assert_true(player.is_holding(), "the ball is still held after walking")


func test_grab_button_catches_a_nearby_ball_in_three_and_four_button_setups() -> void:
	for setup: int in [3, 4]:
		var grid := _room_grid()
		var ball := _ball_on_floor(grid, Vector2(114.0, 143.0))
		var balls: Array[Ball] = [ball]
		var player := _make_player(grid, null, Vector2(100.0, 143.0))
		player.set_balls(balls)
		player.intent.dash_is_throw = setup == 2
		player.intent.grab_pressed = true
		_step(player, 1)
		player.intent.grab_pressed = false
		assert_true(player.is_holding(), "%d-button setup: GRAB picks up a free ball in reach" % setup)
		assert_eq(player.get_held_ball(), ball, "%d-button setup: the nearest ball is grabbed" % setup)
		_step(player, 4)
		assert_true(player.is_holding(), "%d-button setup: the grabbed ball stays held" % setup)


func test_shadow_sits_on_the_first_platform_below_and_fades_with_height() -> void:
	var spec := ArenaSpec.new()
	spec.columns = 8
	spec.rows = 8
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray([
		"########", "#......#", "#......#", "#..##..#", "#......#", "#......#", "#......#", "########",
	])
	var grid := ArenaGrid.from_spec(spec)
	assert_almost(grid.floor_below(128.0, 95.0), 96.0, 0.01, "floor_below finds the platform top")
	assert_almost(grid.floor_below(64.0, 95.0), 224.0, 0.01, "a column without a platform falls through to the lower floor")
	var open_spec := ArenaSpec.new()
	open_spec.columns = 4
	open_spec.rows = 4
	open_spec.tile_size = TS
	open_spec.wrap_horizontal = false
	open_spec.wrap_vertical = false
	open_spec.solid_rows = PackedStringArray(["####", "#...", "#...", "#..."])
	assert_true(is_nan(ArenaGrid.from_spec(open_spec).floor_below(48.0, 100.0)), "no platform below gives NAN")
	var player := _make_player(grid, null, Vector2(64.0, 60.0))
	player.velocity = Vector2.ZERO
	player._physics_process(DT)
	var visuals := player._visuals
	assert_almost(visuals.shadow_drop(), 224.0 - player.global_position.y, 0.6, "shadow drop is measured to the floor below")
	visuals._update_shadow()
	var far_scale := visuals.shadow_scale_now()
	var far_alpha := visuals.shadow_alpha_now()
	player.global_position = Vector2(128.0, 60.0)
	player.velocity = Vector2.ZERO
	player._prev_position = player.global_position
	player._physics_process(DT)
	assert_true(absf(visuals.shadow_drop() - (96.0 - player.global_position.y)) < 4.0, "shadow sits on the platform right below (drop %.1f)" % visuals.shadow_drop())
	visuals._update_shadow()
	var near_scale := visuals.shadow_scale_now()
	var near_alpha := visuals.shadow_alpha_now()
	assert_true(near_alpha > far_alpha, "a higher player casts a fainter shadow (%.2f vs %.2f)" % [far_alpha, near_alpha])
	assert_true(far_scale > near_scale, "a higher player casts a wider shadow (%.2f vs %.2f)" % [far_scale, near_scale])
	# No platform below at all: the shadow hides instead of floating in the air.
	player.global_position = Vector2(48.0, 60.0)
	player.grid = ArenaGrid.from_spec(open_spec)
	player.velocity = Vector2.ZERO
	player._prev_position = player.global_position
	player._physics_process(DT)
	assert_true(visuals.shadow_drop() < 0.0, "no platform below hides the shadow")


func test_player_runs_with_no_ball_system_at_all() -> void:
	# Reuse guarantee for other series games: the movement controller works
	# with no BallTune and an empty ball list (delivery, boomerang, ...).
	var profile := TuningStore.load_default()
	var player := Player.new()
	track(player)
	player.setup(0, profile.player, null)
	player.bind_arena(_room_grid())
	player.set_balls([])
	player.reset_for_round(Vector2(64.0, 140.0))
	_step(player, 20)
	assert_true(player.is_on_floor_state(), "a ball-free player lands and stands")
	player.intent.move_x = 1.0
	player.intent.jump_pressed = true
	_step(player, 8)
	assert_true(player.global_position.x > 70.0, "running works without a ball tune")
	assert_true(player.velocity.y < 0.0, "jumping works without a ball tune")
	player.intent.jump_pressed = false
	player.intent.dash_pressed = true
	_step(player, 2)
	assert_true(player.did_dash, "dashing works without a ball tune")
	assert_eq(player.get_held_ball(), null, "holding stays empty")
	assert_true(player.debug_circles().is_empty(), "debug circles are a safe no-op without a ball tune")


func test_shield_boost_invulnerability_and_downed() -> void:
	var player := _make_player(_room_grid())
	assert_true(player.can_be_hurt())
	player.grant_shield(1)
	assert_eq(player.shield, 1)
	assert_true(player.try_absorb_hit(), "shield absorbs one hit")
	assert_eq(player.shield, 0)
	assert_false(player.try_absorb_hit(), "empty shield absorbs nothing")
	player.grant_shield(9)
	assert_eq(player.shield, 3, "shield charges are capped")
	player.grant_speed_boost(2.0)
	assert_almost(player.boost_left, 2.0)
	_step(player, 6)
	assert_true(player.boost_left > 1.8 and player.boost_left < 2.0, "boost timer counts down")
	player.start_invulnerability(1.0)
	assert_false(player.can_be_hurt(), "invulnerable player cannot be hurt")
	player.set_downed()
	assert_true(player.is_downed())
	assert_false(player.can_be_hurt())
	player.revive_at(Vector2(64.0, 140.0), 0.5)
	assert_false(player.is_downed(), "revive clears downed")
	assert_false(player.can_be_hurt(), "revive grants brief invulnerability")
	_step(player, 36)
	assert_true(player.can_be_hurt(), "invulnerability expires")
