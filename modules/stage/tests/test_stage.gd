extends TestKit
## Shared GameStage: joining, ball loadouts, goal boons, contacts and timers.

const TS := 32

var _spawned_balls: int = 0
var _boons: Array[int] = []
var _defeats: int = 0


func _test_arena() -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.columns = 10
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray([
		"##########", "#........#", "#........#", "#........#", "#........#", "##########",
	])
	spec.player_spawns = [Vector2(96.0, 140.0), Vector2(160.0, 140.0)]
	spec.ball_spawns = [Vector2(112.0, 140.0), Vector2(144.0, 140.0), Vector2(176.0, 140.0)]
	spec.enemy_spawns = [Vector2(256.0, 140.0)]
	spec.target_spots = [Vector2(160.0, 100.0), Vector2(240.0, 100.0)]
	return spec


func _spec(name: String) -> BallSpec:
	return load("res://giveandgo-engine/modules/balls/specs/%s.tres" % name) as BallSpec


func _make_stage() -> GameStage:
	var profile := TuningStore.load_default()
	profile.round_tune.random_seed = 99
	profile.feedback.enemy_hitstop = 0.0
	profile.feedback.goal_hitstop = 0.0
	profile.feedback.player_hitstop = 0.0
	profile.feedback.target_hitstop = 0.0
	var stage := GameStage.new()
	track(stage)
	stage.setup(profile, InputCatalog.load_default())
	return stage


func test_join_spawns_player_and_loadout_creates_balls() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	assert_true(stage.has_arena())
	assert_eq(stage.input_hub.debug_join(&"kb-left"), 0)
	assert_true(stage.players.has(0), "joining through the hub spawns a player")
	assert_eq(stage.input_hub.debug_join(&"kb-right"), 1)
	assert_eq(stage.players.size(), 2)
	var match_ball := _spec("match-ball")
	stage.ball_spawned.connect(func(_ball: Ball) -> void:
		_spawned_balls += 1)
	stage.reset_balls_to_loadout([match_ball])
	assert_eq(stage.balls.size(), 1)
	assert_eq(_spawned_balls, 1, "creating a missing ball emits ball_spawned")
	stage.reset_balls_to_loadout([match_ball, match_ball])
	assert_eq(stage.balls.size(), 2)
	assert_eq(_spawned_balls, 2)
	stage.reset_balls_to_loadout([match_ball])
	assert_eq(stage.balls.size(), 1, "extra balls are removed when the loadout shrinks")
	var extra := stage.spawn_extra_ball(match_ball)
	assert_true(extra != null, "extra ball boon adds a ball")
	assert_eq(stage.balls.size(), 2)
	assert_true(stage.debug_lines().size() >= 3, "debug lines list balls, players and counts")
	stage.input_hub.leave_slot(0)
	assert_eq(stage.players.size(), 1, "leaving removes one player")
	assert_true(stage.players.has(0), "the higher seat slides down to fill the gap")
	assert_eq((stage.players[0] as Player).slot, 0, "the moved player answers to the new slot")
	stage.input_hub.leave_slot(0)
	assert_eq(stage.players.size(), 0)


func test_timed_spikes_cycle_between_floor_and_hazard() -> void:
	var spec := _test_arena()
	spec.solid_rows = PackedStringArray(["##########", "#........#", "#........#", "#........#", "#........#", "###TT#####"])
	spec.timed_spike_period = 4.0
	spec.timed_spike_on_time = 2.0
	var grid := ArenaGrid.from_spec(spec)
	assert_true(grid.is_timed(3, 5), "T cells are timed spikes")
	assert_false(grid.is_timed(2, 5), "plain floor is not timed")
	grid.time = 2.5
	assert_eq(grid.cell_kind(3, 5), TileKind.Kind.SOLID, "a resting timed spike is safe floor")
	assert_true(grid.is_solid(3, 5), "a resting timed spike is solid")
	grid.time = 0.5
	assert_eq(grid.cell_kind(3, 5), TileKind.Kind.SPIKE, "the timed spike is deadly while extended")
	assert_eq(grid.cell_kind(4, 5), TileKind.Kind.SPIKE, "every timed spike fires in sync")
	assert_false(grid.is_solid(3, 5), "an extended timed spike is a hazard, not a wall")
	grid.time = 3.7
	assert_eq(grid.cell_kind(3, 5), TileKind.Kind.SOLID, "it retracts again after its on time")
	assert_true(grid.timed_warning(3, 5), "a retracted spike glows just before it pops out")
	grid.time = 1.0
	assert_false(grid.timed_warning(3, 5), "no warning while it is extended")
	var before := grid.time
	grid.advance(0.25)
	assert_almost(grid.time, before + 0.25, 0.001)
	var stage := _make_stage()
	stage.set_arena(spec)
	assert_true(stage.arena_view != null, "the stage builds the arena view")
	assert_true(stage.grid.is_timed(3, 5), "the stage grid keeps the timed cells")


