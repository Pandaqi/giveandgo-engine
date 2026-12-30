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
	return load("res://giveandgo-engine/modules/balls/specs/%s.tres" % name) as BallSpec


func _enemy_spec(name: String) -> EnemySpec:
	return load("res://giveandgo-engine/modules/enemies/specs/%s.tres" % name) as EnemySpec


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
	var hurt := player.hurt_half_extents()
	var tune := stage.profile.player
	var bonus := stage.profile.enemy.hit_bonus
	var enemy_half := slime.body_size * 0.5
	var anchor := Vector2(200.0, 140.0)
	var enemy := stage.spawn_enemy(slime, anchor)
	enemy.set_physics_process(false)
	var stomp_x := half.x + enemy_half.x + bonus - tune.stomp_min_x_overlap
	var top_y := -enemy_half.y - half.y
	var stomp_count := 0
	var hit_count := 0
	for holding_pass in 2:
		var holding := holding_pass == 0
		if not holding:
			player.drop_held_ball()
		for dx in range(-40, 41, 2):
			for dy in range(-48, 33, 2):
				for falling: bool in [false, true]:
					player.global_position = anchor + Vector2(float(dx), float(dy))
					player.velocity = Vector2(0.0, 300.0 if falling else 0.0)
					player.dash_invulnerable_left = 0.0
					player.invulnerable_left = 0.0
					var stomped := stage.resolve_stomps()
					var hits := ThreatSweep.find_hits(stage, ledger, stage.players)
					# Hazards test the smaller hurt box; stomps use the full body
					# box plus the monster's hit bonus.
					var touching := absf(dx) < enemy_half.x + hurt.x + ThreatSweep.ENEMY_CONTACT_SLACK \
						and absf(dy) < enemy_half.y + hurt.y + ThreatSweep.ENEMY_CONTACT_SLACK
					var in_stomp := holding and falling and absf(dx) <= stomp_x \
						and float(dy) >= top_y - tune.stomp_feet_above and float(dy) <= top_y + tune.stomp_feet_below
					var label := "dx=%d dy=%d falling=%s holding=%s" % [dx, dy, str(falling), str(holding)]
					if in_stomp:
						stomp_count += 1
						assert_eq(stomped, 1, "a falling player holding a ball in the top band stomps (%s)" % label)
						assert_true(hits.is_empty(), "a stomped monster leaves no hit (%s)" % label)
						enemy = stage.spawn_enemy(slime, anchor)
						enemy.set_physics_process(false)
					else:
						assert_eq(stomped, 0, "no stomp outside the top band or without ball and fall (%s)" % label)
						if touching:
							hit_count += 1
							assert_eq(hits.size(), 1, "touching without a stomp always hurts (%s)" % label)
						else:
							assert_true(hits.is_empty(), "no contact, no hit (%s)" % label)
	assert_true(stomp_count > 200, "the sweep found real stomps (%d)" % stomp_count)
	assert_true(hit_count > 200, "the sweep found real hits (%d)" % hit_count)


func test_relative_velocity_kills_with_rising_ball_and_falling_monster() -> void:
	var stage := _make_stage()
	stage.set_arena(_test_arena())
	stage.input_hub.debug_join(&"kb-left")
	stage.reset_balls_for_players([_ball_spec("match-ball")])
	var player := stage.players[0] as Player
	var ball := stage.balls[0] as Ball
	player.reset_for_round(Vector2(96.0, 100.0))
	var slime := _enemy_spec("slime")
	# 1. Ball shot up into a resting slime: the ball moves at closing speed.
	var enemy := stage.spawn_enemy(slime, Vector2(200.0, 140.0))
	enemy.set_physics_process(false)
	enemy.previous_position = Vector2(200.0, 140.0)
	enemy.global_position = Vector2(200.0, 140.0)
	ball.reset_at(Vector2(200.0, 170.0))
	ball.velocity = Vector2(0.0, -460.0)
	ball.global_position = Vector2(200.0, 140.0)
	ball.last_touch_slot = 0
	stage._contacts.resolve_ball_enemy_contacts()
	assert_false(enemy.active, "a ball shot up into a resting slime splats it")
	assert_eq(enemy.defeat_source, &"ball", "the rising-ball kill is a ball defeat")
	# 2. Resting ball touched by a fast falling slime: the slime moves fast.
	var second := stage.spawn_enemy(slime, Vector2(200.0, 140.0))
	second.set_physics_process(false)
	second.previous_position = Vector2(200.0, 134.0)
	second.global_position = Vector2(200.0, 140.0)
	second.velocity = Vector2(0.0, 460.0)
	ball.reset_at(Vector2(200.0, 166.0))
	ball.velocity = Vector2.ZERO
	ball.last_touch_slot = 0
	stage._contacts.resolve_ball_enemy_contacts()
	assert_false(second.active, "a fast falling slime landing on a touched resting ball splats on it")
	# 3. The same touch at low relative speed only shoves the slime.
	var third := stage.spawn_enemy(slime, Vector2(200.0, 140.0))
	third.set_physics_process(false)
	third.previous_position = Vector2(200.0, 138.0)
	third.global_position = Vector2(200.0, 140.0)
	third.velocity = Vector2(0.0, 120.0)
	ball.reset_at(Vector2(200.0, 166.0))
	ball.velocity = Vector2.ZERO
	ball.last_touch_slot = 0
	stage._contacts.resolve_ball_enemy_contacts()
	assert_true(third.active, "a slow closing touch does not splat the slime")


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
		var hurt := player.hurt_half_extents()
		var eh := enemy_spec.body_size * 0.5
		var at := Vector2(200.0, 132.0)
		var enemy := stage.spawn_enemy(enemy_spec, at)
		enemy.set_physics_process(false)
		# 1. Resting side touch: never a stomp; hurts exactly when contact hurts.
		player.global_position = at + Vector2(eh.x + hurt.x - 3.0, 0.0)
		player.velocity = Vector2.ZERO
		assert_eq(stage.resolve_stomps(), 0, "%s: a resting side touch is not a stomp" % enemy_name)
		assert_true(enemy.active, "%s: a resting side touch leaves the monster alive" % enemy_name)
		var hits := ThreatSweep.find_hits(stage, ledger, stage.players)
		assert_eq(hits.size() == 1, enemy_spec.contact_hurts, "%s: side touch hurt matches contact_hurts" % enemy_name)
		# 2. Falling onto the flank while holding the ball: never a stomp.
		player.global_position = at + Vector2(eh.x + hurt.x - 3.0, -eh.y * 0.5)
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
		player.global_position = at + Vector2(0.0, -eh.y - hurt.y + 2.0)
		player.velocity = Vector2(0.0, 300.0)
		player.dash_invulnerable_left = 0.0
		player.invulnerable_left = 0.0
		assert_eq(stage.resolve_stomps(), 0, "%s: landing without a ball is not a stomp" % enemy_name)
		assert_true(other.active, "%s: the monster survives a landing without a ball" % enemy_name)
		hits = ThreatSweep.find_hits(stage, ledger, stage.players)
		assert_eq(hits.size() == 1, enemy_spec.contact_hurts, "%s: top touch without a ball matches contact_hurts" % enemy_name)
