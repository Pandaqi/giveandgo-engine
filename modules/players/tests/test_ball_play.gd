extends TestKit
## Hold / aim / throw edge cases: a dash-catch on a still-held DASH button must
## not insta-throw, a dash started while holding still throws on release, and
## the aim helper bends throws gently while never touching a zero-strength aim.

const TS := 32
const DT := 1.0 / 60.0
## Default compact player (28 x 28) stands on the 160 px floor at y = 146.
const FLOOR_STAND_Y := 146.0

var _throws: int = 0
var _catches: int = 0


func _room_grid() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 8
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["########", "#......#", "#......#", "#......#", "#......#", "########"])
	return ArenaGrid.from_spec(spec)


func _ball_on_floor(grid: ArenaGrid, at: Vector2) -> Ball:
	var profile := TuningStore.load_default()
	var ball := Ball.new()
	track(ball)
	ball.setup(profile.ball, BallSpec.new(), grid)
	ball.reset_at(at)
	return ball


func _make_player(grid: ArenaGrid, spawn: Vector2 = Vector2(64.0, 140.0)) -> Player:
	var profile := TuningStore.load_default()
	var player := Player.new()
	track(player)
	player.setup(0, profile.player, profile.ball)
	player.bind_arena(grid)
	player.set_balls([])
	player.reset_for_round(spawn)
	player.caught_ball.connect(func(_slot: int, _position: Vector2) -> void:
		_catches += 1)
	player.threw_ball.connect(func(_slot: int, _position: Vector2) -> void:
		_throws += 1)
	return player


func _step(player: Player, frames: int) -> void:
	for _frame in frames:
		player._physics_process(DT)


func test_dash_catch_with_the_button_still_held_does_not_insta_throw() -> void:
	_throws = 0
	_catches = 0
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(152.0, FLOOR_STAND_Y))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, Vector2(48.0, FLOOR_STAND_Y))
	player.set_balls(balls)
	player.intent.dash_is_throw = true
	player.intent.move_x = 1.0
	_step(player, 3)
	# Press DASH empty-handed and keep the button down, like a human would.
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 1)
	player.intent.dash_pressed = false
	_step(player, 18)
	assert_eq(_catches, 1, "the dash caught the ball")
	assert_true(player.is_holding(), "the caught ball stays in hand")
	assert_eq(_throws, 0, "still holding DASH after the catch must not throw")
	assert_false(player.is_aiming(), "still holding DASH after the catch must not enter aim mode")
	_step(player, 10)
	assert_true(player.is_holding() and not player.is_aiming() and _throws == 0, "the held button keeps doing nothing")
	# Release: the ball stays in hand; this press was the dash, not a throw.
	player.intent.move_x = 0.0
	player.intent.dash_held = false
	_step(player, 2)
	assert_true(player.is_holding(), "releasing the dash button keeps the caught ball")
	assert_eq(_throws, 0, "releasing the dash does not throw the caught ball")
	assert_false(player.is_aiming())
	# A fresh press starts aiming; releasing it throws.
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 1)
	assert_true(player.is_aiming(), "a new DASH press starts aiming with the held ball")
	player.intent.dash_pressed = false
	_step(player, 2)
	player.intent.dash_held = false
	_step(player, 1)
	assert_eq(_throws, 1, "releasing the fresh press throws")
	assert_false(player.is_holding())
	assert_true(ball.velocity.x > 200.0 or ball.velocity.y < -100.0, "the ball flew off (v=%s)" % str(ball.velocity))


func test_dash_started_while_holding_still_throws_on_release() -> void:
	_throws = 0
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(64.0, FLOOR_STAND_Y))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid)
	player.set_balls(balls)
	_step(player, 3)
	player.intent.dash_is_throw = true
	assert_true(player.take_ball(ball), "held the ball first")
	player.intent.dash_held = true
	player._ball_play.on_dash_started()
	_step(player, 2)
	assert_true(player.is_aiming(), "a dash that began while holding leaves hold-to-aim working")
	assert_eq(_throws, 0)
	player.intent.dash_held = false
	_step(player, 1)
	assert_eq(_throws, 1, "releasing the button throws the ball")
	assert_false(player.is_holding())


func test_three_button_throw_button_unaffected_by_dash_latch() -> void:
	_throws = 0
	var grid := _room_grid()
	var ball := _ball_on_floor(grid, Vector2(152.0, FLOOR_STAND_Y))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, Vector2(48.0, FLOOR_STAND_Y))
	player.set_balls(balls)
	player.intent.dash_is_throw = false
	player.intent.move_x = 1.0
	_step(player, 3)
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 1)
	player.intent.dash_pressed = false
	_step(player, 18)
	assert_true(player.is_holding(), "the dash caught the ball in the 3-button setup too")
	player.intent.move_x = 0.0
	# The separate THROW button aims and throws even though DASH is still down.
	player.intent.throw_pressed = true
	player.intent.throw_held = true
	_step(player, 2)
	assert_true(player.is_aiming(), "the separate THROW button aims regardless of the dash button")
	player.intent.throw_pressed = false
	player.intent.throw_held = false
	_step(player, 1)
	assert_eq(_throws, 1, "releasing THROW throws the caught ball")


func test_aim_assist_bends_the_aim_toward_a_target_and_zero_strength_does_not() -> void:
	var grid := _room_grid()
	var player := _make_player(grid, Vector2(64.0, FLOOR_STAND_Y - 2.0))
	var ball := _ball_on_floor(grid, Vector2(64.0, FLOOR_STAND_Y - 2.0))
	var balls: Array[Ball] = [ball]
	player.set_balls(balls)
	_step(player, 3)
	assert_true(player.take_ball(ball))
	player.aim_targets = [Vector2(72.0, 63.0)]
	player.aim_assist = 1.0
	player.intent.dash_is_throw = true
	player.intent.move_y = -1.0
	player.intent.dash_pressed = true
	player.intent.dash_held = true
	_step(player, 12)  # let the keyboard aim smoothing settle straight up
	var full_dir := player.get_aim_direction()
	assert_true(full_dir.x > 0.015, "full aim assist bends the aim toward a target just off the line (dir=%s)" % str(full_dir))
	assert_true(full_dir.x < 0.2, "the bend is subtle: the aim still mostly points up (dir=%s)" % str(full_dir))
	assert_true(full_dir.y < -0.95)
	player.aim_assist = 0.0
	_step(player, 1)
	var raw_dir := player.get_aim_direction()
	assert_almost(raw_dir.x, 0.0, 0.001, "with the aim helper off the aim is exactly the raw input")
	assert_almost(raw_dir.y, -1.0, 0.001)
	# No targets at all: no helper even at full strength.
	player.aim_assist = 1.0
	player.aim_targets = []
	_step(player, 1)
	assert_almost(player.get_aim_direction().x, 0.0, 0.001, "no targets means no pull")


func test_keyboard_aim_turn_rate_zero_aims_instantly() -> void:
	var grid := _room_grid()
	var player := _make_player(grid, Vector2(64.0, FLOOR_STAND_Y - 2.0))
	player.tune.key_aim_turn_rate = 0.0
	var ball := _ball_on_floor(grid, Vector2(64.0, FLOOR_STAND_Y - 2.0))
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
