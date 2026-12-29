extends TestKit
## Tuning profiles, shipped presets and the classic (old prototype) option set.

func test_default_profile_loads() -> void:
	var profile := TuningStore.load_default()
	assert_true(profile != null, "default profile loads")
	if profile == null:
		return
	profile.ensure_valid()
	for section in profile.get_sections():
		assert_true(section != null, "every tuning section exists")
	assert_true(profile.player.max_speed > 0.0)
	assert_true(profile.player.air_jumps >= 1, "default movement has a double jump")
	assert_true(profile.player.wall_cling_enabled, "default movement has wall cling")
	assert_true(profile.player.air_dash_enabled, "default movement has an air dash")
	assert_almost(profile.ball.radius, 16.0)
	assert_true(profile.round_tune.target_quota > 0)
	assert_true(profile.feedback.results_lock_time >= 0.0)


func test_game_sizes_set_proportions() -> void:
	var profile := TuningStore.load_default()
	profile.ensure_valid()
	var tile := GameSizes.TILE
	assert_eq(tile, 32.0, "the base unit is one 32 px tile")
	assert_eq(GameSizes.ARENA_COLUMNS, 32)
	assert_eq(GameSizes.ARENA_ROWS, 18)
	assert_almost(profile.ball.radius, tile * 0.5, 0.001, "one ball is one tile wide")
	assert_almost(profile.player.body_size.x, GameSizes.PLAYER_SIZE.x, 0.001, "player body width comes from the size table")
	assert_almost(profile.player.body_size.y, GameSizes.PLAYER_SIZE.y, 0.001, "player body height comes from the size table")
	assert_eq(profile.player.look, PlayerTune.Look.COMPACT, "the compact ~1x1 look is the default player")
	assert_almost(profile.player.body_size.x, profile.player.body_size.y, 0.001, "the default player body is a square")
	assert_true(profile.player.body_size.x >= tile * 0.8 and profile.player.body_size.y <= tile, "the default player is mostly one tile square")
	assert_true(profile.player.body_size.x < profile.ball.radius * 2.0 and profile.player.body_size.y < profile.ball.radius * 2.0, "players are smaller than the one-tile ball")
	assert_true(profile.player.body_radius + profile.ball.radius < tile, "body plus ball contact reach is under one tile")
	var gravity := profile.player.gravity
	var jump_apex := profile.player.jump_velocity * profile.player.jump_velocity / (2.0 * gravity)
	var double_apex := jump_apex + profile.player.air_jump_velocity * profile.player.air_jump_velocity / (2.0 * gravity)
	var tier := GameSizes.TIER_TILES * tile
	assert_true(jump_apex > tier and jump_apex < tier + tile * 0.5, "one jump clears one tier with a little slack (apex %.0f px)" % jump_apex)
	assert_true(double_apex > tier * 2.0 and double_apex < tier * 3.0, "double jump clears two tiers but not three (apex %.0f px)" % double_apex)
	var gate := GameSizes.GATE_TILES * tile
	assert_true(profile.player.body_size.y + 8.0 < gate, "player fits a two-tile gate with slack")
	assert_almost(GameSizes.ENEMY_MAX_SIZE.x, 40.0, 0.001, "the biggest monster is a little over one tile wide")


func test_shipped_presets_exist() -> void:
	var paths := TuningStore.list_preset_paths()
	var labels: Array[String] = []
	for path in paths:
		labels.append(TuningStore.preset_label(path).to_lower())
	assert_true(labels.has("classic"), "classic preset is shipped: %s" % str(labels))
	assert_true(labels.has("snappy"), "snappy preset is shipped")
	assert_true(labels.has("cozy"), "cozy preset is shipped")


func test_classic_preset_disables_new_movement() -> void:
	var classic: TuningProfile = null
	for path in TuningStore.list_preset_paths():
		if TuningStore.preset_label(path).to_lower() == "classic":
			classic = TuningStore.load_profile(path)
			break
	assert_true(classic != null, "classic preset loads")
	if classic == null:
		return
	assert_eq(classic.player.air_jumps, 0, "classic has no double jump")
	assert_false(classic.player.wall_cling_enabled, "classic has no wall cling")
	assert_false(classic.player.air_dash_enabled, "classic has no air dash")
	assert_eq(classic.player.max_air_dashes, 0)
	assert_eq(classic.player.look, PlayerTune.Look.CLASSIC, "classic keeps the taller classic look")
	assert_true(classic.player.body_size.is_equal_approx(GameSizes.PLAYER_CLASSIC_SIZE), "classic keeps the 22 x 34 body")
	assert_almost(classic.player.body_radius, GameSizes.PLAYER_CLASSIC_BODY_RADIUS, 0.001, "classic keeps its 15 px kick body")
	var default_profile := TuningStore.load_default()
	assert_eq(default_profile.player.look, PlayerTune.Look.COMPACT, "the default profile is unaffected by the classic preset")


func test_extra_sections_append_to_the_profile() -> void:
	var profile := TuningStore.load_default()
	profile.ensure_valid()
	var base_count := profile.get_sections().size()
	var extra := BallTune.new()
	profile.extra_sections = [extra, null]
	assert_eq(profile.get_sections().size(), base_count + 1, "extra sections are appended and nulls are skipped")
	assert_true(profile.get_sections().has(extra), "the module section is listed for the tuning panel")
	assert_eq(profile.get_sections()[base_count], extra, "module sections come after the built-in ones")
	profile.ensure_valid()
	assert_eq(profile.extra_sections.size(), 1, "ensure_valid drops null extra sections")


func test_preset_name_sanitizing() -> void:
	var clean := TuningStore.sanitize_name("My Profile! 2/3")
	assert_not_empty(clean)
	assert_false(clean.contains("!"), "punctuation is removed")
	assert_false(clean.contains("/"), "path separators are removed")
