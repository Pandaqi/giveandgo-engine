extends TestKit
## Shared Teamshot mode: pure team rules (pass chain, shared score, shared
## lives, ranks), the director round loop on a test arena, shared-login seats,
## hazard respawn, team-down and time-up results, plus the authored Kickback!
## ruleset and its tuning section.

const TS := 32

var _director: TeamshotDirector
var _profile: TuningProfile
var _tune: TeamshotTune
var _arena: ArenaSpec
var _slime: EnemySpec
var _ball_spec: BallSpec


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
	spec.player_spawns = [Vector2(64.0, 150.0), Vector2(96.0, 150.0)]
	spec.ball_spawns = [Vector2(200.0, 140.0)]
	spec.enemy_spawns = [Vector2(256.0, 140.0)]
	return spec


func _setup(round_time: float = 3.0) -> void:
	LobbySession.clear()
	_slime = load("res://modules/enemies/specs/slime.tres") as EnemySpec
	_ball_spec = load("res://modules/balls/specs/match-ball.tres") as BallSpec
	_arena = _test_arena()
	_profile = TuningStore.load_default()
	_profile.ensure_valid()
	_tune = null
	for section in _profile.get_sections():
		if section is TeamshotTune:
			_tune = section as TeamshotTune
	if _tune == null:
		_tune = TeamshotTune.new()
		_profile.extra_sections.append(_tune)
	_profile.round_tune.join_start_grace = 0.0
	_profile.round_tune.join_press_grace = 0.0
	_profile.round_tune.join_press_grace_bonus = 0.0
	_profile.round_tune.random_seed = 11
	_profile.feedback.results_lock_time = 0.0
	_profile.feedback.target_hitstop = 0.0
	_profile.feedback.enemy_hitstop = 0.0
	_profile.player.respawn_delay = 0.05
	_profile.player.respawn_blast_radius = 40.0
	_tune.round_time = round_time
	_tune.shared_lives = 3
	_tune.initial_spawn_delay = 0.05
	_tune.spawn_interval_start = 0.1
	_tune.spawn_interval_end = 0.1
	_tune.max_active_enemies = 2
	_tune.base_score = 25
	_tune.life_bonus = 100
	_tune.pass_window = 3.0
	_tune.max_multiplier = 6
	_tune.rank_s = 1000
	_tune.rank_a = 500
	_tune.rank_b = 100


func _new_director() -> TeamshotDirector:
	var ruleset := TeamshotRuleset.new()
	ruleset.title = "TEST TEAMSHOT"
	ruleset.subtitle = "Teamshot test"
	var director := TeamshotDirector.new()
	director.custom_profile = _profile
	director.custom_catalog = InputCatalog.load_default()
	director.custom_ruleset = ruleset
	var arenas: Array[ArenaSpec] = [_arena]
	var balls: Array[BallSpec] = [_ball_spec]
	var enemies: Array[EnemySpec] = [_slime]
	director.custom_arenas = arenas
	director.custom_ball_specs = balls
	director.custom_enemy_specs = enemies
	track(director)
	_director = director
	return director


func _wait_until(predicate: Callable, max_frames: int, message: String) -> bool:
	for _frame in max_frames:
		if bool(predicate.call()):
			return true
		await wait_physics(1)
	var reached := bool(predicate.call())
	check(reached, message)
	return reached


func _spawn_active_enemy() -> Enemy:
	_director._spawn_enemy()
	await _wait_until(func() -> bool: return _director.stage.active_enemy_count() >= 1, 30, "a monster becomes active")
	for enemy in _director.stage.enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.active:
			return enemy
	return null


func test_default_profile_and_authored_kickback_ruleset() -> void:
	if not is_reference_game():
		return
	var profile := TuningStore.load_default()
	profile.ensure_valid()
	var found: TeamshotTune = null
	for section in profile.get_sections():
		if section is TeamshotTune:
			found = section as TeamshotTune
			break
	assert_true(found != null, "the default profile carries a TeamshotTune section")
	if found != null:
		assert_eq(found.resource_name, "Teamshot", "the tuning panel shows the section as Teamshot")
		assert_true(found.shared_lives >= 1 and found.round_time >= 20.0 and found.max_multiplier >= 2)
	var ruleset := load("res://modules/lobby/teamshot/data/kickback.tres") as TeamshotRuleset
	assert_true(ruleset != null, "the Kickback! Teamshot ruleset is authored")
	if ruleset == null:
		return
	assert_eq(ruleset.id, &"kickback")
	assert_true(ruleset.title.contains("KICKBACK"), "ruleset names the game: %s" % ruleset.title)
	assert_eq(ruleset.subtitle, "Teamshot  —  Kickback! co-op score attack")
	assert_eq(ruleset.arena_paths.size(), 2, "Kickback! offers both arcade arenas")
	for path in ruleset.arena_paths:
		assert_true(ResourceLoader.exists(path), "arena exists: %s" % path)
	assert_true(ruleset.ball_spec_paths.size() >= 1, "the ruleset names its balls")
	for path in ruleset.ball_spec_paths:
		assert_true(ResourceLoader.exists(path), "ball exists: %s" % path)
	assert_true(ruleset.enemy_spec_paths.size() >= 2, "the ruleset names its monsters")
	for path in ruleset.enemy_spec_paths:
		assert_true(ResourceLoader.exists(path), "monster exists: %s" % path)


