extends TestKit
## Ball physics, hold/release and ball type data.

const TS := 32

var _bounces: int = 0


func _room_grid() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 6
	spec.rows = 4
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["######", "#....#", "#....#", "######"])
	return ArenaGrid.from_spec(spec)


func _make_ball(spec: BallSpec = null, grid: ArenaGrid = null) -> Ball:
	var profile := TuningStore.load_default()
	var ball := Ball.new()
	track(ball)
	ball.setup(profile.ball, spec if spec != null else BallSpec.new(), grid)
	return ball


func test_kick_sets_velocity_and_touch_slot() -> void:
	var ball := _make_ball(null, _room_grid())
	ball.reset_at(Vector2(80.0, 56.0))
	assert_true(ball.is_free())
	assert_true(ball.try_kick(Vector2(420.0, -160.0), 1, 0.3), "free ball accepts a kick")
	assert_almost(ball.velocity.x, 420.0)
	assert_almost(ball.velocity.y, -160.0)
	assert_eq(ball.last_touch_slot, 1)
	assert_true(ball.speed() > 400.0)
	assert_false(ball.can_be_caught_by(1), "kicker cannot catch the ball during the lockout")
	assert_false(ball.try_attach(null, 1), "attach needs a real anchor and an unlocked ball")


func test_attach_and_release() -> void:
	var ball := _make_ball(null, _room_grid())
	var anchor := Node2D.new()
	track(anchor)
	ball.reset_at(Vector2(96.0, 60.0))
	assert_true(ball.try_attach(anchor, 0), "free ball can be caught")
	assert_false(ball.is_free())
	assert_eq(ball.state, Ball.State.HELD)
	assert_true(ball.is_held_by(anchor))
	assert_false(ball.try_kick(Vector2(300.0, 0.0), 0, 0.2), "held ball cannot be kicked")
	assert_true(ball.try_release(anchor, Vector2(-380.0, -200.0), 0, 0.25), "held ball can be thrown")
	assert_true(ball.is_free())
	assert_almost(ball.velocity.x, -380.0)
	assert_almost(ball.velocity.y, -200.0)
	assert_false(ball.try_release(anchor, Vector2.ZERO, 0, 0.25), "cannot release twice")


func test_ball_bounces_on_floor() -> void:
	_bounces = 0
	var ball := _make_ball(null, _room_grid())
	ball.bounced.connect(func(_normal: Vector2, _impact: float, _surface: int, _position: Vector2) -> void:
		_bounces += 1)
	ball.reset_at(Vector2(80.0, 50.0))
	ball.velocity = Vector2(0.0, 320.0)
	var bounced_up := false
	for _frame in 30:
		ball._physics_process(1.0 / 60.0)
		if ball.velocity.y < -20.0:
			bounced_up = true
	assert_true(_bounces >= 1, "ball touched the floor")
	assert_true(bounced_up, "ball bounced back up after hitting the floor")
	assert_true(ball.global_position.y <= 96.0 - ball.radius() + 1.0, "ball stayed above the floor")


func test_bounce_count_only_counts_real_bounces() -> void:
	var ball := _make_ball(null, _room_grid())
	ball.reset_at(Vector2(80.0, 79.5))
	ball.velocity = Vector2(40.0, 0.0)
	for _frame in 24:
		ball._physics_process(1.0 / 60.0)
	assert_eq(ball.bounce_count, 0, "resting and rolling on the floor never counts as a bank")
	ball.reset_at(Vector2(80.0, 50.0))
	ball.velocity = Vector2(0.0, 320.0)
	for _frame in 20:
		ball._physics_process(1.0 / 60.0)
	assert_true(ball.bounce_count >= 1, "a hard bounce off the floor counts as a bank")


