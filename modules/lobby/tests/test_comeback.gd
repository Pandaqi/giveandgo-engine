extends TestKit
## Comeback! prototype: the boomerang chain rules (hits raise the chain, the
## catch cashes it in), the authored Comeback! ruleset with its Sun Temple
## arena and boomerang ball, the arena gates, the mode catalog entries and a
## director round whose catches pay out.

const COMEBACK_RULESET := "res://modules/lobby/teamshot/data/comeback.tres"
const KICKBACK_RULESET := "res://modules/lobby/teamshot/data/kickback.tres"
const CATALOG_PATH := "res://modules/lobby/session/data/modes.tres"


func _cleanup() -> void:
	LobbySession.clear()


func test_boomerang_chain_hits_raise_chain_and_catch_cashes_in() -> void:
	var rules := TeamshotRules.new()
	rules.begin([0, 1], 3, &"boomerang")
	assert_eq(rules.chain_rule, &"boomerang")
	assert_eq(rules.multiplier(6), 1)
	var first := rules.register_score(0, 25, 6)
	assert_eq(int(first.get("points", 0)), 25, "the first hit scores x1")
	assert_eq(rules.multiplier(6), 2, "a boomerang hit raises the chain instead of resetting it")
	assert_eq(rules.score, 25)
	rules.time = 1.0
	var second := rules.register_score(0, 25, 6)
	assert_eq(int(second.get("points", 0)), 50, "the next hit scores x2 before the catch")
	assert_eq(rules.multiplier(6), 3, "each hit raises the chain one more step")
	assert_eq(rules.best_multiplier, 2, "the multiplier used is recorded as best")
	assert_eq(rules.passes, 0, "hits are not passes")
	# A teammate pass also raises the boomerang chain.
	rules.register_touch(0, 6, 3.0)
	rules.time = 1.4
	assert_true(rules.register_touch(1, 6, 3.0), "a teammate touch is still a pass")
	assert_eq(rules.multiplier(6), 4)
	var cashed := rules.register_catch(0, 20, 6)
	assert_eq(int(cashed.get("points", 0)), 80, "the catch cashes the chain: 20 x 4")
	assert_true(bool(cashed.get("cashed", false)))
	assert_eq(rules.score, 25 + 50 + 80)
	assert_eq(rules.contribution_of(0), 25 + 50 + 80)
	assert_eq(rules.multiplier(6), 1, "the chain starts over after the catch")
	var empty := rules.register_catch(1, 20, 6)
	assert_eq(int(empty.get("points", 0)), 0, "a catch with no chain cashes nothing")
	assert_false(bool(empty.get("cashed", true)))
	assert_eq(rules.score, 155)
	# The chain stops at the max multiplier and the catch uses the cap.
	var capped := TeamshotRules.new()
	capped.begin([0, 1], 3, &"boomerang")
	for _index in 5:
		capped.register_score(0, 10, 3)
	assert_eq(capped.multiplier(3), 3, "the chain stops at the max multiplier")
	var top := capped.register_catch(0, 20, 3)
	assert_eq(int(top.get("points", 0)), 60, "the catch uses the capped multiplier x3")
	# The default pass rule is unchanged: scoring resets the chain and catches
	# pay nothing.
	var pass_rules := TeamshotRules.new()
	pass_rules.begin([0, 1], 3)
	pass_rules.register_touch(0, 6, 3.0)
	pass_rules.register_touch(1, 6, 3.0)
	assert_eq(pass_rules.multiplier(6), 2)
	assert_eq(int(pass_rules.register_score(0, 25, 6).get("points", 0)), 50)
	assert_eq(pass_rules.multiplier(6), 1, "the pass rule resets the chain after scoring")
	pass_rules.register_touch(0, 6, 3.0)
	pass_rules.register_touch(1, 6, 3.0)
	assert_false(bool(pass_rules.register_catch(1, 20, 6).get("cashed", true)), "catches only cash in the boomerang rule")
	assert_eq(pass_rules.score, 50)