func test_goal_gates_grant_speed_shield_and_extra_ball() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_to_loadout([_spec("match-ball")])
	var goal_pos := Vector2(200.0, 140.0)
	var placements: Array[GoalPlacement] = []
	for path: String in ["speed-gate", "ward-gate", "ball-gate"]:
		var placement := GoalPlacement.new()
		placement.spec = load("res://giveandgo-engine/modules/goals/specs/%s.tres" % path) as GoalSpec
		placement.position = goal_pos
		placement.from_wave = 2
		placements.append(placement)
	stage.set_goal_placements(placements)
	stage.set_goal_wave(1)
	assert_eq(stage.goals.size(), 3)
	for goal in stage.goals:
		assert_false(goal.enabled, "gates stay off before their wave")
	stage.set_goal_wave(2)
	for goal in stage.goals:
		assert_true(goal.enabled, "gates turn on from their wave")
	stage.boon_granted.connect(func(boon: int, _spec_ref: GoalSpec, _position: Vector2) -> void:
		_boons.append(boon))
	var ball := stage.balls[0]
	ball.reset_at(goal_pos)
	await wait_physics(2)
	assert_true(_boons.has(GoalSpec.Boon.SPEED), "speed gate granted a speed boon")
	assert_true(_boons.has(GoalSpec.Boon.SHIELD), "ward gate granted a shield boon")
	assert_true(_boons.has(GoalSpec.Boon.EXTRA_BALL), "ball gate granted an extra ball")
	var player := stage.players[0] as Player
	assert_true(player.boost_left > 0.0, "speed boon boosted the player")
	assert_true(player.shield >= 1, "shield boon gave a shield charge")
	assert_eq(stage.balls.size(), 2, "extra ball boon spawned a second ball")


func test_fast_ball_splats_enemy_and_emits_defeated() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_to_loadout([_spec("match-ball")])
	stage.enemy_defeated.connect(func(_enemy: Enemy, _slot: int, _position: Vector2) -> void:
		_defeats += 1)
	var slime := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var enemy := stage.spawn_enemy(slime, _test_arena().enemy_spawn_for(0))
	assert_true(enemy != null and enemy.active)
	assert_eq(stage.active_enemy_count(), 1)
	var ball := stage.balls[0]
	ball.reset_at(enemy.global_position)
	ball.velocity = Vector2(700.0, 0.0)
	ball.last_touch_slot = 1
	await wait_physics(2)
	assert_eq(_defeats, 1, "stage emitted enemy_defeated")
	assert_eq(stage.active_enemy_count(), 0, "dead enemy leaves the active list")
	assert_false(enemy.active)


func test_enemy_shot_is_destroyed_by_a_ball() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_to_loadout([_spec("match-ball")])
	var ball := stage.balls[0]
	ball.reset_at(Vector2(180.0, 100.0))
	var shot := EnemyShot.new()
	stage.world.add_child(shot)
	shot.launch(stage.grid, ball.global_position, Vector2.RIGHT, 200.0, 9.0, 2.0, Color.WHITE)
	stage.shots.append(shot)
	ball.velocity = Vector2(300.0, 0.0)
	await wait_physics(2)
	assert_true(stage.shots.is_empty(), "ball contact removes the enemy shot")
	assert_false(is_instance_valid(shot), "destroyed shot is freed")