func test_ball_rolls_on_top_of_spikes_instead_of_sinking_in() -> void:
	var spec := ArenaSpec.new()
	spec.columns = 6
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["######", "#....#", "#....#", "#....#", "#^^###", "######"])
	var ball := _make_ball(null, ArenaGrid.from_spec(spec))
	ball.reset_at(Vector2(52.0, 80.0))
	ball.velocity = Vector2(0.0, 60.0)
	for _frame in 40:
		ball._physics_process(1.0 / 60.0)
	var spike_top := 4.0 * TS
	assert_true(ball.global_position.y + ball.radius() <= spike_top + 0.5, "ball never sinks into the spike tile: %s" % str(ball.global_position))
	assert_true(ball.global_position.y + ball.radius() > spike_top - 16.0, "ball stays on the spike tile top: %s" % str(ball.global_position))


func test_ball_wraps_in_torus_arena() -> void:
	var spec := ArenaSpec.new()
	spec.columns = 10
	spec.rows = 4
	spec.tile_size = TS
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	spec.solid_rows = PackedStringArray(["..........", "..........", "..........", ".........."])
	var ball := _make_ball(null, ArenaGrid.from_spec(spec))
	ball.reset_at(Vector2(6.0, 64.0))
	ball.velocity = Vector2(-300.0, 0.0)
	for _frame in 30:
		ball._physics_process(1.0 / 60.0)
	# 0.5 s at 300 px/s from x = 6: -144 px, wrapped on a 320 px wide arena = 176 px.
	assert_almost(ball.global_position.x, 176.0, 6.0, "ball leaving the left edge appears on the right: %s" % str(ball.global_position))
	assert_true(ball.global_position.y >= 0.0 and ball.global_position.y < 128.0, "ball stays inside the vertical wrap range")


func test_ball_squeezed_into_a_wall_never_tunnels_through() -> void:
	# Room: walls at x 0..32 and 160..192, floor top 96.
	var grid := _room_grid()
	var ball := _make_ball(null, grid)
	var br := ball.radius()
	var right_limit := 160.0 - br
	var left_limit := 32.0 + br
	# Pushed 3 px into the right wall and drifting away from it.
	ball.reset_at(Vector2(right_limit + 3.0, 60.0))
	ball.velocity = Vector2(-40.0, 0.0)
	for _frame in 12:
		ball._physics_process(1.0 / 60.0)
		assert_true(ball.global_position.x <= right_limit + 0.01, "the ball stays inside the right wall (x=%.2f)" % ball.global_position.x)
		assert_true(ball.global_position.x >= left_limit - 0.01, "the ball never pops out on the left side (x=%.2f)" % ball.global_position.x)
	# Pushed into the wall while moving further in: it stops on the near side and bounces back.
	ball.reset_at(Vector2(right_limit + 3.0, 60.0))
	ball.velocity = Vector2(300.0, 0.0)
	ball._physics_process(1.0 / 60.0)
	assert_true(ball.global_position.x <= right_limit + 0.01, "the wall squeeze stays on the near side (x=%.2f)" % ball.global_position.x)
	assert_true(ball.velocity.x < 0.0, "the wall pushes the squeezed ball back into the room (vx=%.1f)" % ball.velocity.x)
	# A body kick that shoves the ball into the wall depenetrates the correction.
	ball.reset_at(Vector2(right_limit - 2.0, 60.0))
	var body := Vector2(ball.global_position.x - 20.0, 60.0)
	assert_true(ball.try_body_bounce(body, Vector2(240.0, 0.0), 0, 14.0 + br, 115.0, 0.95, 0.25), "the body reaches the ball")
	assert_true(ball.global_position.x <= right_limit + 0.01, "the kick correction leaves the ball inside the room (x=%.2f)" % ball.global_position.x)
	ball.velocity = Vector2(300.0, 0.0)
	for _frame in 10:
		ball._physics_process(1.0 / 60.0)
		assert_true(ball.global_position.x <= right_limit + 0.01 and ball.global_position.x >= left_limit - 0.01, "the squeezed ball stays in the room (x=%.2f)" % ball.global_position.x)
	# On a torus arena, an enemy swat that pushes the ball into a floating block
	# must keep it on the same side of the block.
	var torus_spec := ArenaSpec.new()
	torus_spec.columns = 10
	torus_spec.rows = 4
	torus_spec.tile_size = TS
	torus_spec.wrap_horizontal = true
	torus_spec.wrap_vertical = true
	torus_spec.solid_rows = PackedStringArray(["..........", "....##....", "....##....", ".........."])
	var torus := ArenaGrid.from_spec(torus_spec)
	var block_left := 4.0 * TS
	var torus_ball := _make_ball(null, torus)
	torus_ball.reset_at(Vector2(block_left - 16.0 - 2.0, 64.0))
	torus_ball.velocity = Vector2(0.0, 0.0)
	torus_ball.apply_deflection(Vector2(block_left - 16.0 - 24.0, 64.0), 200.0, 0.6, 40.0, 16.0 + 10.0)
	assert_true(torus_ball.global_position.x < block_left, "the swatted ball stays left of the block (x=%.2f)" % torus_ball.global_position.x)
	for _frame in 20:
		torus_ball._physics_process(1.0 / 60.0)
		assert_true(torus_ball.global_position.x < block_left, "the ball never crosses through the block (x=%.2f)" % torus_ball.global_position.x)


