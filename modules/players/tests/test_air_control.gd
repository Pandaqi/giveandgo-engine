extends TestKit
## Air control feel: the dash-jump cancel (JUMP during a dash ends it, turns
## the momentum around and gives a short burst of air control), fast fall
## (holding DOWN in the air lands sooner) and the keyboard aim smoothing
## switch (key_aim_turn_rate = 0 snaps to the pressed 8-way direction).

const TS := 32
const DT := 1.0 / 60.0
const FLOOR_STAND_Y := 146.0

var _jumps: Array[StringName] = []


func _room_grid() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 8
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["########", "#......#", "#......#", "#......#", "#......#", "########"])
	return ArenaGrid.from_spec(spec)


func _make_player(grid: ArenaGrid, spawn: Vector2 = Vector2(100.0, 140.0)) -> Player:
	var profile := TuningStore.load_default()
	var player := Player.new()
	track(player)
	player.setup(0, profile.player, profile.ball)
	player.bind_arena(grid)
	player.set_balls([])
	player.reset_for_round(spawn)
	player.jumped.connect(func(_slot: int, _position: Vector2, kind: StringName) -> void:
		_jumps.append(kind))
	return player


func _step(player: Player, frames: int) -> void:
	for _frame in frames:
		player._physics_process(DT)


func test_dash_jump_cancel_ends_the_dash_and_turns_the_player() -> void:
	var profile := TuningStore.load_default()
	var player := _make_player(_room_grid())
	_step(player, 20)
	assert_true(player.is_on_floor_state(), "player starts on the floor")
	player.intent.jump_held = true
	player.intent.jump_pressed = true
	_step(player, 1)
	player.intent.jump_pressed = false
	_step(player, 2)
	player.intent.move_x = 1.0
	player.intent.dash_pressed = true
	_step(player, 1)
	player.intent.dash_pressed = false
	assert_true(player.velocity.x > profile.player.dash_speed - 10.0, "dash launches right")
	# Cancel the dash with the air jump while holding the other direction.
	player.intent.move_x = -1.0
	player.intent.jump_pressed = true
	_step(player, 1)
	player.intent.jump_pressed = false
	assert_eq(_jumps, [&"jump", &"air"], "pressing JUMP during a dash cancels it into the air jump")
	assert_true(player.velocity.x < 0.0, "the cancel turns the dash momentum around at once (vx=%.1f)" % player.velocity.x)
	assert_true(player.velocity.y < -100.0, "the cancel still jumps upward (vy=%.1f)" % player.velocity.y)
	var before_turn := player.velocity.x
	player.intent.move_x = 1.0
	_step(player, 1)
	assert_true(player.velocity.x > before_turn + 100.0, "the cancel window turns far faster than normal air control (vx=%.1f)" % player.velocity.x)
	player.intent.jump_held = false
	player.intent.move_x = 0.0


func test_holding_down_fast_falls_and_can_be_switched_off() -> void:
	var grid := _room_grid()
	var plain := _make_player(grid, Vector2(100.0, 90.0))
	var fast := _make_player(grid, Vector2(100.0, 90.0))
	fast.intent.move_y = 1.0
	_step(plain, 14)
	_step(fast, 14)
	assert_true(fast.global_position.y > plain.global_position.y + 20.0, "holding DOWN fast-falls (fast y=%.1f, plain y=%.1f)" % [fast.global_position.y, plain.global_position.y])
	var off := _make_player(grid, Vector2(100.0, 90.0))
	off.tune.fast_fall_enabled = false
	off.intent.move_y = 1.0
	_step(off, 14)
	assert_almost(off.global_position.y, plain.global_position.y, 0.5, "fast_fall_enabled = false restores the plain fall")


func test_keyboard_aim_turn_rate_zero_aims_instantly() -> void:
	var grid := _room_grid()
	var profile := TuningStore.load_default()
	var player := _make_player(grid, Vector2(64.0, FLOOR_STAND_Y - 2.0))
	player.tune.key_aim_turn_rate = 0.0
	var ball := Ball.new()
	track(ball)
	ball.setup(profile.ball, BallSpec.new(), grid)
	ball.reset_at(Vector2(64.0, FLOOR_STAND_Y - 2.0))
	var balls: Array[Ball] = [ball]
	player.set_balls(balls)
	_step(player, 3)
	assert_true(player.take_ball(ball))
	player.intent.dash_is_throw = true
	player.intent.move_y = -1.0
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 1)
	assert_true(player.is_aiming(), "holding the throw button aims")
	assert_almost(player.get_aim_direction().y, -1.0, 0.001, "turn rate 0 snaps straight to the key direction")