func test_rules_passes_raise_chain_and_scoring_cashes_it_in() -> void:
	var rules := TeamshotRules.new()
	rules.begin([0, 1], 3)
	assert_eq(rules.lives_left, 3)
	assert_eq(rules.multiplier(6), 1)
	assert_false(rules.register_touch(0, 6, 3.0), "the first touch is not a pass")
	rules.time = 0.4
	assert_false(rules.register_touch(0, 6, 3.0), "touching again is not a pass")
	assert_eq(rules.passes, 0)
	assert_true(rules.register_touch(1, 6, 3.0), "a touch by another teammate inside the window is a pass")
	assert_eq(rules.multiplier(6), 2)
	assert_eq(rules.passes, 1)
	assert_eq(rules.passes_of(0), 1, "the passer gets the pass credit")
	rules.time = 0.8
	assert_true(rules.register_touch(0, 6, 3.0))
	assert_eq(rules.multiplier(6), 3)
	var first := rules.register_score(0, 25, 6)
	assert_eq(int(first.get("points", 0)), 75, "scoring cashes the chain: 25 x 3")
	assert_eq(rules.score, 75)
	assert_eq(rules.contribution_of(0), 75)
	assert_eq(rules.multiplier(6), 1, "the chain resets after scoring")
	assert_eq(rules.best_multiplier, 3)
	assert_eq(int(rules.register_score(-1, 10, 6).get("points", 0)), 10, "an unowned score uses the plain value")
	assert_eq(rules.contribution_of(0), 75)
	rules.pass_chain = 0
	rules.register_touch(0, 6, 3.0)
	rules.time += 4.0
	assert_false(rules.register_touch(1, 6, 3.0), "a slow touch is outside the pass window")
	assert_eq(rules.passes, 2, "the slow touch is no extra pass")
	var capped := TeamshotRules.new()
	capped.begin([0, 1], 1)
	capped.register_touch(0, 2, 3.0)
	capped.register_touch(1, 2, 3.0)
	capped.register_touch(0, 2, 3.0)
	assert_eq(capped.multiplier(2), 2, "the chain stops at the max multiplier")
	assert_eq(rules.lose_life(), 2)
	assert_false(rules.is_over())
	rules.register_score(1, 30, 6)
	assert_eq(rules.contribution_of(1), 30)
	assert_eq(rules.passes_of(1), 1)
	rules.move_slot(1, 2)
	assert_eq(rules.contribution_of(2), 30, "contributions move with the player")
	assert_eq(rules.contribution_of(1), 0)
	assert_eq(rules.passes_of(2), 1, "pass credits move with the player")
	assert_eq(rules.passes_of(1), 0)
	assert_false(rules.register_touch(5, 6, 3.0), "an unknown slot cannot touch the ball")
	assert_eq(rules.finish(100), 200, "life bonus is lives left x life_bonus")
	assert_eq(rules.total_score(), rules.score + 200)
	assert_eq(TeamshotRules.rank_for(1000, 1000, 500, 100), "S")
	assert_eq(TeamshotRules.rank_for(999, 1000, 500, 100), "A")
	assert_eq(TeamshotRules.rank_for(500, 1000, 500, 100), "A")
	assert_eq(TeamshotRules.rank_for(100, 1000, 500, 100), "B")
	assert_eq(TeamshotRules.rank_for(99, 1000, 500, 100), "C")
	rules.lose_life()
	rules.lose_life()
	assert_true(rules.is_over(), "zero shared lives ends the run")
	rules.remove_slot(0)
	assert_eq(rules.order.size(), 1)
	assert_eq(rules.order[0], 2)