func test_ball_specs_change_behaviour() -> void:
	var match_ball := load("res://giveandgo-engine/modules/balls/specs/match-ball.tres") as BallSpec
	var heavy := load("res://giveandgo-engine/modules/balls/specs/heavy-ball.tres") as BallSpec
	var blaze := load("res://giveandgo-engine/modules/balls/specs/blaze-ball.tres") as BallSpec
	assert_true(match_ball != null and heavy != null and blaze != null, "three ball specs load")
	if match_ball == null or heavy == null or blaze == null:
		return
	assert_true(heavy.damage > match_ball.damage, "heavy ball hits harder")
	assert_true(blaze.speed_scale > match_ball.speed_scale, "blaze ball is faster")
	var normal := _make_ball(match_ball, _room_grid())
	var heavy_ball := _make_ball(heavy, _room_grid())
	assert_true(heavy_ball.radius() >= normal.radius())
	assert_true(heavy_ball.launch_velocity(Vector2(500.0, 0.0)).length() != normal.launch_velocity(Vector2(500.0, 0.0)).length()
		or heavy.kick_scale != match_ball.kick_scale, "kick scale belongs to the ball type")


func test_every_ball_type_fits_the_standard_gate() -> void:
	var profile := TuningStore.load_default()
	var gate := GameSizes.GATE_TILES * GameSizes.TILE
	for ball_name: String in ["match-ball", "heavy-ball", "blaze-ball"]:
		var spec := load("res://giveandgo-engine/modules/balls/specs/%s.tres" % ball_name) as BallSpec
		assert_true(spec != null, "%s loads" % ball_name)
		if spec != null:
			var diameter := spec.radius(profile.ball) * 2.0
			assert_true(diameter + 8.0 < gate, "%s (diameter %.0f px) fits a two-tile gate (%.0f px) with slack" % [ball_name, diameter, gate])