func test_pending_timers_and_seeded_rng() -> void:
	var stage := _make_stage()
	var calls: Array[String] = []
	stage.schedule(0.1, func() -> void:
		calls.append("late"))
	stage.schedule(0.04, func() -> void:
		calls.append("early"))
	assert_eq(stage.pending_count(), 2)
	stage.tick_pending(0.05)
	assert_eq(calls, ["early"], "only timers whose delay elapsed fire")
	stage.tick_pending(0.06)
	assert_eq(calls, ["early", "late"])
	stage.schedule(1.0, func() -> void:
		calls.append("never"))
	stage.clear_pending()
	assert_eq(stage.pending_count(), 0)
	stage.tick_pending(2.0)
	assert_eq(calls.size(), 2, "cleared timers never fire")
	stage.seed_rng(42)
	var first := [stage.rng.randi(), stage.rng.randi()]
	stage.seed_rng(42)
	var second := [stage.rng.randi(), stage.rng.randi()]
	assert_eq(first, second, "seed_rng is deterministic")


func test_apply_profile_updates_players_and_balls() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_to_loadout([_spec("match-ball")])
	var new_profile := TuningStore.load_default()
	new_profile.ensure_valid()
	new_profile.player.max_speed = 275.0
	stage.apply_profile(new_profile)
	assert_eq(stage.profile, new_profile)
	var player := stage.players[0] as Player
	assert_eq(player.tune, new_profile.player)
	assert_almost(player.tune.max_speed, 275.0)
	assert_eq(stage.balls[0].tune, new_profile.ball)


func test_scoreboard_plaque_reads_and_formats_score() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	assert_true(stage.scoreboard == null, "no plaque is placed by default")
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_to_loadout([_spec("match-ball")])
	var accent := Color(1.0, 0.8, 0.4, 1.0)
	stage.set_scoreboard(Vector2i(4, 2), accent)
	assert_true(stage.scoreboard != null and is_instance_valid(stage.scoreboard), "a plaque is placed on a valid cell")
	var plaque := stage.scoreboard
	if plaque == null:
		return
	assert_eq(plaque.position, Vector2(4 * TS + 16.0, 2 * TS + 16.0), "the plaque sits at its cell centre")
	assert_eq(plaque.get_parent(), stage.world)
	assert_eq(plaque.score_text(), "0")
	assert_eq(plaque.accent_color(), accent)
	stage.set_score(1234)
	assert_eq(plaque.score_text(), "1234", "the score is written on the plaque")
	stage.set_scoreboard(Vector2i(-1, -1))
	assert_true(stage.scoreboard == null, "a negative cell removes the plaque")
	stage.set_scoreboard(Vector2i(4, 2), accent)
	assert_true(stage.scoreboard != null)
	stage.set_arena(_test_arena())
	assert_true(stage.scoreboard == null, "a new arena clears the old plaque")


func test_one_ball_per_joined_player() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.reset_balls_for_players([_spec("match-ball")])
	assert_eq(stage.balls.size(), 1, "a solo player gets one ball")
	stage.input_hub.debug_join(&"kb-left")
	stage.input_hub.debug_join(&"kb-right")
	stage.reset_balls_for_players([_spec("match-ball")])
	assert_eq(stage.balls.size(), 2, "two players get two balls")
	stage.ensure_ball_per_player([_spec("match-ball")])
	assert_eq(stage.balls.size(), 2, "sync does not add a ball nobody needs")
	stage.spawn_player(2)
	stage.ensure_ball_per_player([_spec("match-ball")])
	assert_eq(stage.balls.size(), 3, "a third player joining gets their own ball")
	stage.reset_balls_for_players([_spec("match-ball"), _spec("heavy-ball")])
	assert_eq(stage.balls.size(), 3, "loadout is cycled across the seats")
	assert_eq(stage.balls[0].spec.id, &"match-ball")
	assert_eq(stage.balls[1].spec.id, &"heavy-ball")