func test_waits_for_a_player_and_starts_with_shared_ball() -> void:
	_setup()
	_new_director()
	assert_eq(_director.state_name(), "WAITING")
	assert_false(_director.start_round(), "a round cannot start without players")
	assert_eq(_director.stage.input_hub.debug_join(&"kb-left"), 0)
	assert_true(_director.start_round())
	assert_eq(_director.state_name(), "PLAYING")
	assert_true(_director.hud.visible, "the team HUD is on screen")
	assert_true(_director.stage.players.has(0), "the joined player enters the round")
	assert_eq(_director.stage.balls.size(), 1, "Teamshot uses one shared ball")
	assert_eq(_director.rules.lives_left, 3, "shared lives come from the tune")
	assert_eq(_director.rules.order.size(), 1)
	assert_eq(_director.rules.multiplier(_tune.max_multiplier), 1)
	assert_almost(_director.time_left, 3.0, 0.001)


func test_forced_arena_index_picks_the_same_arena_every_round() -> void:
	_setup(4.0)
	var first_arena := _test_arena()
	var second_arena := _test_arena()
	second_arena.columns = 12
	second_arena.solid_rows = PackedStringArray([
		"############", "#..........#", "#..........#", "#..........#", "#..........#", "############",
	])
	second_arena.ball_spawns = [Vector2(240.0, 140.0)]
	second_arena.enemy_spawns = [Vector2(300.0, 140.0)]
	var ruleset := TeamshotRuleset.new()
	ruleset.title = "TEST TEAMSHOT"
	var director := TeamshotDirector.new()
	director.custom_profile = _profile
	director.custom_catalog = InputCatalog.load_default()
	director.custom_ruleset = ruleset
	var arenas: Array[ArenaSpec] = [first_arena, second_arena]
	var balls: Array[BallSpec] = [_ball_spec]
	var enemies: Array[EnemySpec] = [_slime]
	director.custom_arenas = arenas
	director.custom_ball_specs = balls
	director.custom_enemy_specs = enemies
	director.forced_arena_index = 1
	track(director)
	_director = director
	director.stage.input_hub.debug_join(&"kb-left")
	assert_true(director.start_round())
	assert_eq(director.stage.arena_spec, second_arena, "the forced arena opens the first round")
	assert_eq(director.arena_index, 1)
	assert_true(director.start_round())
	assert_eq(director.stage.arena_spec, second_arena, "a forced arena repeats instead of rotating on")
	assert_eq(director.arena_index, 1)


func test_shared_login_session_seats_start_teamshot_at_once() -> void:
	_setup()
	var hub := InputHub.new()
	track(hub)
	hub.configure(InputCatalog.load_default(), 4, 2)
	hub.debug_join(&"kb-left")
	hub.debug_join(&"kb-right")
	var picks := PlayerPicks.new()
	picks.reset_slot(0)
	picks.set_ready(0, true)
	picks.reset_slot(1)
	picks.set_ready(1, true)
	LobbySession.begin(LobbySession.MODE_TEAMSHOT, hub, picks)
	_new_director()
	assert_eq(_director.state_name(), "PLAYING", "the shared login seats start Teamshot with no lobby screen")
	assert_eq(_director.rules.order.size(), 2, "both teammates share the score")
	assert_eq(_director.stage.input_hub.joined_count(), 2)
	assert_true(_director.stage.players.has(0) and _director.stage.players.has(1))
	LobbySession.clear()


func test_passes_raise_chain_and_defeating_a_monster_cashes_it_in() -> void:
	_setup(6.0)
	_new_director()
	_director.stage.input_hub.debug_join(&"kb-left")
	_director.stage.input_hub.debug_join(&"kb-right")
	_director.start_round()
	await wait_physics(1)
	var ball := _director.stage.balls[0]
	ball.last_touch_slot = 0
	await wait_physics(1)
	assert_eq(_director.rules.passes, 0, "the first touch is not a pass")
	ball.last_touch_slot = 1
	await wait_physics(1)
	assert_eq(_director.rules.passes, 1, "a touch by the other teammate is a pass")
	assert_eq(_director.rules.multiplier(_tune.max_multiplier), 2)
	ball.last_touch_slot = 0
	await wait_physics(1)
	assert_eq(_director.rules.passes, 2)
	assert_eq(_director.rules.multiplier(_tune.max_multiplier), 3)
	var enemy := await _spawn_active_enemy()
	assert_true(enemy != null, "a monster spawns on the arena")
	if enemy == null:
		return
	var base := enemy.spec.score if enemy.spec.score > 0 else _tune.base_score
	enemy.take_hit(ball, 2000.0, 0)
	assert_eq(_director.rules.score, base * 3, "the defeat cashes the chain: base score x 3")
	assert_eq(_director.rules.contribution_of(0), base * 3, "the scorer gets the points")
	assert_eq(_director.rules.best_multiplier, 3)
	assert_eq(_director.rules.multiplier(_tune.max_multiplier), 1, "the chain restarts after the payout")
	assert_eq(_director.state_name(), "PLAYING")


