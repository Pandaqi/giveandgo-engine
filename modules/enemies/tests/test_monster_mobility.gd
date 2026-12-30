extends TestKit
## Never-stuck rule: every campaign monster passes the mobility probe on its
## arena, and the probe really rejects a monster sealed away from the wrap.

const TS := 32


func _spec(enemy_name: String) -> EnemySpec:
	return load("res://giveandgo-engine/modules/enemies/specs/%s.tres" % enemy_name) as EnemySpec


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
	if not ResourceLoader.exists("res://giveandgo-engine/modules/lab/data/lab-arena.tres"):
		return
	var spec := load("res://giveandgo-engine/modules/lab/data/lab-arena.tres") as ArenaSpec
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