func test_stomp_needs_a_held_ball_and_keeps_it() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_for_players([_spec("match-ball")])
	var slime_spec := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var enemy := stage.spawn_enemy(slime_spec, Vector2(200.0, 140.0))
	var player := stage.players[0] as Player
	var ball := stage.balls[0]
	player.reset_for_round(Vector2(200.0, 115.0))
	player.velocity = Vector2(0.0, 0.0)
	assert_eq(stage.resolve_stomps(), 0, "a resting player does not stomp")
	assert_true(enemy.active)
	# Falling on a monster without a ball does nothing.
	player.velocity = Vector2(0.0, 300.0)
	assert_eq(stage.resolve_stomps(), 0, "a falling player without a ball cannot stomp")
	assert_true(enemy.active, "the monster survives a stomp without a held ball")
	assert_almost(player.velocity.y, 300.0, 0.01, "the player is not bounced without a held ball")
	# Holding a ball: the stomp defeats the monster, bounces the player and
	# the ball stays in the player's hands (never dropped, never slammed).
	ball.reset_at(Vector2(170.0, 143.0))
	assert_true(player.take_ball(ball), "the test player takes a ball")
	assert_true(player.is_holding())
	player.velocity = Vector2(0.0, 300.0)
	assert_eq(stage.resolve_stomps(), 1, "a falling player holding a ball stomps the monster")
	assert_false(enemy.active, "the stomped monster is defeated")
	assert_true(player.is_holding(), "stomping keeps the held ball")
	assert_eq(player.get_held_ball(), ball, "the same ball is still held")
	assert_false(ball.is_free(), "the held ball is not dropped or slammed")
	assert_true(player.velocity.y < -100.0, "the player bounces off the monster")
	assert_true(player.dash_invulnerable_left > 0.0, "the stomp gives a short grace")
	assert_true(player.did_stomp, "the stomp is recorded for the tutorial")


func test_enemy_touch_hurts_unless_it_is_a_clean_top_stomp() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_for_players([_spec("match-ball")])
	var slime_spec := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var player := stage.players[0] as Player
	var ball := stage.balls[0] as Ball
	player.reset_for_round(Vector2(150.0, 100.0))
	assert_true(player.take_ball(ball), "the test player holds a ball")
	var ledger := LivesLedger.new()
	ledger.configure(3, 3)
	ledger.add_player(0)
	var enemy := stage.spawn_enemy(slime_spec, Vector2(200.0, 140.0))
	enemy.set_physics_process(false)
	# 1. Resting touch from the side: hurts, never stomps.
	var hurt := player.hurt_half_extents()
	player.global_position = Vector2(200.0 - 17.0 - hurt.x - 1.0, 140.0)
	player.velocity = Vector2.ZERO
	assert_eq(stage.resolve_stomps(), 0, "a resting side touch is not a stomp")
	assert_true(enemy.active, "a resting side touch does not defeat the monster")
	var hits := ThreatSweep.find_hits(stage, ledger, stage.players)
	assert_eq(hits.size(), 1, "touching a monster from the side is a threat")
	if hits.size() == 1:
		assert_eq(hits[0].kind, "enemy", "the hit is monster contact")
	# 2. Falling onto the monster's flank while holding a ball: still hurts, no stomp.
	player.velocity = Vector2(0.0, 300.0)
	player.global_position = Vector2(200.0 + 17.0 + hurt.x, 140.0 - 4.0)
	assert_eq(stage.resolve_stomps(), 0, "a falling side hit is not a stomp")
	assert_true(enemy.active, "a falling side hit does not defeat the monster")
	assert_eq(ThreatSweep.find_hits(stage, ledger, stage.players).size(), 1, "a falling side touch still hurts the player")
	# Contact slack: boxes 1.5 px apart still count as touching.
	player.global_position = Vector2(200.0 + 17.0 + hurt.x + 1.5, 140.0)
	assert_eq(ThreatSweep.find_hits(stage, ledger, stage.players).size(), 1, "a 1.5 px gap still counts as touching")
	# 3. A clean landing on the monster's head with a ball: stomp kills it, no hit.
	player.global_position = Vector2(200.0, 140.0 - 14.0 - player.half_extents().y + 3.0)
	player.velocity = Vector2(0.0, 300.0)
	assert_eq(stage.resolve_stomps(), 1, "feet on the head with a held ball is a stomp")
	assert_false(enemy.active, "the clean stomp defeats the monster")
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "a stomp leaves no monster threat behind")
	player.dash_invulnerable_left = 0.0  # the stomp bounce grants a short grace; let it run out
	# 4. A 1 px corner graze on the head: forgiving stomping still counts as on top.
	var other := stage.spawn_enemy(slime_spec, Vector2(200.0, 140.0))
	other.set_physics_process(false)
	player.global_position = Vector2(200.0 + 17.0 + player.half_extents().x - 1.0, 140.0 - 14.0 - player.half_extents().y + 2.0)
	player.velocity = Vector2(0.0, 300.0)
	assert_eq(stage.resolve_stomps(), 1, "a 1 px corner graze on the head still stomps")
	assert_false(other.active, "the grazed monster is defeated")
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "a forgiving stomp leaves no threat behind")
	player.dash_invulnerable_left = 0.0
	# 5. Same resting side touch without a ball still hurts: holding a ball is not a shield.
	var third := stage.spawn_enemy(slime_spec, Vector2(200.0, 140.0))
	third.set_physics_process(false)
	player.drop_held_ball()
	player.global_position = Vector2(200.0 - 17.0 - hurt.x - 1.0, 140.0)
	player.velocity = Vector2.ZERO
	assert_eq(ThreatSweep.find_hits(stage, ledger, stage.players).size(), 1, "touching a monster without a ball hurts too")