func test_ball_sizes_scale_physics_and_art() -> void:
	var profile := TuningStore.load_default()
	var base_radius := profile.ball.radius
	var specs := {
		"match-ball": 1.0,
		"heavy-ball": 1.3,
		"blaze-ball": 0.8,
	}
	for ball_name: String in specs:
		var spec := load("res://giveandgo-engine/modules/balls/specs/%s.tres" % ball_name) as BallSpec
		assert_true(spec != null, "%s loads" % ball_name)
		if spec == null:
			continue
		var expected: float = base_radius * float(specs[ball_name])
		assert_almost(spec.radius(profile.ball), expected, 0.01, "%s radius follows its size scale" % ball_name)
		var ball := _make_ball(spec, _room_grid())
		assert_almost(ball.radius(), expected * profile.ball.size_scales[0], 0.01, "%s ball starts at its small size" % ball_name)
		ball.set_grow_level(profile.ball.max_level())
		assert_almost(ball.radius(), expected * profile.ball.size_scales[profile.ball.max_level()], 0.01, "%s ball collides at its grown size" % ball_name)
		ball.set_grow_level(profile.ball.max_level())
		assert_almost(ball.radius(), expected * profile.ball.size_scales[profile.ball.max_level()], 0.01, "%s grown ball follows its size scale" % ball_name)
		var visuals := BallVisuals.new()
		track(visuals)
		visuals.setup(profile.ball, spec)
		visuals.tick(Vector2(80.0, 56.0), Vector2.ZERO, false, 0.0)
		assert_almost(visuals.visual_scale(), expected / 16.0, 0.01, "%s sprite scales with its radius" % ball_name)
	assert_true(base_radius * 2.0 > GameSizes.PLAYER_SIZE.y, "the big ball is wider than the default player")


func test_boomerang_ball_returns_to_its_thrower() -> void:
	var profile := TuningStore.load_default()
	var spec := ArenaSpec.new()
	spec.columns = 20
	spec.rows = 5
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["####################", "#..................#", "#..................#", "#..................#", "####################"])
	var grid := ArenaGrid.from_spec(spec)
	var player := Player.new()
	track(player)
	player.setup(0, profile.player, profile.ball)
	player.bind_arena(grid)
	player.reset_for_round(Vector2(64.0, 111.0))
	var boomerang := BallSpec.new()
	boomerang.behavior = &"boomerang"
	boomerang.return_delay = 0.2
	boomerang.return_accel = 6000.0
	boomerang.gravity_scale = 0.0
	var ball := _make_ball(boomerang, grid)
	player.set_balls([ball])
	assert_true(ball.behavior is BoomerangBallBehavior, "the spec picks the boomerang behavior")
	ball.reset_at(Vector2(70.0, 100.0))
	assert_true(player.take_ball(ball), "the player takes the boomerang")
	player._ball_play.throw_held()
	assert_true(ball.is_free() and ball.return_owner == player, "a throw remembers the thrower")
	assert_eq(ball.throw_slot, 0)
	var far_x := 0.0
	for _frame in 120:
		player._physics_process(1.0 / 60.0)
		ball._physics_process(1.0 / 60.0)
		far_x = maxf(far_x, ball.global_position.x)
		if player.is_holding():
			break
	assert_true(far_x > 160.0, "the boomerang flies out before homing back (max x %.0f)" % far_x)
	assert_true(player.is_holding(), "the boomerang lands back in the thrower's hands")
	assert_false(ball.is_free(), "returned ball is held again")
	assert_eq(ball.throw_slot, -1, "catching clears the shot credit")
	# A standard ball is never steered by the boomerang behavior.
	var plain := _make_ball(BallSpec.new(), grid)
	assert_true(plain.behavior is StandardBallBehavior, "plain specs use the standard behavior")
	assert_eq(BallBehaviors.create(&"unknown").get_script(), StandardBallBehavior, "unknown ids fall back to standard")


func test_ball_trail_splits_at_the_wrap_seam() -> void:
	var profile := TuningStore.load_default()
	var visuals := BallVisuals.new()
	track(visuals)
	visuals.setup(profile.ball)
	var size := Vector2(320.0, 128.0)
	var velocity := Vector2(400.0, 0.0)
	for x: float in [290.0, 304.0, 318.0, 12.0, 26.0, 40.0]:
		visuals.tick(Vector2(x, 64.0), velocity, false, 1.0 / 120.0, size, true, true)
	assert_eq(visuals.trail_piece_count(), 2, "a wrapped ball draws two trail pieces, not one line across the arena")
	for piece in visuals.trail_points():
		for index in range(1, piece.size()):
			assert_true(absf(piece[index].x - piece[index - 1].x) < size.x * 0.5, "no trail segment jumps across the wrap seam")


