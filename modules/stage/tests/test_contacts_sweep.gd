extends TestKit
## Contact sweep: every overlap between a player and a monster is either a
## clean top stomp or a hazard hit, never neither, and a side contact never
## stomps. Slime runs over a full offset grid (with and without a ball, falling
## and at rest); all four monsters cover the key contact cases.

const TS := 32
const ENEMY_NAMES := ["slime", "shellback", "spitter", "bat"]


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
	return spec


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


func _ball_spec(name: String) -> BallSpec:
	return load("res://modules/balls/specs/%s.tres" % name) as BallSpec


func _enemy_spec(name: String) -> EnemySpec:
	return load("res://modules/enemies/specs/%s.tres" % name) as EnemySpec


func test_slime_contact_sweep_is_stomp_or_hurt_never_neither() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_for_players([_ball_spec("match-ball")])
	var slime := _enemy_spec("slime")
	var player := stage.players[0] as Player
	var ball := stage.balls[0] as Ball
	player.reset_for_round(Vector2(150.0, 100.0))
	assert_true(player.take_ball(ball), "the test player holds a ball")
	var ledger := LivesLedger.new()
	ledger.configure(3, 3)
	ledger.add_player(0)
	var half := player.half_extents()
	var enemy_half := slime.body_size * 0.5
	var anchor := Vector2(200.0, 140.0)
	var enemy := stage.spawn_enemy(slime, anchor)
	enemy.set_physics_process(false)
	var stomp_count := 0
	var hit_count := 0
	for holding_pass in 2:
		var holding := holding_pass == 0
		if not holding:
			player.drop_held_ball()
		for dx in range(-34, 35, 2):
			for dy in range(-38, 31, 2):
				for falling: bool in [false, true]:
					player.global_position = anchor + Vector2(float(dx), float(dy))
					player.velocity = Vector2(0.0, 300.0 if falling else 0.0)
					player.dash_invulnerable_left = 0.0
					player.invulnerable_left = 0.0
					var stomped := stage.resolve_stomps()
					var hits := ThreatSweep.find_hits(stage, ledger, stage.players)
					var touching := absf(dx) < enemy_half.x + half.x + 2.0 and absf(dy) < enemy_half.y + half.y + 2.0
					var side := absf(dx) > enemy_half.x + half.x - stage.profile.player.stomp_min_x_overlap
					var label := "dx=%d dy=%d falling=%s holding=%s" % [dx, dy, str(falling), str(holding)]
					if stomped > 0:
						stomp_count += 1
						assert_eq(stomped, 1, "one stomp per tick (%s)" % label)
						assert_true(falling and holding, "only a falling player holding a ball stomps (%s)" % label)
						assert_false(side, "a side contact never stomps (%s)" % label)
						assert_true(hits.is_empty(), "a stomped monster leaves no hit (%s)" % label)
						enemy = stage.spawn_enemy(slime, anchor)
						enemy.set_physics_process(false)
					elif touching:
						hit_count += 1
						assert_eq(hits.size(), 1, "touching without a stomp always hurts (%s)" % label)
					else:
						assert_true(hits.is_empty(), "no contact, no hit (%s)" % label)
	assert_true(stomp_count > 20, "the sweep found real stomps (%d)" % stomp_count)
	assert_true(hit_count > 100, "the sweep found real hits (%d)" % hit_count)


func test_contact_rules_hold_for_every_monster() -> void:
	for enemy_name: String in ENEMY_NAMES:
		var stage := _make_stage()
		stage.set_arena(_test_arena())
		stage.input_hub.debug_join(&"kb-left")
		stage.reset_balls_for_players([_ball_spec("match-ball")])
		var enemy_spec := _enemy_spec(enemy_name)
		var player := stage.players[0] as Player
		var ball := stage.balls[0] as Ball
		player.reset_for_round(Vector2(150.0, 100.0))
		assert_true(player.take_ball(ball), "%s: the player holds a ball" % enemy_name)
		var ledger := LivesLedger.new()
		ledger.configure(3, 3)
		ledger.add_player(0)
		var half := player.half_extents()
		var eh := enemy_spec.body_size * 0.5
		var at := Vector2(200.0, 132.0)
		var enemy := stage.spawn_enemy(enemy_spec, at)
		enemy.set_physics_process(false)
		# 1. Resting side touch: never a stomp; hurts exactly when contact hurts.
		player.global_position = at + Vector2(eh.x + half.x - 3.0, 0.0)
		player.velocity = Vector2.ZERO
		assert_eq(stage.resolve_stomps(), 0, "%s: a resting side touch is not a stomp" % enemy_name)
		assert_true(enemy.active, "%s: a resting side touch leaves the monster alive" % enemy_name)
		var hits := ThreatSweep.find_hits(stage, ledger, stage.players)
		assert_eq(hits.size() == 1, enemy_spec.contact_hurts, "%s: side touch hurt matches contact_hurts" % enemy_name)
		# 2. Falling onto the flank while holding the ball: never a stomp.
		player.global_position = at + Vector2(eh.x + half.x - 3.0, -eh.y * 0.5)
		player.velocity = Vector2(0.0, 300.0)
		assert_eq(stage.resolve_stomps(), 0, "%s: a falling flank touch is not a stomp" % enemy_name)
		assert_true(enemy.active, "%s: the flank touch leaves the monster alive" % enemy_name)
		hits = ThreatSweep.find_hits(stage, ledger, stage.players)
		assert_eq(hits.size() == 1, enemy_spec.contact_hurts, "%s: flank hurt matches contact_hurts" % enemy_name)
		# 3. Clean landing on the head with a ball: a stomp, and no hit behind it.
		player.global_position = at + Vector2(0.0, -eh.y - half.y + 2.0)
		player.velocity = Vector2(0.0, 300.0)
		player.dash_invulnerable_left = 0.0
		player.invulnerable_left = 0.0
		assert_eq(stage.resolve_stomps(), 1, "%s: landing on the head with a ball stomps" % enemy_name)
		assert_false(enemy.active, "%s: the stomp defeats the monster" % enemy_name)
		assert_true(ThreatSweep.find_hits(stage, ledger, stage.players).is_empty(), "%s: the stomp leaves no hit" % enemy_name)
		# 4. The same landing without a ball: no stomp, ordinary contact.
		var other := stage.spawn_enemy(enemy_spec, at)
		other.set_physics_process(false)
		player.drop_held_ball()
		player.global_position = at + Vector2(0.0, -eh.y - half.y + 2.0)
		player.velocity = Vector2(0.0, 300.0)
		player.dash_invulnerable_left = 0.0
		player.invulnerable_left = 0.0
		assert_eq(stage.resolve_stomps(), 0, "%s: landing without a ball is not a stomp" % enemy_name)
		assert_true(other.active, "%s: the monster survives a landing without a ball" % enemy_name)
		hits = ThreatSweep.find_hits(stage, ledger, stage.players)
		assert_eq(hits.size() == 1, enemy_spec.contact_hurts, "%s: top touch without a ball matches contact_hurts" % enemy_name)
