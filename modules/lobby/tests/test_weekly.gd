extends TestKit
## Seeded Teamshot of the week: ISO week label + fixed seed, ruleset hash,
## local weekly leaderboard (temp file) and a weekly Teamshot round that seeds
## its RNG, records the score and shows the weekly lines on the results panel.

const TEMP_PATH := "user://test-teamshot-leaderboard.cfg"


func _cleanup() -> void:
	TeamshotLeaderboard.path_override = ""
	TeamshotLeaderboard.clear("", "", TEMP_PATH)
	LobbySession.clear()


func _unix(year: int, month: int, day: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 12, "minute": 0, "second": 0}))


func test_weekly_iso_label_seed_determinism_and_rollover() -> void:
	assert_eq(TeamshotWeekly.week_label(_unix(2026, 1, 1)), "2026-W01", "2026-01-01 (Thursday) starts ISO week 2026-W01")
	assert_eq(TeamshotWeekly.week_label(_unix(2026, 1, 4)), "2026-W01", "Sunday belongs to the same ISO week")
	assert_eq(TeamshotWeekly.week_label(_unix(2026, 1, 5)), "2026-W02", "Monday starts the next ISO week")
	assert_eq(TeamshotWeekly.week_label(_unix(2025, 12, 29)), "2026-W01", "the Monday before Jan 1 already belongs to the next ISO year")
	assert_eq(TeamshotWeekly.week_label(_unix(2025, 12, 28)), "2025-W52")
	assert_eq(TeamshotWeekly.week_label(_unix(2026, 12, 31)), "2026-W53", "a year starting on a Thursday has 53 ISO weeks")
	assert_eq(TeamshotWeekly.week_label(_unix(2027, 1, 4)), "2027-W01")
	var info := TeamshotWeekly.week_info(_unix(2026, 6, 10))
	assert_eq(int(info.get("year", 0)), 2026)
	assert_true(int(info.get("week", 0)) >= 1 and int(info.get("week", 0)) <= 53)
	var seed_a := TeamshotWeekly.weekly_seed(_unix(2026, 6, 8))
	var seed_b := TeamshotWeekly.weekly_seed(_unix(2026, 6, 14))
	var seed_c := TeamshotWeekly.weekly_seed(_unix(2026, 6, 15))
	assert_true(seed_a > 0, "the weekly seed is a positive integer")
	assert_eq(seed_a, seed_b, "every day of the same week shares the same seed")
	assert_true(seed_a != seed_c, "the next week gets a different seed")
	assert_eq(seed_a, TeamshotWeekly.weekly_seed(_unix(2026, 6, 8)), "the seed is deterministic")
	assert_eq(TeamshotWeekly.string_seed("abc"), TeamshotWeekly.string_seed("abc"))
	assert_true(TeamshotWeekly.string_seed("abc") != TeamshotWeekly.string_seed("abd"))
	var now_label := TeamshotWeekly.week_label()
	assert_eq(now_label.length(), 8, "the current week label has the shape 2026-W01")
	assert_true(now_label.contains("-W"))


func _test_ruleset(id: StringName, chain: StringName) -> TeamshotRuleset:
	var ruleset := TeamshotRuleset.new()
	ruleset.id = id
	ruleset.chain_rule = chain
	ruleset.arena_paths = ["res://giveandgo-engine/modules/lobby/versus/duel-court/arena.tres"]
	return ruleset


func test_ruleset_hash_tracks_content_and_tune() -> void:
	var first := _test_ruleset(&"first", &"pass")
	var second := _test_ruleset(&"second", &"pass")
	var tune := TeamshotTune.new()
	var hash_a := TeamshotWeekly.ruleset_hash(first, tune)
	assert_eq(hash_a.length(), 8, "the hash is a short hex string")
	assert_eq(hash_a, TeamshotWeekly.ruleset_hash(first, tune), "the hash is stable")
	assert_true(hash_a != TeamshotWeekly.ruleset_hash(second, tune), "different rulesets get different hashes")
	var edited := first.duplicate(true) as TeamshotRuleset
	edited.ball_spec_paths.append("res://giveandgo-engine/modules/balls/specs/heavy-ball.tres")
	assert_true(TeamshotWeekly.ruleset_hash(edited, tune) != hash_a, "another ball spec changes the hash")
	var reordered := first.duplicate(true) as TeamshotRuleset
	reordered.chain_rule = &"boomerang"
	assert_true(TeamshotWeekly.ruleset_hash(reordered, tune) != hash_a, "another chain rule changes the hash")
	var faster := TeamshotTune.new()
	faster.round_time = tune.round_time - 30.0
	assert_true(TeamshotWeekly.ruleset_hash(first, faster) != hash_a, "tune values are part of the hash")
	assert_true(TeamshotWeekly.ruleset_hash(first) != TeamshotWeekly.ruleset_hash(first, tune), "tune values join the hash when given")