func test_passes_grow_the_ball_and_untouched_balls_shrink() -> void:
	var ball := _make_ball(null, _room_grid())
	ball.reset_at(Vector2(80.0, 56.0))
	var flight := ball._flight
	var made: Array = []
	ball.pass_made.connect(func(from_slot: int, to_slot: int, _position: Vector2) -> void: made.append([from_slot, to_slot]))
	assert_true(ball.try_kick(Vector2(300.0, 0.0), 0, 0.01), "player A kicks the ball")
	assert_eq(ball.clean_pass_from, 0, "the kicked ball carries a live pass from A")
	assert_true(ball.try_body_bounce(Vector2(70.0, 56.0), Vector2.ZERO, 1, 30.0, 1.0, 0.5, 0.01), "player B touches the ball")
	assert_eq(made, [[0, 1]] as Array, "a clean pass from A to B is reported once")
	assert_eq(ball.clean_passes, 1, "the pass counter rises")
	assert_eq(ball.last_pass_from, 0, "the passer is remembered")
	assert_eq(ball.grow_level, 1, "a pass between two players grows the ball one tier")
	ball.drop_pass()
	assert_eq(ball.clean_passes, 0, "a ball that rests or is dropped resets the clean pass chain")
	assert_eq(ball.clean_pass_from, -1, "no live pass remains after a drop")
	var resting := _make_ball(null, _room_grid())
	resting.reset_at(Vector2(80.0, 56.0))
	var rest_made: Array = []
	resting.pass_made.connect(func(_from_slot: int, _to_slot: int, _position: Vector2) -> void: rest_made.append(true))
	assert_true(resting.try_kick(Vector2(300.0, 0.0), 0, 0.01))
	resting.drop_pass()
	assert_true(resting.try_body_bounce(Vector2(70.0, 56.0), Vector2.ZERO, 1, 30.0, 1.0, 0.5, 0.01), "player B touches the ball after it came to rest")
	assert_eq(rest_made.size(), 0, "a ball that came to rest is no pass")
	assert_eq(resting.clean_passes, 0)
	assert_eq(resting.grow_level, 0, "a resting ball never grows from a late touch")
	var grown := _make_ball(null, _room_grid())
	grown.reset_at(Vector2(80.0, 56.0))
	var grown_flight := grown._flight
	for index in 12:
		grown_flight.register_pass()
	assert_eq(grown.grow_level, grown.max_grow_level(), "growth stops at the largest of the five size tiers")
	var untouched_ball := grown
	flight = grown_flight
	ball = untouched_ball
	var max_level := ball.max_grow_level()
	flight.tick_free(ball.tune.shrink_grace * 0.5)
	assert_eq(ball.grow_level, max_level, "a free ball keeps its size during the shrink grace time")
	flight.tick_free(ball.tune.shrink_grace + ball.tune.shrink_interval * float(max_level) + 0.01)
	assert_eq(ball.grow_level, 0, "an untouched ball shrinks back to its starting size")