func test_standing_in_or_on_top_of_spikes_always_hurts() -> void:
	# Flat walking row (row 4) with a spike hole at col 3, a timed spike at col
	# 4 and solid ground below (row 5). Floor top = 128.
	var spec := ArenaSpec.new()
	spec.columns = 8
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["########", "#......#", "#......#", "#......#", "###^T###", "########"])
	spec.player_spawns = [Vector2(80.0, 100.0)]
	spec.ball_spawns = [Vector2(80.0, 100.0)]
	spec.enemy_spawns = [Vector2(240.0, 100.0)]
	spec.timed_spike_period = 4.0
	spec.timed_spike_on_time = 2.0
	var stage := _make_stage()
	stage.set_arena(spec)
	stage.input_hub.debug_join(&"kb-left")
	var player := stage.players[0] as Player
	var ledger := LivesLedger.new()
	ledger.configure(3, 3)
	ledger.add_player(0)
	var grid := stage.grid
	var half := player.half_extents()
	var floor_y := 128.0
	# Safe floor tile left of the spikes.
	player.global_position = Vector2(80.0, floor_y - half.y)
	assert_false(ThreatSweep.touches_spikes(grid, player.global_position, half), "standing on plain floor beside spikes is safe")
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "no hit on plain floor")
	# Body leaning over the spike column at floor height: hurts.
	player.global_position = Vector2(96.0 - half.x + 6.0, floor_y - half.y)
	assert_eq(ThreatSweep.find_hits(stage, ledger, stage.players).size(), 1, "a body leaning into the spikes hurts")
	# Fallen into the spike hole, resting on the ground inside the spike cell: hurts.
	player.global_position = Vector2(3 * TS + 16.0, 160.0 - half.y)
	assert_eq(ThreatSweep.find_hits(stage, ledger, stage.players).size(), 1, "standing inside a spike tile hurts")
	# Standing exactly on top of an extended timed spike (feet on the tile top): hurts.
	grid.time = 1.0
	assert_eq(grid.cell_kind(4, 4), TileKind.Kind.SPIKE, "the timed spike is extended")
	player.global_position = Vector2(4 * TS + 16.0, floor_y - half.y)
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).size() == 1, "standing on top of an extended timed spike hurts")
	# The same tile retracted is safe floor.
	grid.time = 2.5
	assert_false(ThreatSweep.touches_spikes(grid, player.global_position, half), "a retracted timed spike is safe floor")
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "no hit while the timed spike rests")
	# Invulnerability protects briefly; the hit lands as soon as it ends.
	grid.time = 1.0
	player.start_invulnerability(0.1)
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "invulnerability protects briefly")
	player.invulnerable_left = 0.0
	assert_eq(ThreatSweep.find_hits(stage, ledger, stage.players).size(), 1, "the hit lands once invulnerability ends")


