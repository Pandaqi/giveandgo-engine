extends TestKit
## Skill-tempo tests: perfect catch (late in the dash-catch grace window),
## volley (fast ball redirected, not caught), pass reception (dash refill +
## boosted next throw) and buffered GRAB / THROW presses.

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


func _make_player(grid: ArenaGrid, spawn: Vector2) -> Player:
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


## One player and one resting ball well out of reach: [player, ball, grid, profile].
func _scene() -> Array:
	_throws = 0
	_catches = 0
	var grid := _room_grid()
	var profile := TuningStore.load_default()
	var player := _make_player(grid, Vector2(64.0, FLOOR_STAND_Y))
	var ball := _ball_on_floor(grid, Vector2(200.0, FLOOR_STAND_Y - 2.0))
	var balls: Array[Ball] = [ball]
	player.set_balls(balls)
	_step(player, 3)
	return [player, ball, grid, profile]


## Aim with the separate THROW button and release it: throws the held ball.
func _throw_now(player: Player) -> void:
	player.intent.dash_is_throw = false
	player.intent.throw_pressed = true
	player.intent.throw_held = true
	_step(player, 1)
	player.intent.throw_pressed = false
	player.intent.throw_held = false
	_step(player, 1)


func test_perfect_catch_boosts_the_next_throw() -> void:
	var plain := _scene()
	var plain_player: Player = plain[0] as Player
	var plain_ball: Ball = plain[1] as Ball
	assert_true(plain_player.take_ball(plain_ball), "held the ball for the baseline throw")
	_throw_now(plain_player)
	assert_false(plain_player.is_holding(), "the baseline throw left the hand")
	var baseline_speed := plain_ball.velocity.length()
	# Late in the post-dash grace window a dash-catch is perfect.
	var late := _scene()
	var player: Player = late[0] as Player
	var ball: Ball = late[1] as Ball
	var profile: TuningProfile = late[3] as TuningProfile
	ball.reset_at(player.global_position + Vector2(30.0, -2.0))
	player.motion.dash_left = 0.0
	player.motion.dash_grace_left = profile.player.dash_catch_grace * 0.2
	_step(player, 1)
	assert_true(player.is_holding(), "the late-grace dash-catch caught the ball")
	assert_true(player._ball_play._tempo.perfect_throw_left > 0.0, "a catch in the last part of the grace window is a perfect catch")
	_throw_now(player)
	assert_false(player.is_holding(), "the perfect-catch ball left the hand")
	var boosted_speed := ball.velocity.length()
	assert_true(boosted_speed > baseline_speed * 1.1, "the perfect-catch throw is faster (%.1f vs %.1f)" % [boosted_speed, baseline_speed])
	assert_true(player._ball_play._tempo.perfect_throw_left <= 0.0, "the boost is spent on the throw")


func test_early_grace_catch_is_not_perfect() -> void:
	var early := _scene()
	var player: Player = early[0] as Player
	var ball: Ball = early[1] as Ball
	var profile: TuningProfile = early[3] as TuningProfile
	ball.reset_at(player.global_position + Vector2(30.0, -2.0))
	player.motion.dash_left = 0.0
	player.motion.dash_grace_left = profile.player.dash_catch_grace
	_step(player, 1)
	assert_true(player.is_holding(), "an early-grace catch still catches the ball")
	assert_true(player._ball_play._tempo.perfect_throw_left <= 0.0, "a catch at the start of the grace window is not a perfect catch")


func test_volley_redirects_a_fast_ball_instead_of_catching() -> void:
	_catches = 0
	_throws = 0
	var grid := _room_grid()
	var profile := TuningStore.load_default()
	var ball := _ball_on_floor(grid, Vector2(104.0, FLOOR_STAND_Y - 2.0))
	var balls: Array[Ball] = [ball]
	var player := _make_player(grid, Vector2(64.0, FLOOR_STAND_Y))
	player.set_balls(balls)
	player.intent.dash_is_throw = false
	_step(player, 3)
	ball.reset_at(Vector2(104.0, FLOOR_STAND_Y - 2.0))
	ball.velocity = Vector2(-500.0, 0.0)
	player.intent.dash_pressed = true
	_step(player, 1)
	player.intent.dash_pressed = false
	assert_false(player.is_holding(), "a fast ball is volleyed, not caught")
	assert_eq(_catches, 0, "no catch happened on the volley")
	assert_true(player.did_kick, "the volley counts as a kick")
	assert_true(ball.velocity.x > 0.0, "the ball is redirected away from the player (v=%s)" % str(ball.velocity))
	assert_true(ball.velocity.length() > profile.player.volley_min_speed, "the volley carries speed (|v|=%.1f)" % ball.velocity.length())


func test_pass_reception_refills_dash_and_boosts_next_throw() -> void:
	var scene := _scene()
	var player: Player = scene[0] as Player
	var ball: Ball = scene[1] as Ball
	var profile: TuningProfile = scene[3] as TuningProfile
	player.motion.dash_cd_left = 0.25
	player.motion.dashes_left = 0
	player.grant_pass_tempo()
	assert_almost(player.motion.dash_cd_left, 0.0, 0.001, "a received pass refills the dash cooldown")
	assert_eq(player.motion.dashes_left, profile.player.max_air_dashes, "a received pass restores the air dash")
	assert_true(player._ball_play._tempo.pass_throw_left > 0.0, "a received pass arms the pass throw boost")
	assert_true(player.take_ball(ball), "held the received ball")
	_throw_now(player)
	var speed := ball.velocity.length()
	assert_true(speed > profile.player.throw_speed * 1.1, "the pass throw is faster than a normal throw (%.1f)" % speed)


func test_grab_press_is_buffered_until_a_ball_arrives() -> void:
	_catches = 0
	var grid := _room_grid()
	var player := _make_player(grid, Vector2(64.0, FLOOR_STAND_Y))
	var ball := _ball_on_floor(grid, Vector2(180.0, FLOOR_STAND_Y - 2.0))
	var balls: Array[Ball] = [ball]
	player.set_balls(balls)
	player.intent.dash_is_throw = false
	_step(player, 3)
	player.intent.grab_pressed = true
	_step(player, 1)
	player.intent.grab_pressed = false
	assert_false(player.is_holding(), "the ball was out of reach on the press")
	ball.reset_at(player.global_position + Vector2(30.0, -2.0))
	_step(player, 1)
	assert_true(player.is_holding(), "the buffered GRAB catches the ball as soon as it is in reach")
	assert_eq(_catches, 1, "the buffered grab fired one catch")


func test_throw_press_before_a_catch_fires_on_the_catch() -> void:
	var scene := _scene()
	var player: Player = scene[0] as Player
	var ball: Ball = scene[1] as Ball
	_throws = 0
	player.intent.dash_is_throw = false
	ball.reset_at(player.global_position + Vector2(30.0, -2.0))
	player.motion.dash_left = 0.05
	player.motion.dash_dir = Vector2.RIGHT
	player.motion.dash_rise_dir = 0.0
	player.intent.throw_pressed = true
	_step(player, 1)
	player.intent.throw_pressed = false
	assert_false(player.is_holding(), "the buffered throw fired as soon as the dash caught the ball")
	assert_eq(_throws, 1, "the buffered THROW press throws on the catch")