func test_grown_ball_kicks_and_bounces_harder() -> void:
	var fresh := _make_ball(null, _room_grid())
	fresh.reset_at(Vector2(80.0, 56.0))
	assert_true(fresh.try_kick(Vector2(400.0, 0.0), 0, 0.1))
	var grown := _make_ball(null, _room_grid())
	grown.reset_at(Vector2(80.0, 56.0))
	grown.set_grow_level(grown.max_grow_level())
	assert_true(grown.try_kick(Vector2(400.0, 0.0), 0, 0.1))
	var expected := 400.0 * (1.0 + grown.tune.launch_bonus_per_level * float(grown.max_grow_level())) * grown.spec.kick_scale
	assert_almost(grown.velocity.x, expected, 0.5, "a grown ball kicks harder than a fresh one")
	assert_true(grown.velocity.x > fresh.velocity.x)
	var body_fresh := _make_ball(null, _room_grid())
	body_fresh.reset_at(Vector2(80.0, 56.0))
	assert_true(body_fresh.try_body_bounce(Vector2(80.0, 56.0), Vector2(240.0, 0.0), 0, 20.0, 115.0, 0.95, 0.25))
	var body_grown := _make_ball(null, _room_grid())
	body_grown.reset_at(Vector2(80.0, 56.0))
	body_grown.set_grow_level(body_grown.max_grow_level())
	assert_true(body_grown.try_body_bounce(Vector2(80.0, 56.0), Vector2(240.0, 0.0), 0, 20.0, 115.0, 0.95, 0.25))
	assert_true(body_grown.velocity.length() > body_fresh.velocity.length(), "a grown ball bounces harder off the body")


func test_fresh_throw_hunts_curve_and_slides_past_a_corner() -> void:
	var spec := ArenaSpec.new()
	spec.columns = 10
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray([
		"##########", "#........#", "#.....#..#", "#........#", "#........#", "##########",
	])
	var grid := ArenaGrid.from_spec(spec)
	var ball := _make_ball(null, grid)
	ball.reset_at(Vector2(80.0, 70.0))
	var target := ball.global_position + Vector2(160.0, 50.0)
	ball._flight.on_release(1.0, [target] as Array[Vector2])
	assert_true(ball._flight.hunt_left > 0.0, "a throw opens the hunt window")
	ball.velocity = Vector2(300.0, 0.0)
	ball._flight.hunt_velocity(0.05)
	assert_true(ball.velocity.y > 2.0, "the hunting curve bends the throw toward the target (vy=%.2f)" % ball.velocity.y)
	assert_true(ball.velocity.x > 250.0, "the curve stays gentle and keeps most of its speed")
	# Corner slide: the ball clips the lower-left corner of the block at
	# cell (6,2) (px 192..224 x 64..96) on a steep upward-right path and is
	# nudged around the corner instead of bouncing back.
	ball.velocity = Vector2(120.0, -120.0)
	ball.global_position = Vector2(190.0, 70.0)
	var kept := ball.velocity
	var slid := ball._flight.try_corner_slide(ball.global_position, kept)
	assert_true(slid, "the corner assist slides a freshly thrown ball past the clipped edge")
	assert_true(ball.global_position.y < 60.0, "the slide moved the ball clear of the corner (y=%.1f)" % ball.global_position.y)
	assert_almost(ball.global_position.x, 190.0, 0.01, "the slide only moves along the sliding axis")
	assert_true(ball.velocity == kept, "the slide keeps the throw velocity")
	ball._flight.clear_shot()
	assert_false(ball._flight.try_corner_slide(Vector2(190.0, 70.0), kept), "corner assist is only open shortly after a throw")


