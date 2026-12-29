extends TestKit
## Gap depth gate measures both ends of a wrap lane: a non-mirrored arena with
## a shallow gap on one edge and a long tunnel on the other edge must fail.

const TS := 32


func _room_spec(rows: Array[String], wrap_x: bool, wrap_y: bool) -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.columns = rows[0].length()
	spec.rows = rows.size()
	spec.tile_size = TS
	spec.wrap_horizontal = wrap_x
	spec.wrap_vertical = wrap_y
	spec.solid_rows = PackedStringArray(rows)
	return spec


## 12 x 12: side gap at rows 5-6. On the left edge the lane opens into clear
## air at col 0 (depth 0); on the right edge cols 7-9 are a wall, so a body
## wrapping in from the right travels 5 tiles before it can turn.
func _asymmetric_horizontal() -> Array[String]:
	return [
		"############", "#..........#", "#..........#", "#..........#",
		".......#####", ".......###..", ".......###..", ".......#####",
		"#..........#", "#..........#", "#..........#", "############",
	]


func _transpose(rows: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for col in rows[0].length():
		var line := ""
		for row in rows.size():
			line += rows[row][col]
		out.append(line)
	return out


func test_gap_depth_gate_measures_both_edges() -> void:
	var side_rows := _asymmetric_horizontal()
	var side := _room_spec(side_rows, true, false)
	var side_grid := ArenaGrid.from_spec(side)
	var side_gaps := ArenaRules.edge_gaps(side, side_grid)
	assert_eq((side_gaps["horizontal"] as Array).size(), 1, "one side gap is detected")
	if (side_gaps["horizontal"] as Array).size() == 1:
		assert_eq(side_gaps["horizontal"][0], Vector2i(5, 2), "the side gap sits at rows 5-6")
	var side_depths := ArenaRules.gap_depths(side, side_grid)
	assert_eq(side_depths["horizontal"], [5], "the depth is the slower right edge (5 tiles), not the open left edge (0)")
	var side_problems := ArenaRules.gap_depth_problems(side, side_grid)
	assert_true(side_problems.size() >= 1, "a shallow left edge plus a 5-tile right tunnel is rejected")
	if side_problems.size() >= 1:
		assert_true(side_problems[0].contains("tunnel"), "the error names the tunnel: %s" % side_problems[0])
	# Transpose the same shape: a top/bottom gap with an open top and a 5-tile
	# tunnel at the bottom edge must fail the same way.
	var column_rows := _transpose(side_rows)
	var column := _room_spec(column_rows, false, true)
	var column_grid := ArenaGrid.from_spec(column)
	var column_gaps := ArenaRules.edge_gaps(column, column_grid)
	assert_eq((column_gaps["vertical"] as Array).size(), 1, "one top/bottom gap is detected")
	var column_depths := ArenaRules.gap_depths(column, column_grid)
	assert_eq(column_depths["vertical"], [5], "the vertical depth is the slower bottom edge (5 tiles)")
	var column_problems := ArenaRules.gap_depth_problems(column, column_grid)
	assert_true(column_problems.size() >= 1, "an open top plus a 5-tile bottom tunnel is rejected")
	if column_problems.size() >= 1:
		assert_true(column_problems[0].contains("vertical gap") and column_problems[0].contains("tunnel"), "the error names the vertical tunnel: %s" % column_problems[0])
	# A mirrored room with the same gap rows turns into open air 2 tiles in on
	# both edges, so both sides measure 2 and the depth gate passes.
	var mirrored := _room_spec([
		"############", "#..........#", "#..........#", "#..........#",
		"##........##", "............", "............", "##........##",
		"#..........#", "#..........#", "#..........#", "############",
	], true, false)
	var mirrored_grid := ArenaGrid.from_spec(mirrored)
	assert_true(ArenaRules.is_mirrored(mirrored, mirrored_grid), "the passing room is mirrored")
	var mirrored_gaps := ArenaRules.edge_gaps(mirrored, mirrored_grid)
	assert_eq(mirrored_gaps["horizontal"], [Vector2i(5, 2)], "the mirrored room has one 2-tile side gap at rows 5-6")
	var mirrored_depths := ArenaRules.gap_depths(mirrored, mirrored_grid)
	assert_eq(mirrored_depths["horizontal"], [2], "both edges of the mirrored gap open after 2 tiles")
	assert_eq(ArenaRules.gap_depth_problems(mirrored, mirrored_grid).size(), 0, "the mirrored room passes the depth gate")