func test_leaderboard_submit_order_cap_persistence_and_clear() -> void:
	_cleanup()
	TeamshotLeaderboard.path_override = TEMP_PATH
	var week := "2026-W01"
	var hash_value := "abc12345"
	var first := TeamshotLeaderboard.submit(week, hash_value, TeamshotLeaderboard.make_entry(100, 2, 2, "C", 1))
	assert_true(bool(first.get("new_best", false)), "the first run is a new best")
	assert_eq(int(first.get("rank", -1)), 0)
	assert_eq(TeamshotLeaderboard.best_for(week, hash_value), 100)
	var second := TeamshotLeaderboard.submit(week, hash_value, TeamshotLeaderboard.make_entry(300, 4, 3, "B", 2))
	assert_true(bool(second.get("new_best", false)))
	assert_eq(int(second.get("rank", -1)), 0)
	assert_eq(TeamshotLeaderboard.best_for(week, hash_value), 300)
	var third := TeamshotLeaderboard.submit(week, hash_value, TeamshotLeaderboard.make_entry(200, 3, 2, "C", 1))
	assert_eq(int(third.get("rank", -1)), 1, "lower runs slot in below the best")
	assert_false(bool(third.get("new_best", true)))
	var list := TeamshotLeaderboard.entries(week, hash_value)
	assert_eq(list.size(), 3)
	assert_eq(int(list[0].get("score", 0)), 300)
	assert_eq(int(list[1].get("score", 0)), 200)
	assert_eq(int(list[2].get("score", 0)), 100)
	assert_eq(str(list[0].get("rank", "")), "B")
	assert_eq(int(list[0].get("players", 0)), 2)
	# Other week and other ruleset hash are separate buckets.
	assert_eq(TeamshotLeaderboard.best_for("2026-W02", hash_value), 0)
	assert_eq(TeamshotLeaderboard.best_for(week, "ffffffff"), 0)
	TeamshotLeaderboard.submit(week, "ffffffff", TeamshotLeaderboard.make_entry(999, 1, 1, "S", 1))
	assert_eq(TeamshotLeaderboard.best_for(week, hash_value), 300, "another ruleset does not touch this bucket")
	# The bucket keeps at most MAX_ENTRIES runs; a low run does not place.
	for i in 5:
		var low := TeamshotLeaderboard.submit(week, hash_value, TeamshotLeaderboard.make_entry(10, 1, 1, "C", 1))
		var expected := 3 + i if 3 + i < TeamshotLeaderboard.MAX_ENTRIES else -1
		assert_eq(int(low.get("rank", 0)), expected, "runs fill the bucket to the cap, then stop placing")
	assert_eq(TeamshotLeaderboard.entries(week, hash_value).size(), TeamshotLeaderboard.MAX_ENTRIES)
	assert_eq(TeamshotLeaderboard.best_for(week, hash_value), 300)
	assert_eq(TeamshotLeaderboard.best_for(week, "ffffffff"), 999, "the other bucket is still saved")
	TeamshotLeaderboard.clear(week, hash_value)
	assert_eq(TeamshotLeaderboard.entries(week, hash_value).size(), 0, "clearing one bucket empties it")
	assert_eq(TeamshotLeaderboard.best_for(week, "ffffffff"), 999, "clearing one bucket keeps the others")
	TeamshotLeaderboard.clear()
	_cleanup()


func test_weekly_card_matches_leaderboard() -> void:
	_cleanup()
	TeamshotLeaderboard.path_override = TEMP_PATH
	var ruleset := _test_ruleset(&"weekly-card", &"pass")
	var tune := TeamshotTune.new()
	var stamp := _unix(2026, 3, 11)
	var card := TeamshotWeekly.weekly_card(ruleset, tune, stamp)
	assert_eq(str(card.get("label", "")), TeamshotWeekly.week_label(stamp))
	assert_eq(int(card.get("seed", 0)), TeamshotWeekly.weekly_seed(stamp))
	assert_eq(str(card.get("ruleset_hash", "")), TeamshotWeekly.ruleset_hash(ruleset, tune))
	assert_eq(int(card.get("best", -1)), 0, "no saved run yet")
	var entry := TeamshotLeaderboard.make_entry(1234, 5, 4, "A", 2)
	TeamshotLeaderboard.submit(str(card.get("label", "")), str(card.get("ruleset_hash", "")), entry)
	var after := TeamshotWeekly.weekly_card(ruleset, tune, stamp)
	assert_eq(int(after.get("best", 0)), 1234, "the card shows the local best of that week + ruleset")
	_cleanup()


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
	spec.player_spawns = [Vector2(64.0, 150.0), Vector2(96.0, 150.0)]
	spec.ball_spawns = [Vector2(200.0, 140.0)]
	spec.enemy_spawns = [Vector2(256.0, 140.0)]
	return spec