func test_player_stacks_three_balls_and_throws_the_front_one() -> void:
	var profile := TuningStore.load_default()
	var grid := _room_grid()
	var player := Player.new()
	track(player)
	player.setup(0, profile.player, profile.ball)
	player.bind_arena(grid)
	player.reset_for_round(Vector2(100.0, 100.0))
	var balls: Array[Ball] = []
	for index in 4:
		var ball := _make_ball(BallSpec.new(), grid)
		ball.reset_at(Vector2(100.0, 100.0))
		balls.append(ball)
	player.set_balls(balls)
	assert_true(player.take_ball(balls[0]), "first ball is caught")
	assert_true(player.take_ball(balls[1]), "second ball is caught")
	assert_true(player.take_ball(balls[2]), "third ball is caught")
	assert_eq(player.held_count(), 3, "a player can hold three balls")
	assert_true(player.get_held_ball() == balls[2], "the newest ball is the one that will be thrown")
	assert_true(balls[2].anchor_node() == player.hold_anchor_for(0), "newest ball sits on the front anchor")
	assert_true(balls[1].anchor_node() == player.hold_anchor_for(1), "second ball stacks behind")
	assert_true(balls[0].anchor_node() == player.hold_anchor_for(2), "oldest ball sits at the back")
	assert_false(player.take_ball(balls[3]), "hands are full at three balls")
	player._ball_play.throw_held()
	assert_true(balls[2].is_free(), "the front (newest) ball is thrown")
	assert_eq(player.held_count(), 2, "two balls stay in hand after the throw")
	assert_true(player.get_held_ball() == balls[1], "the next newest ball becomes the front ball")
	assert_true(balls[1].anchor_node() == player.hold_anchor_for(0), "the remaining stack re-seats on the front anchor")
	assert_true(balls[0].anchor_node() == player.hold_anchor_for(1))


func test_sticky_ball_glues_to_a_surface_and_soft_balls_do_not_bounce() -> void:
	var sticky_spec := BallSpec.new()
	sticky_spec.behavior = &"sticky"
	sticky_spec.restitution_scale = 0.0
	var sticky := _make_ball(sticky_spec, _room_grid())
	assert_true(sticky.behavior is StickyBallBehavior, "the spec picks the sticky behavior")
	sticky.reset_at(Vector2(80.0, 50.0))
	sticky.velocity = Vector2(0.0, 320.0)
	for _frame in 30:
		sticky._physics_process(1.0 / 60.0)
	assert_true(sticky.is_stuck(), "a sticky ball glues to the first surface it hits")
	var glued_at := sticky.global_position
	for _frame in 20:
		sticky._physics_process(1.0 / 60.0)
	assert_almost(sticky.global_position.y, glued_at.y, 0.01, "a stuck ball ignores gravity and stays put")
	assert_almost(sticky.velocity.y, 0.0, 0.01, "a stuck ball has no velocity")
	var anchor := Node2D.new()
	track(anchor)
	assert_true(sticky.try_attach(anchor, 0), "a stuck ball can still be grabbed")
	assert_false(sticky.is_stuck(), "grabbing clears the sticky state")
	assert_true(sticky.try_release(anchor, Vector2(260.0, 0.0), 0, 0.2), "a stuck ball can be thrown again")
	assert_false(sticky.is_stuck(), "a fresh throw starts unstuck")
	var soft_spec := BallSpec.new()
	soft_spec.restitution_scale = 0.1
	var soft := _make_ball(soft_spec, _room_grid())
	var bouncy_spec := BallSpec.new()
	bouncy_spec.restitution_scale = 1.1
	var bouncy := _make_ball(bouncy_spec, _room_grid())
	soft.reset_at(Vector2(80.0, 50.0))
	bouncy.reset_at(Vector2(80.0, 50.0))
	soft.velocity = Vector2(0.0, 320.0)
	bouncy.velocity = Vector2(0.0, 320.0)
	var soft_low := 0.0
	var bouncy_low := 0.0
	for frame in 60:
		soft._physics_process(1.0 / 60.0)
		bouncy._physics_process(1.0 / 60.0)
		if frame >= 8:
			soft_low = minf(soft_low, soft.global_position.y) if soft_low > 0.0 else soft.global_position.y
			bouncy_low = minf(bouncy_low, bouncy.global_position.y) if bouncy_low > 0.0 else bouncy.global_position.y
	assert_false(soft.is_stuck(), "a soft ball is not sticky")
	assert_true(soft_low > 60.0, "a soft ball thuds down instead of bouncing back up (top %.1f)" % soft_low)
	assert_true(bouncy_low < soft_low - 10.0, "a bouncy ball rebounds clearly higher than a soft one (%.1f vs %.1f)" % [bouncy_low, soft_low])
