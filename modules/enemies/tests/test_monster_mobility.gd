extends TestKit
## Never-stuck rule: every campaign monster passes the mobility probe on its
## arena, and the probe really rejects a monster sealed away from the wrap.

const TS := 32


func _spec(enemy_name: String) -> EnemySpec:
	return load("res://modules/enemies/specs/%s.tres" % enemy_name) as EnemySpec


func test_campaign_monsters_never_get_stuck_on_their_arenas() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null, "campaign loads")
	if campaign == null:
		return
	var checked := 0
	for index in campaign.level_count():
		var level := campaign.levels[index]
		if level == null or level.arena == null:
			continue
		var grid := ArenaGrid.from_spec(level.arena)
		for wave in level.waves:
			for spawn in wave.spawns:
				if spawn == null or spawn.enemy == null:
					continue
				if spawn.enemy.id == &"spitter":
					continue
				if spawn.enemy.has_meta(&"probed_level_%d" % index):
					continue
				spawn.enemy.set_meta(&"probed_level_%d" % index, true)
				var problems := EnemyStuckProbe.problems(spawn.enemy, grid)
				assert_eq(problems.size(), 0, "level %d: %s never gets stuck: %s" % [index + 1, spawn.enemy.display_name, str(problems)])
				checked += 1
	assert_true(checked >= 5, "the probe checked multiple monster/arena pairs (%d)" % checked)


func test_mobility_probe_rejects_a_boxed_in_slime() -> void:
	# A wrapping arena with a sealed solid chamber: a slime spawned inside can
	# never reach the vertical wrap shaft, so the probe must flag it.
	var rows: Array[String] = []
	for row in 12:
		rows.append("............")
	for col in range(4, 9):
		rows[4] = rows[4].substr(0, col) + "#" + rows[4].substr(col + 1)
		rows[8] = rows[8].substr(0, col) + "#" + rows[8].substr(col + 1)
	for row in range(5, 8):
		rows[row] = rows[row].substr(0, 4) + "#" + rows[row].substr(5, 3) + "#" + rows[row].substr(9)
	var spec := ArenaSpec.new()
	spec.columns = 12
	spec.rows = 12
	spec.tile_size = TS
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	spec.solid_rows = PackedStringArray(rows)
	var grid := ArenaGrid.from_spec(spec)
	var slime := _spec("slime")
	assert_true(slime != null, "slime spec loads")
	if slime == null:
		return
	var problems := EnemyStuckProbe.problems(slime, grid, 10.0, 14)
	assert_true(problems.size() > 0, "a slime sealed in a box is reported stuck: %s" % str(problems))


func test_mobility_probe_rejects_a_slime_that_can_only_roam() -> void:
	# Open hall with a solid floor: the slime can walk left and right for ever
	# and even wraps sideways, but it can never fall and wrap vertically, so
	# roaming must not count as a pass for a FALLER.
	var rows: Array[String] = []
	for row in 12:
		rows.append("............" if row < 11 else "############")
	var spec := ArenaSpec.new()
	spec.columns = 12
	spec.rows = 12
	spec.tile_size = TS
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	spec.solid_rows = PackedStringArray(rows)
	var grid := ArenaGrid.from_spec(spec)
	var slime := _spec("slime")
	assert_true(slime != null, "slime spec loads")
	if slime == null:
		return
	var problems := EnemyStuckProbe.problems(slime, grid)
	assert_true(problems.size() > 0, "a slime that can only roam is reported stuck: %s" % str(problems))
	assert_true(EnemyStuckProbe.arena_problems(grid).size() > 0, "the arena gate rejects a hall with no vertical wrap")


func test_lab_sandbox_slime_never_gets_stuck() -> void:
	var spec := load("res://modules/lab/data/lab-arena.tres") as ArenaSpec
	assert_true(spec != null, "lab arena loads")
	if spec == null:
		return
	var grid := ArenaGrid.from_spec(spec)
	assert_eq(EnemyStuckProbe.problems(_spec("slime"), grid).size(), 0, "slime never gets stuck in the Lab Sandbox")


func test_mobility_probe_accepts_a_flyer_with_fake_targets() -> void:
	var spec := ArenaSpec.new()
	spec.columns = 16
	spec.rows = 10
	spec.tile_size = TS
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	var open: Array[String] = []
	for _row in 10:
		open.append("................")
	spec.solid_rows = PackedStringArray(open)
	var grid := ArenaGrid.from_spec(spec)
	var bat := _spec("bat")
	assert_true(bat != null, "bat spec loads")
	if bat == null:
		return
	assert_eq(bat.mobility, EnemySpec.Mobility.TARGETER, "the bat is a targeter")
	assert_eq(EnemyStuckProbe.problems(bat, grid, 12.0, 6).size(), 0, "a bat reaches fake targets in open air")
	assert_true(EnemyStuckProbe.problems(_spec("spitter"), grid).is_empty(), "rooted monsters are skipped by the probe")


func test_scaled_arenas_keep_monsters_unstuck() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null, "campaign loads")
	if campaign == null:
		return
	var slime := _spec("slime")
	var bat := _spec("bat")
	var shellback := _spec("shellback")
	assert_true(slime != null and bat != null and shellback != null, "slime, bat and shellback specs load")
	if slime == null or bat == null or shellback == null:
		return
	assert_true(campaign.level_count() >= 1, "campaign arenas are checked")
	for index in campaign.level_count():
		var base := campaign.levels[index].arena
		assert_true(base != null, "level %d has an arena" % (index + 1))
		if base == null:
			continue
		var uses_shellback := false
		for wave in campaign.levels[index].waves:
			for spawn in wave.spawns:
				if spawn != null and spawn.enemy != null and spawn.enemy.id == &"shellback":
					uses_shellback = true
		for steps: int in [1, 2]:
			var grown := ArenaScale.scaled(base, steps)
			assert_true(grown.columns >= base.columns + 4 and grown.columns <= base.columns + 4 * steps, "level %d arena grows legally by %d steps (%d cols)" % [index + 1, steps, grown.columns])
			var grid := ArenaGrid.from_spec(grown)
			assert_eq(EnemyStuckProbe.problems(slime, grid).size(), 0, "slime never gets stuck in level %d arena grown by %d steps" % [index + 1, steps])
			assert_eq(EnemyStuckProbe.problems(bat, grid).size(), 0, "bat never gets stuck in level %d arena grown by %d steps" % [index + 1, steps])
			if uses_shellback:
				assert_eq(EnemyStuckProbe.problems(shellback, grid).size(), 0, "Shellback never gets stuck in level %d arena grown by %d steps" % [index + 1, steps])
	# The growth cap (MAX_STEPS) keeps the extra-large sizes legal and safe too.
	var capped := ArenaScale.scaled(campaign.levels[0].arena, 3)
	var capped_grid := ArenaGrid.from_spec(capped)
	assert_eq(EnemyStuckProbe.problems(slime, capped_grid).size(), 0, "slime never gets stuck in the capped growth of level 1")
	assert_eq(EnemyStuckProbe.problems(bat, capped_grid).size(), 0, "bat never gets stuck in the capped growth of level 1")