func test_hazard_hit_costs_a_shared_life_and_respawns_teammate() -> void:
	_setup(6.0)
	_new_director()
	_director.stage.input_hub.debug_join(&"kb-left")
	_director.start_round()
	var player := _director.stage.players[0] as Player
	assert_true(player != null)
	if player == null:
		return
	var hit := {"kind": "spike", "source": player.global_position, "shot": null}
	_director._apply_threat_hit(0, player, hit)
	assert_eq(_director.rules.lives_left, 2, "one hazard hit costs one shared life")
	assert_eq(_director.rules.score, 0)
	assert_true(player.respawning, "the teammate starts a short respawn")
	assert_eq(_director.state_name(), "PLAYING", "the team plays on while lives remain")
	await _wait_until(func() -> bool: return not player.respawning, 30, "the teammate respawns after the delay")
	assert_eq(_director.state_name(), "PLAYING")
	player.invulnerable_left = 0.0
	_director._apply_threat_hit(0, player, hit)
	assert_eq(_director.rules.lives_left, 1)
	await _wait_until(func() -> bool: return not player.respawning, 30, "the teammate respawns a second time")
	player.invulnerable_left = 0.0
	_director._apply_threat_hit(0, player, hit)
	assert_eq(_director.state_name(), "ROUND_OVER", "zero shared lives ends the run")
	assert_false(_director.round_won, "running out of shared lives is a team down")
	assert_true(_director.results.visible, "the results panel is on screen")
	assert_eq(_director.results.action_count(), 2, "play again and main menu actions")
	assert_eq(_director.results.selected_action(), &"again")
	assert_eq(_director.final_score, _director.rules.score, "no life bonus with zero lives left")
	_director._on_results_action(&"again")
	assert_eq(_director.state_name(), "PLAYING", "PLAY AGAIN restarts the round at once")
	assert_eq(_director.rules.lives_left, 3, "a new round refills the shared lives")
	assert_eq(_director.rules.score, 0)


func test_time_up_scores_rank_with_life_bonus_and_results() -> void:
	_setup(0.5)
	_new_director()
	_tune.initial_spawn_delay = 10.0
	_director.stage.input_hub.debug_join(&"kb-left")
	_director.stage.input_hub.debug_join(&"kb-right")
	_director.start_round()
	await wait_physics(1)
	var ball := _director.stage.balls[0]
	ball.last_touch_slot = 0
	await wait_physics(1)
	ball.last_touch_slot = 1
	await wait_physics(1)
	assert_eq(_director.rules.multiplier(_tune.max_multiplier), 2)
	var enemy := await _spawn_active_enemy()
	assert_true(enemy != null)
	if enemy == null:
		return
	enemy.take_hit(ball, 2000.0, 1)
	var scored := _director.rules.score
	assert_true(scored > 0, "the monster scored before time ran out")
	assert_eq(_director.rules.contribution_of(1), scored, "P2 gets the points")
	assert_eq(_director.rules.passes_of(0), 1, "P1 gets the pass credit")
	_director.rules.time = _tune.round_time - 0.02
	await _wait_until(func() -> bool: return _director.state_name() == "ROUND_OVER", 20, "time up ends the round")
	assert_true(_director.round_won, "time up with lives left clears the round")
	assert_eq(_director.final_bonus, 300, "3 lives x 100 life bonus")
	assert_eq(_director.final_score, scored + 300, "team score plus life bonus")
	assert_eq(_director.rank, TeamshotRules.rank_for(_director.final_score, _tune.rank_s, _tune.rank_a, _tune.rank_b))
	assert_true(_director.results.visible, "the results panel shows the team rank")
	assert_eq(_director.results.action_count(), 2)
	assert_eq(_director.results.selected_action(), &"again")
	assert_eq(_director.stage.active_enemy_count(), 0, "monsters leave the field for the results screen")
	assert_false(_director.hud.visible, "the HUD hides for the results screen")
	_director.results.move_selection(1)
	assert_eq(_director.results.selected_action(), &"menu", "the second action returns to the main menu")