func test_authored_comeback_ruleset_ball_and_sun_temple_arena() -> void:
	if not is_reference_game():
		return
	var ruleset := load(COMEBACK_RULESET) as TeamshotRuleset
	assert_true(ruleset != null, "the Comeback! Teamshot ruleset is authored")
	if ruleset == null:
		return
	assert_eq(ruleset.id, &"comeback")
	assert_eq(ruleset.chain_rule, &"boomerang", "Comeback! uses the boomerang chain rule")
	assert_true(ruleset.title.contains("COMEBACK"))
	assert_true(ruleset.subtitle.contains("boomerang"))
	assert_eq(ruleset.arena_paths.size(), 1, "Comeback! plays its own arena")
	assert_eq(ruleset.arena_paths[0], "res://modules/lobby/teamshot/data/comeback-arena.tres")
	assert_true(ResourceLoader.exists(ruleset.arena_paths[0]))
	var arena := load(ruleset.arena_paths[0]) as ArenaSpec
	assert_true(arena != null, "the Sun Temple arena is authored")
	if arena == null:
		return
	assert_eq(arena.display_name, "Sun Temple")
	assert_eq(arena.theme.display_name, "Sun Temple", "the arena uses the sun-temple theme")
	assert_true(arena.theme.atlas != null and arena.theme.background != null, "the sun-temple theme has its art")
	assert_eq(arena.columns, 32)
	assert_eq(arena.rows, 18)
	assert_true(arena.mirrored and arena.wrap_horizontal and arena.wrap_vertical, "Sun Temple is a mirrored wrapping arena")
	# The same gate set authoring uses: base, grown 1-2 and the strict monster probe.
	var gates := load("res://tools/authoring/arena-gates.gd")
	var issues: PackedStringArray = gates.problems(arena, true, true, false, 2)
	assert_true(issues.is_empty(), "Sun Temple passes every arena gate: %s" % str(issues))
	# The ruleset's ball is the boomerang ball.
	assert_eq(ruleset.ball_spec_paths.size(), 1)
	var ball := load(ruleset.ball_spec_paths[0]) as BallSpec
	assert_true(ball != null, "the boomerang ball spec is authored")
	if ball != null:
		assert_eq(ball.id, &"boomerang-ball")
		assert_eq(ball.behavior, &"boomerang", "the Comeback! ball homes back to its thrower")
		assert_true(ball.return_delay > 0.0 and ball.return_accel > 0.0)
	assert_true(ruleset.enemy_spec_paths.size() >= 2, "Comeback! names its monsters")
	for path in ruleset.enemy_spec_paths:
		assert_true(ResourceLoader.exists(path), "monster exists: %s" % path)
	# The default Kickback! ruleset still uses the pass chain.
	var kickback := load(KICKBACK_RULESET) as TeamshotRuleset
	assert_true(kickback != null and kickback.chain_rule == &"pass", "Kickback! Teamshot keeps the pass chain")
	# The lab loadout includes the boomerang ball (roadmap: playable in Kickback!'s Lab).
	var lab_stage := load("res://modules/lab/data/lab-stage.tres") as StageLayout
	assert_true(lab_stage != null)
	if lab_stage != null:
		var ids: Array[StringName] = []
		for spec in lab_stage.ball_loadout:
			if spec != null:
				ids.append(spec.id)
		assert_true(ids.has(&"boomerang-ball"), "the Lab loadout lists the boomerang ball: %s" % str(ids))


func test_mode_catalog_lists_modes_weekly_and_comeback() -> void:
	if not is_reference_game():
		return
	var catalog := ModeCatalog.load_default(true)
	assert_true(catalog != null)
	assert_eq(catalog.mode_ids(), [&"campaign", &"versus", &"arcade", &"teamshot", &"teamshot-weekly", &"comeback"] as Array[StringName])
	assert_eq(catalog.game_title, "KICKBACK!")
	assert_eq(ModeCatalog.catalog_path(), CATALOG_PATH, "without a project override the shared Kickback! catalog is used")
	for def in catalog.ordered_modes():
		assert_true(ResourceLoader.exists(def.scene), "mode scene exists: %s" % def.scene)
		if not def.ruleset_path.is_empty():
			assert_true(ResourceLoader.exists(def.ruleset_path), "mode ruleset exists: %s" % def.ruleset_path)
			var ruleset := load(def.ruleset_path) as TeamshotRuleset
			assert_true(ruleset != null and not ruleset.arena_paths.is_empty())
	var weekly := ModeCatalog.find(&"teamshot-weekly")
	assert_true(weekly != null and weekly.weekly, "Teamshot of the Week is a weekly catalog entry")
	if weekly != null:
		assert_eq(weekly.scene, "res://modules/lobby/teamshot/teamshot.tscn")
		assert_eq(weekly.ruleset_path, "", "the weekly mode uses the game's default ruleset")
		assert_eq(weekly.min_players, 1)
	var comeback := ModeCatalog.find(&"comeback")
	assert_true(comeback != null and not comeback.weekly)
	if comeback != null:
		assert_eq(comeback.scene, "res://modules/lobby/teamshot/teamshot.tscn")
		assert_eq(comeback.ruleset_path, COMEBACK_RULESET)
		assert_eq(comeback.label(), "COMEBACK!")
	assert_true(ModeCatalog.find(&"nope") == null)