func test_spike_sides_block_like_a_wall_and_near_misses_are_safe() -> void:
	var spec := ArenaSpec.new()
	spec.columns = 8; spec.rows = 6; spec.tile_size = TS
	spec.wrap_horizontal = false; spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["########", "#......#", "#......#", "#......#", "##.^####", "########"])
	spec.player_spawns = [Vector2(80.0, 100.0)]; spec.ball_spawns = [Vector2(80.0, 100.0)]
	spec.enemy_spawns = [Vector2(240.0, 100.0)]
	var stage := _make_stage()
	stage.set_arena(spec)
	stage.input_hub.debug_join(&"kb-left")
	var player := stage.players[0] as Player
	var half := player.half_extents()
	var ledger := LivesLedger.new()
	ledger.configure(3, 3); ledger.add_player(0)
	# Fall straight into the one-tile pit (col 2) beside the spike column.
	player.global_position = Vector2(80.0, 100.0)
	for _frame in 30:
		player._physics_process(1.0 / 60.0)
	assert_almost(player.global_position.y, 146.0, 0.5, "the player lands in the pit beside the spikes")
	# Push right into the spike column: blocked like a wall, never hurt.
	player.intent.move_x = 1.0
	for _frame in 40:
		player._physics_process(1.0 / 60.0)
	player.intent.move_x = 0.0
	assert_true(player.global_position.x <= 96.0 - half.x + 0.5, "the side of a spike tile blocks the player like a wall (x=%.1f)" % player.global_position.x)
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "pushing into spikes from the side never hurts")
	# Body 3 px over the spike column, hurtbox (inset 4 px) still clear: safe.
	player.global_position = Vector2(96.0 - half.x + 3.0, 146.0)
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "a 3 px graze of the body box is a safe near miss")
	# Body 7 px in: the hurtbox overlaps the spikes and it hurts.
	player.global_position = Vector2(96.0 - half.x + 7.0, 146.0)
	assert_eq(ThreatSweep.find_hits(stage, ledger, stage.players).size(), 1, "a real spike overlap still hurts")
	# Monster near miss: body boxes overlap by 1 px, hurtboxes stay 3 px apart.
	var slime_spec := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var enemy_half := slime_spec.body_size * 0.5
	var hurt := player.hurt_half_extents()
	player.global_position = Vector2(200.0 - enemy_half.x - hurt.x - 3.0, 114.0)
	var enemy := stage.spawn_enemy(slime_spec, Vector2(200.0, 114.0))
	enemy.set_physics_process(false)
	assert_true(absf(player.global_position.x - 200.0) < enemy_half.x + half.x, "the bodies visually overlap")
	assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "a near miss that only touches the body box never hurts")


func test_staggered_monster_pushed_onto_spikes_is_defeated_for_the_nudger() -> void:
	var stage := _make_stage()
	var arena := _test_arena()
	arena.solid_rows[4] = "#......^.#"
	stage.set_arena(arena)
	var slime_spec := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var defeated: Array = []
	stage.enemy_defeated.connect(func(enemy: Enemy, slot: int, _pos: Vector2) -> void:
		defeated.append([enemy, slot]))
	var slime := stage.spawn_enemy(slime_spec, Vector2(160.0, 140.0))
	slime.apply_nudge(Vector2.RIGHT, 700.0, 0.0, 0.6, 2)
	for _frame in 90:
		await wait_physics(1)
		if not slime.active:
			break
	assert_false(slime.active, "a staggered monster that slides into spikes is defeated")
	assert_eq(slime.defeat_source, &"spikes", "the defeat is recorded as a spike kill")
	assert_eq(defeated.size(), 1, "the stage reports one defeat")
	assert_eq(int(defeated[0][1]), 2, "the shove is credited to the player who nudged it")


func test_a_staggered_monster_bumping_another_passes_the_shove_on() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	var slime_spec := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var hitter := stage.spawn_enemy(slime_spec, Vector2(96.0, 140.0))
	var other := stage.spawn_enemy(slime_spec, Vector2(122.0, 140.0))
	other.apply_nudge(Vector2.LEFT, 20.0, 0.0, 0.6, 0)
	hitter.apply_nudge(Vector2.RIGHT, 420.0, 0.0, 0.6, 3)
	await wait_physics(3)
	assert_true(hitter.active and other.active, "both monsters survive the bump test")
	assert_true(other.velocity.x > 80.0, "the bumped monster is shoved along to the right: %.1f" % other.velocity.x)
	assert_eq(other.last_nudge_slot, 3, "the chain keeps the original nudger's credit")


func test_aim_assist_targets_need_clear_sight_from_a_living_player() -> void:
	var stage := _make_stage()
	var arena := _test_arena()
	arena.solid_rows[4] = "#...#....#"
	stage.set_arena(arena)
	stage.input_hub.debug_join(&"kb-left")
	var slime_spec := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var hidden := stage.spawn_enemy(slime_spec, Vector2(256.0, 140.0))
	var open := stage.spawn_enemy(slime_spec, Vector2(64.0, 140.0))
	await wait_physics(2)
	assert_true(hidden.active and open.active, "both test monsters are active")
	assert_eq(stage.aim_targets.size(), 1, "the monster behind the wall is not an aim target")
	assert_true(stage.aim_targets[0].x < 128.0, "the monster in plain sight stays an aim target")
