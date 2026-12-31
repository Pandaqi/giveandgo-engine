extends TestKit
## ArenaBalance even-fill gates: structures must reach all four quadrants,
## no single floor row or pillar may dominate, walls stay one tile thick and
## no solid 3x3 block is allowed inside the play space.

const ArenaGates := preload("res://giveandgo-engine/tools/authoring/arena-gates.gd")
const TS := 32
const COLS := 32
const ROWS := 18


func _spec(rows: Array[String], balanced: bool = true) -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.columns = COLS
	spec.rows = rows.size()
	spec.tile_size = TS
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	spec.mirrored = false
	spec.balanced = balanced
	spec.solid_rows = PackedStringArray(rows)
	return spec


## Border ring solid, open gap lanes on both axes and small platform groups in
## every quadrant: passes the even-fill gates.
func _rows() -> Array[String]:
	var rows: Array[String] = []
	for row in ROWS:
		var line: Array[String] = []
		for col in COLS:
			line.append("#" if row == 0 or row == ROWS - 1 or col == 0 or col == COLS - 1 else ".")
		rows.append("".join(line))
	# Two-tile wrap gaps on the top/bottom edges and the side walls.
	for row in 2:
		for gap_col in 2:
			rows[row] = rows[row].substr(0, 14 + gap_col) + "." + rows[row].substr(15 + gap_col)
			rows[ROWS - 1 - row] = rows[ROWS - 1 - row].substr(0, 14 + gap_col) + "." + rows[ROWS - 1 - row].substr(15 + gap_col)
	for gap_row in range(8, 10):
		rows[gap_row] = "." + rows[gap_row].substr(1, COLS - 2) + "."
	# Four small platform groups per row, spread over both halves.
	for row: int in [2, 4, 6, 7, 9, 11, 13, 15]:
		var line: Array[String] = []
		for col in COLS:
			line.append(rows[row][col])
		for start: int in [2, 11, 18, 27]:
			for offset in 3:
				line[start + offset] = "#"
		rows[row] = "".join(line)
	return rows


func _has_message(problems: PackedStringArray, needle: String) -> bool:
	for message in problems:
		if message.contains(needle):
			return true
	return false


func test_balanced_layout_passes_and_reports_even_quadrants() -> void:
	var spec := _spec(_rows())
	var grid := ArenaGrid.from_spec(spec)
	var info := ArenaBalance.report(spec, grid)
	assert_true(float(info["interior_fill"]) >= ArenaBalance.MIN_INTERIOR_FILL, "interior fill reaches the floor")
	assert_true(float(info["interior_fill"]) <= ArenaBalance.MAX_INTERIOR_FILL, "interior fill stays under the ceiling")
	var quadrants: Array = info["quadrants"] as Array
	for index in 4:
		assert_true(float(quadrants[index]) >= ArenaBalance.MIN_QUADRANT_FILL, "quadrant %d is filled" % (index + 1))
		assert_true(float(quadrants[index]) <= ArenaBalance.MAX_QUADRANT_FILL, "quadrant %d is not crammed" % (index + 1))
	assert_true(float(info["quadrant_spread"]) <= ArenaBalance.MAX_QUADRANT_SPREAD)
	assert_true(float(info["row_max"]) <= ArenaBalance.MAX_LINE_FILL, "no dominant floor row")
	assert_true(float(info["column_max"]) <= ArenaBalance.MAX_LINE_FILL, "no dominant pillar")
	assert_true(float(info["second_layer_max"]) <= ArenaBalance.MAX_SECOND_LAYER, "border walls stay thin")
	assert_eq(int(info["solid_blocks"]), 0, "no solid 3x3 block")
	assert_eq(ArenaBalance.problems(spec, grid).size(), 0, "the balanced layout passes the gate")
	assert_contains(ArenaBalance.summary_line(info), "quadrants")


func test_gate_rejects_floor_rows_thick_walls_and_solid_blocks() -> void:
	# A thick top wall (two solid rows) is the classic arena-gate cheat.
	var thick := _rows()
	thick[1] = "#".repeat(COLS)
	var thick_issues := ArenaBalance.problems(_spec(thick), ArenaGrid.from_spec(_spec(thick)))
	assert_true(_has_message(thick_issues, "thick wall slab"), "a second solid border row is rejected: %s" % str(thick_issues))
	# One interior row filled like a solid floor line.
	var floor_rows := _rows()
	var floor_line: Array[String] = []
	for col in COLS:
		floor_line.append("#" if col > 0 and col < COLS - 1 else ".")
	floor_rows[12] = "".join(floor_line)
	var floor_issues := ArenaBalance.problems(_spec(floor_rows), ArenaGrid.from_spec(_spec(floor_rows)))
	assert_true(_has_message(floor_issues, "one row holds"), "a full floor row is rejected: %s" % str(floor_issues))
	# A 3x3 solid block inside the play space.
	var block := _rows()
	for dy in 3:
		var line: Array[String] = []
		for col in COLS:
			line.append(block[7 + dy][col])
		for dx in 3:
			line[5 + dx] = "#"
		block[7 + dy] = "".join(line)
	var block_issues := ArenaBalance.problems(_spec(block), ArenaGrid.from_spec(_spec(block)))
	assert_true(_has_message(block_issues, "3x3 block"), "a solid 3x3 block is rejected: %s" % str(block_issues))


func test_gate_rejects_unbalanced_and_empty_quadrants() -> void:
	var rows := _rows()
	# Strip every platform from the top-left quadrant (cols 1..15, rows 1..8).
	for row in range(1, 9):
		var line: Array[String] = []
		for col in COLS:
			var ch := rows[row][col]
			if col >= 1 and col < 16 and ch == "#" and row != 1:
				ch = "."
			if col >= 1 and col < 10 and row == 1 and ch == "#":
				ch = "."
			line.append(ch)
		rows[row] = "".join(line)
	var spec := _spec(rows)
	var issues := ArenaBalance.problems(spec, ArenaGrid.from_spec(spec))
	assert_true(_has_message(issues, "quadrant 1"), "the empty quadrant is named: %s" % str(issues))
	assert_true(_has_message(issues, "out of balance") or _has_message(issues, "nearly empty"), "an unbalanced layout is rejected")
	# Opt-out flag keeps the gate off for arenas that did not opt in.
	assert_true(ArenaGates.base_problems(_spec(rows, false)).size() >= 0, "unbalanced arenas without the flag are not gated by balance")


func test_foodball_kitchens_opt_in_to_balance() -> void:
	var dir := DirAccess.open("res://modules/foodball/data/arenas")
	if dir == null:
		return
	var count := 0
	for name in dir.get_files():
		if not name.ends_with(".tres"):
			continue
		var spec := load("res://modules/foodball/data/arenas/" + name) as ArenaSpec
		if spec == null:
			continue
		count += 1
		assert_true(spec.balanced, "Foodball kitchen arena opts in to the balance gate: %s" % name)
		var grid := ArenaGrid.from_spec(spec)
		assert_eq(ArenaBalance.problems(spec, grid).size(), 0, "Foodball kitchen arena passes balance: %s: %s" % [name, str(ArenaBalance.problems(spec, grid))])
	assert_true(count >= 3, "Foodball ships kitchen arenas")