func _test_arena() -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.columns = 10
	spec.rows = 6
	spec.tile_size = 32
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray([
		"##########", "#........#", "#........#", "#........#", "#........#", "##########",
	])
	spec.player_spawns = [Vector2(64.0, 150.0)]
	spec.ball_spawns = [Vector2(200.0, 140.0)]
	spec.enemy_spawns = [Vector2(256.0, 140.0)]
	return spec


func test_comeback_director_catches_cash_in_and_hits_keep_chain() -> void:
	_cleanup()
	var profile := TuningStore.load_default()
	profile.ensure_valid()
	var tune: TeamshotTune = null
	for section in profile.get_sections():
		if section is TeamshotTune:
			tune = section as TeamshotTune
	if tune == null:
		tune = TeamshotTune.new()
		profile.extra_sections.append(tune)
	profile.round_tune.join_start_grace = 0.0
	profile.round_tune.join_press_grace = 0.0
	profile.round_tune.join_press_grace_bonus = 0.0
	profile.feedback.results_lock_time = 0.0
	profile.feedback.target_hitstop = 0.0
	profile.feedback.enemy_hitstop = 0.0
	tune.round_time = 5.0
	tune.shared_lives = 3
	tune.initial_spawn_delay = 10.0
	tune.base_score = 25
	tune.catch_score = 20
	tune.max_multiplier = 6
	var slime := load("res://modules/enemies/specs/slime.tres") as EnemySpec
	var ball_spec := load("res://modules/balls/specs/boomerang-ball.tres") as BallSpec
	var ruleset := TeamshotRuleset.new()
	ruleset.id = &"comeback-test"
	ruleset.subtitle = "Comeback test"
	ruleset.chain_rule = &"boomerang"
	var director := TeamshotDirector.new()
	director.custom_profile = profile
	director.custom_catalog = InputCatalog.load_default()
	director.custom_ruleset = ruleset
	var arenas: Array[ArenaSpec] = [_test_arena()]
	var balls: Array[BallSpec] = [ball_spec]
	var enemies: Array[EnemySpec] = [slime]
	director.custom_arenas = arenas
	director.custom_ball_specs = balls
	director.custom_enemy_specs = enemies
	track(director)
	director.stage.input_hub.debug_join(&"kb-left")
	director.start_round()
	await wait_physics(1)
	assert_eq(director.rules.chain_rule, &"boomerang", "the ruleset picks the boomerang chain for the round")
	assert_eq(director.hud._chain_title, "BOOMERANG CHAIN", "the HUD names the boomerang chain")
	assert_eq(director.stage.balls.size(), 1)
	assert_true(director.stage.balls[0].behavior is BoomerangBallBehavior, "the round loads the boomerang ball")
	director._spawn_enemy()
	var enemy: Enemy = null
	for _frame in 60:
		for candidate in director.stage.enemies:
			if candidate != null and is_instance_valid(candidate) and candidate.active:
				enemy = candidate
		if enemy != null:
			break
		await wait_physics(1)
	assert_true(enemy != null, "a monster spawned for the hit test")
	if enemy == null:
		_cleanup()
		return
	var ball := director.stage.balls[0]
	var base := enemy.spec.score if enemy.spec.score > 0 else tune.base_score
	enemy.take_hit(ball, 2000.0, 0)
	assert_eq(director.rules.score, base, "the first hit scores x1")
	assert_eq(director.rules.multiplier(tune.max_multiplier), 2, "the hit raises the chain")
	# A second hit without a catch: the director registers the next defeat
	# through the same path; the chain is still alive and doubles the payout.
	director._on_enemy_defeated(null, 0, Vector2.ZERO)
	assert_eq(director.rules.score, base + base * 2, "the next hit cashes the raised chain")
	assert_eq(director.rules.multiplier(tune.max_multiplier), 3)
	# The clean catch pays catch_score x multiplier and restarts the chain.
	var player := director.stage.players[0] as Player
	var before := director.rules.score
	player.caught_ball.emit(0, player.global_position)
	assert_eq(director.rules.score, before + tune.catch_score * 3, "catching the boomerang cashes the chain: 20 x 3")
	assert_eq(director.rules.multiplier(tune.max_multiplier), 1, "the chain restarts after the catch")
	assert_eq(director.rules.contribution_of(0), director.rules.score, "the catcher gets the catch points")
	director._finish_round(true)
	_cleanup()