func test_weekly_teamshot_round_seeds_rng_records_score_and_shows_week() -> void:
	_cleanup()
	TeamshotLeaderboard.path_override = TEMP_PATH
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
	profile.round_tune.random_seed = 7
	profile.feedback.results_lock_time = 0.0
	profile.feedback.target_hitstop = 0.0
	profile.feedback.enemy_hitstop = 0.0
	tune.round_time = 2.0
	tune.shared_lives = 2
	tune.initial_spawn_delay = 10.0
	tune.base_score = 25
	tune.life_bonus = 50
	tune.rank_s = 1000
	tune.rank_a = 500
	tune.rank_b = 100
	var slime := load("res://giveandgo-engine/modules/enemies/specs/slime.tres") as EnemySpec
	var ball_spec := load("res://giveandgo-engine/modules/balls/specs/match-ball.tres") as BallSpec
	var ruleset := TeamshotRuleset.new()
	ruleset.id = &"weekly-test"
	ruleset.subtitle = "Weekly test"
	# Weekly mode comes from the lobby session (normally the catalog entry).
	LobbySession.set_rule_selection("", true)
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
	assert_true(director.weekly_mode, "the weekly session flag switches the director into weekly mode")
	assert_eq(director.weekly_label, TeamshotWeekly.week_label())
	assert_eq(director.weekly_hash, TeamshotWeekly.ruleset_hash(ruleset, tune))
	assert_eq(director.rng.seed, TeamshotWeekly.weekly_seed(), "weekly mode seeds the round RNG with the fixed weekly seed")
	director.stage.input_hub.debug_join(&"kb-left")
	director.start_round()
	assert_true(director.hud.visible)
	assert_true(director.hud._weekly_label.visible, "the HUD shows the weekly line during a weekly round")
	assert_true(director.hud._weekly_label.text.contains(director.weekly_label))
	assert_true(director.hud._weekly_label.text.contains("NO BEST YET"))
	director._spawn_enemy()
	var enemy: Enemy = null
	for _frame in 60:
		for candidate in director.stage.enemies:
			if candidate != null and is_instance_valid(candidate) and candidate.active:
				enemy = candidate
		if enemy != null:
			break
		await wait_physics(1)
	assert_true(enemy != null, "a monster spawned for the score")
	if enemy == null:
		_cleanup()
		return
	var ball := director.stage.balls[0]
	var base := enemy.spec.score if enemy.spec.score > 0 else tune.base_score
	enemy.take_hit(ball, 2000.0, 0)
	assert_eq(director.rules.score, base)
	director.rules.time = tune.round_time - 0.02
	for _frame in 20:
		if director.state_name() == "ROUND_OVER":
			break
		await wait_physics(1)
	assert_eq(director.state_name(), "ROUND_OVER", "time up ends the weekly round")
	assert_eq(director.final_score, base + 2 * tune.life_bonus)
	var saved := TeamshotLeaderboard.entries(director.weekly_label, director.weekly_hash)
	assert_eq(saved.size(), 1, "the weekly round is saved in the local leaderboard")
	assert_eq(int(saved[0].get("score", 0)), director.final_score)
	assert_eq(str(saved[0].get("rank", "")), director.rank)
	# The results panel carries the week label and the new-best line.
	var lines: PackedStringArray = director.results._last_open.get("lines", PackedStringArray())
	var joined := "\n".join(lines)
	assert_true(joined.contains("WEEK " + director.weekly_label), "the results lines name the week: %s" % joined)
	assert_true(joined.contains("NEW WEEKLY BEST"), "the first weekly score is called out as a new best")
	assert_true(str(director.results._last_open.get("subtitle", "")).contains(director.weekly_label))
	# The next weekly round starts from the saved best in the HUD.
	director._on_results_action(&"again")
	await wait_physics(1)
	assert_true(director.hud._weekly_label.text.contains("BEST "), "the HUD shows the saved weekly best")
	_cleanup()
