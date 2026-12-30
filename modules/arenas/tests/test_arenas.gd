extends TestKit
## Tile grids, wrapping and TileMover collision (one axis at a time).

const TS := 32


func _room_spec(rows: Array[String], wrap_x: bool = false, wrap_y: bool = false) -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.columns = rows[0].length()
	spec.rows = rows.size()
	spec.tile_size = TS
	spec.wrap_horizontal = wrap_x
	spec.wrap_vertical = wrap_y
	spec.solid_rows = PackedStringArray(rows)
	return spec


func _room_grid() -> ArenaGrid:
	return ArenaGrid.from_spec(_room_spec(["######", "#....#", "#....#", "######"]))


func test_grid_reads_tiles() -> void:
	var grid := _room_grid()
	assert_eq(grid.columns, 6)
	assert_eq(grid.rows, 4)
	assert_eq(grid.size(), Vector2(192.0, 128.0))
	assert_eq(grid.cell_kind(0, 0), TileKind.Kind.SOLID)
	assert_eq(grid.cell_kind(2, 1), TileKind.Kind.EMPTY)
	assert_true(grid.is_solid(5, 3))
	assert_false(grid.is_solid(2, 2))


func test_wrap_point_on_torus_and_walled_arena() -> void:
	var wrapped_spec := _room_spec(["..........", "..........", ".........."], true, true)
	var grid := ArenaGrid.from_spec(wrapped_spec)
	var point := grid.wrap_point(Vector2(-5.0, -5.0))
	assert_almost(point.x, 315.0)
	assert_almost(point.y, 91.0)
	var delta := grid.nearest_delta(Vector2(5.0, 40.0), Vector2(315.0, 40.0))
	assert_almost(delta.x, -10.0)
	var walled := _room_grid()
	assert_eq(walled.wrap_point(Vector2(-5.0, 40.0)), Vector2(-5.0, 40.0))


func test_tile_mover_blocks_against_walls_and_floor() -> void:
	var grid := _room_grid()
	var half := Vector2(10.0, 10.0)
	var right := TileMover.move(grid, Vector2(100.0, 64.0), half, Vector2(600.0, 0.0), 0.2)
	assert_eq(right.hit_x, 1, "moving right into the wall reports hit_x = +1")
	assert_almost(right.position.x, 160.0 - 10.0 - 0.001, 0.01)
	assert_almost(right.velocity.x, 0.0)
	var down := TileMover.move(grid, Vector2(64.0, 60.0), half, Vector2(0.0, 400.0), 0.2)
	assert_eq(down.hit_y, 1, "landing reports hit_y = +1")
	assert_almost(down.position.y, 96.0 - 10.0 - 0.001, 0.01)
	assert_eq(down.surface, TileKind.Kind.SOLID)
	var up := TileMover.move(grid, Vector2(64.0, 70.0), half, Vector2(0.0, -400.0), 0.2)
	assert_eq(up.hit_y, -1, "hitting the ceiling reports hit_y = -1")
	assert_almost(up.position.y, 32.0 + 10.0 + 0.001, 0.01)


func test_tile_mover_moves_freely_and_wraps() -> void:
	var grid := _room_grid()
	var free := TileMover.move(grid, Vector2(64.0, 60.0), Vector2(10.0, 10.0), Vector2(120.0, 0.0), 0.25)
	assert_eq(free.hit_x, 0)
	assert_eq(free.hit_y, 0)
	assert_almost(free.position.x, 94.0)
	var torus := ArenaGrid.from_spec(_room_spec(["..........", "..........", ".........."], true, true))
	var wrapped := TileMover.move(torus, Vector2(5.0, 40.0), Vector2(10.0, 10.0), Vector2(-200.0, 0.0), 0.5)
	assert_almost(wrapped.position.x, 225.0, 0.01)
	assert_eq(wrapped.hit_x, 0)


func test_overlaps_kind_finds_spikes() -> void:
	var grid := ArenaGrid.from_spec(_room_spec(["######", "#..^.#", "######"]))
	var spike_center := Vector2(3 * TS + 16.0, 1 * TS + 16.0)
	assert_true(grid.overlaps_kind(spike_center, Vector2(4.0, 4.0), TileKind.Kind.SPIKE))
	assert_false(grid.overlaps_kind(Vector2(2 * TS + 16.0, 1 * TS + 16.0), Vector2(4.0, 4.0), TileKind.Kind.SPIKE))
	assert_false(grid.overlaps_kind(spike_center, Vector2(4.0, 4.0), TileKind.Kind.SOLID))


func test_bouncy_tiles_count_as_solid() -> void:
	var spec := _room_spec(["......", "..BB..", "######"])
	var grid := ArenaGrid.from_spec(spec)
	assert_eq(grid.cell_kind(2, 1), TileKind.Kind.BOUNCY)
	assert_true(grid.is_solid(2, 1), "bouncy pads block movement")
	assert_false(TileKind.is_solid(TileKind.Kind.SPIKE), "spikes do not block movement")
	assert_eq(TileKind.from_char("?"), TileKind.Kind.EMPTY)


func test_tile_mover_depenetrate_pushes_out_the_short_way() -> void:
	var grid := _room_grid()
	var half := Vector2(20.0, 15.0)
	# 1 px inside the left wall at rest height on the floor (top at 96).
	var near_left := Vector2(32.0 + half.x - 1.0, 96.0 - half.y)
	assert_true(TileMover.overlaps_solid(grid, near_left, half))
	var freed_left := TileMover.depenetrate(grid, near_left, half)
	assert_false(TileMover.overlaps_solid(grid, freed_left, half), "left wall overlap is freed")
	assert_almost(freed_left.x, 32.0 + half.x, 0.01)
	assert_almost(freed_left.y, near_left.y, 0.01, "side overlap never moves the body up or down")
	# Same against the right wall (x 160..192).
	var near_right := Vector2(160.0 - half.x + 1.0, 96.0 - half.y)
	var freed_right := TileMover.depenetrate(grid, near_right, half)
	assert_false(TileMover.overlaps_solid(grid, freed_right, half))
	assert_almost(freed_right.x, 160.0 - half.x, 0.01)
	# A tall body 3 px into the floor is lifted straight up, not pushed sideways.
	var tall_half := Vector2(16.0, 18.0)
	var tall := Vector2(96.0, 96.0 - tall_half.y + 3.0)
	var freed_tall := TileMover.depenetrate(grid, tall, tall_half)
	assert_false(TileMover.overlaps_solid(grid, freed_tall, tall_half))
	assert_almost(freed_tall.x, tall.x, 0.01)
	assert_almost(freed_tall.y, 96.0 - tall_half.y, 0.01)
	# A body in open air is left untouched.
	var clear := Vector2(96.0, 60.0)
	assert_eq(TileMover.depenetrate(grid, clear, half), clear)


func test_edge_gap_gate_accepts_two_tile_gaps_and_rejects_bad_ones() -> void:
	var good := _room_spec([
		"###..##..###", "###..##..###", "##..####..##", "....####....", "....####....", "############",
		"############", "##..####..##", "############", "############", "##..####..##", "....####....",
		"....####....", "##..####..##", "###..##..###", "###..##..###",
	], true, true)
	var good_grid := ArenaGrid.from_spec(good)
	assert_eq(ArenaRules.gap_problems(good, good_grid).size(), 0, "two 2-tile side gaps and two 2-tile top/bottom gaps pass")
	assert_eq(ArenaRules.gap_depth_problems(good, good_grid).size(), 0, "shallow gaps that open into clear air pass the depth gate: %s" % str(ArenaRules.gap_depth_problems(good, good_grid)))
	var good_gaps := ArenaRules.edge_gaps(good, good_grid)
	assert_eq((good_gaps["horizontal"] as Array).size(), 2, "two horizontal gaps are counted")
	assert_eq((good_gaps["vertical"] as Array).size(), 2, "two vertical gaps are counted")
	var good_depths := ArenaRules.gap_depths(good, good_grid)
	for depth: int in good_depths["horizontal"] + good_depths["vertical"]:
		assert_true(depth >= 0 and depth <= 2, "the good room's gaps turn within two tiles (depth %d)" % depth)
	var crowd := _room_spec([
		"###..##..###", "###..##..###", "..########..", "..########..", "############", "..########..", "..########..",
		"############", "..########..", "..########..", "############", "..########..", "..########..", "###..##..###", "###..##..###",
	], true, true)
	var crowd_errors := ArenaRules.gap_problems(crowd, ArenaGrid.from_spec(crowd))
	assert_true(str(crowd_errors).contains("at most 3"), "four gaps on one axis are rejected: %s" % str(crowd_errors))
	var one_each := _room_spec(["###..###", "###..###", "########", "..####..", "..####..", "########", "###..###", "###..###"], true, true)
	var one_grid := ArenaGrid.from_spec(one_each)
	var one_errors := ArenaRules.gap_problems(one_each, one_grid)
	assert_eq(one_errors.size(), 0, "one simple gap per axis is enough: %s" % str(one_errors))
	assert_eq((ArenaRules.edge_gaps(one_each, one_grid)["horizontal"] as Array).size(), 1, "the single side gap is counted")
	assert_eq((ArenaRules.edge_gaps(one_each, one_grid)["vertical"] as Array).size(), 1, "the single top/bottom gap is counted")
	# Deep tunnel behind a gap: the lane stays closed for 5 tiles before it
	# opens up, so the gap is rejected even though its size and edges are valid.
	var tunnel := _room_spec([
		"###..##..###", "###..##..###", "#####..#####", "..###..###..",
		"..###..###..", "############", "###..##..###", "###..##..###",
	], true, true)
	var tunnel_grid := ArenaGrid.from_spec(tunnel)
	assert_eq(ArenaRules.gap_problems(tunnel, tunnel_grid).size(), 0, "the tunnel room's gap shapes themselves are valid: %s" % str(ArenaRules.gap_problems(tunnel, tunnel_grid)))
	var tunnel_errors := ArenaRules.gap_depth_problems(tunnel, tunnel_grid)
	assert_true(str(tunnel_errors).contains("5-tile tunnel"), "a gap with a 5-tile tunnel behind it is rejected: %s" % str(tunnel_errors))
	assert_true(str(tunnel_errors).contains("at most 3"), "the depth error names the 3-tile limit: %s" % str(tunnel_errors))
	assert_true(str(ArenaRules.design_problems(tunnel, tunnel_grid)).contains("tunnel"), "the depth gate is part of the combined design gates")
	var tunnel_depths := ArenaRules.gap_depths(tunnel, tunnel_grid)
	assert_eq(tunnel_depths["horizontal"], [5] as Array[int], "the side gap depth is measured as 5 tiles")
	assert_true((tunnel_depths["vertical"] as Array).has(-1), "a vertical gap with no clear air behind it reports depth -1")
	var small := _room_spec(["########", "########", "########", "..####..", "########", "########", "########", "########"], true, true)
	var small_errors := ArenaRules.gap_problems(small, ArenaGrid.from_spec(small))
	assert_true(small_errors.size() > 0, "a 1-tile side slit is rejected")
	var top_open := _room_spec(["........", "........", "########", "..####..", "..####..", "########", "###..###", "###..###"], true, true)
	var top_errors := ArenaRules.gap_problems(top_open, ArenaGrid.from_spec(top_open))
	assert_true(top_errors.size() > 0, "a fully open top with a small floor pit is rejected: %s" % str(top_errors))
	var walled := _room_spec(["########", "########", "########", "########", "########", "########", "########", "########"], true, true)
	assert_true(ArenaRules.gap_problems(walled, ArenaGrid.from_spec(walled)).size() > 0, "a sealed wrapping arena is missing its mandatory gaps")
	var no_wrap := _room_spec(["########", "#......#", "#......#", "#......#", "########"], false, false)
	assert_eq(ArenaRules.gap_problems(no_wrap, ArenaGrid.from_spec(no_wrap)).size(), 0, "a walled non-wrapping arena needs no gaps")
	var leaky := _room_spec(["#####.##", "#......#", "########"], false, false)
	assert_true(ArenaRules.gap_problems(leaky, ArenaGrid.from_spec(leaky)).size() > 0, "an opening in a non-wrapping arena is rejected")


func test_design_gates_reject_bad_gap_sizes_corners_ratios_and_cut_off_air() -> void:
	var wide := _room_spec([
		"###.....####", "###.....####", "############", "############", "..########..",
		"..########..", "############", "############", "############", "###.....####",
	], true, true)
	var wide_errors := ArenaRules.gap_problems(wide, ArenaGrid.from_spec(wide))
	assert_true(wide_errors.size() > 0, "a 5-tile gap is wider than the 4-tile maximum: %s" % str(wide_errors))
	var corner := _room_spec([
		"..########", "..########", "##########", "..######..", "..######..",
		"##########", "##########", "..########",
	], true, true)
	var corner_errors := ArenaRules.gap_problems(corner, ArenaGrid.from_spec(corner))
	assert_true(corner_errors.size() > 0, "a gap that reaches a corner is rejected: %s" % str(corner_errors))
	var cramped := _room_spec([
		"##..##..##", "##..##..##", "..######..", "..######..", "##########",
		"##########", "..######..", "..######..", "##..##..##", "##..##..##",
	], true, true)
	var cramped_grid := ArenaGrid.from_spec(cramped)
	assert_eq(ArenaRules.gap_problems(cramped, cramped_grid).size(), 0, "the cramped test room has valid gaps")
	assert_true(ArenaRules.ratio_problems(cramped, cramped_grid).size() > 0, "an arena under 38%% open is rejected")
	var airy_rows: Array[String] = ["####..#######..#####", "####..#######..#####", "#..................#"]
	for row in 3:
		airy_rows.append("....................")
	for row in 3:
		airy_rows.append("#..................#")
	for row in 3:
		airy_rows.append("....................")
	for row in 6:
		airy_rows.append("#..................#")
	airy_rows.append("####..#######..#####")
	airy_rows.append("####..#######..#####")
	var airy := _room_spec(airy_rows, true, true)
	var airy_grid := ArenaGrid.from_spec(airy)
	assert_eq(ArenaRules.gap_problems(airy, airy_grid).size(), 0, "the airy test room has valid gaps")
	assert_true(ArenaRules.ratio_problems(airy, airy_grid).size() > 0, "an arena over 78%% open is rejected")
	airy.tight = true
	assert_true(str(ArenaRules.ratio_problems(airy, airy_grid)).contains("tight"), "a tight arena over 62%% open is rejected")
	var split := _room_spec([
		"##########", "#....#...#", "#....#...#", "#....#...#",
		"#....#...#", "#....#...#", "#....#...#", "##########",
	], false, false)
	split.ball_spawns = [Vector2(96.0, 100.0)]
	var split_grid := ArenaGrid.from_spec(split)
	var split_errors := ArenaRules.clearance_problems(split, split_grid, {"ball": split.ball_spawns})
	assert_true(split_errors.size() > 0, "2x2 air cut off from the ball spawn is rejected: %s" % str(split_errors))


func _yard_rows(patch: Dictionary = {}) -> Array[String]:
	var rows: Array[String] = [
		"###..##..###", "###..##..###", "............", "............", "##........##",
		"##........##", "##........##", "##........##", "............", "............",
		"###..##..###", "###..##..###",
	]
	for cell: Vector2i in patch.keys():
		var line: String = rows[cell.y]
		rows[cell.y] = line.substr(0, cell.x) + str(patch[cell]) + line.substr(cell.x + 1)
	return rows


func _yard_spec(rows: Array[String], player_cells: Array[Vector2i] = []) -> ArenaSpec:
	var spec := _room_spec(rows, true, true)
	for cell in player_cells:
		spec.player_spawns.append(Vector2(cell.x * TS + TS * 0.5, cell.y * TS + TS * 0.5))
	return spec


func test_placement_gates_keep_pads_useful_and_spikes_fair() -> void:
	var yard := _yard_spec(_yard_rows())
	var yard_grid := ArenaGrid.from_spec(yard)
	assert_eq(ArenaRules.gap_problems(yard, yard_grid).size(), 0, "the placement test yard has valid wrap gaps")
	assert_eq(ArenaRules.placement_problems(yard, yard_grid).size(), 0, "an empty yard has no placement problems")
	var tall := _yard_spec(_yard_rows({Vector2i(4, 9): "B"}))
	assert_eq(ArenaRules.placement_problems(tall, ArenaGrid.from_spec(tall)).size(), 0, "a floor pad with open air above passes")
	var capped := _yard_spec(_yard_rows({Vector2i(4, 9): "B", Vector2i(5, 5): "#", Vector2i(5, 9): "B"}))
	var capped_errors := ArenaRules.placement_problems(capped, ArenaGrid.from_spec(capped))
	assert_eq(capped_errors.size(), 1, "only the capped pad is rejected: %s" % str(capped_errors))
	assert_true(capped_errors[0].contains("bouncy pad at cell (5,9)"), "the capped pad is named: %s" % str(capped_errors))
	var open_spike := _yard_spec(_yard_rows({Vector2i(3, 2): "^"}), [Vector2i(8, 9)])
	assert_eq(ArenaRules.placement_problems(open_spike, ArenaGrid.from_spec(open_spike)).size(), 0, "a spike with two tiles above and no spawn nearby passes")
	var crowded := _yard_spec(_yard_rows({Vector2i(3, 2): "^"}), [Vector2i(2, 2)])
	assert_true(str(ArenaRules.placement_problems(crowded, ArenaGrid.from_spec(crowded))).contains("right beside the player spawn"), "a spike next to a player spawn is rejected")
	var low := _yard_spec(_yard_rows({Vector2i(5, 8): "#", Vector2i(5, 9): "^"}))
	assert_true(str(ArenaRules.placement_problems(low, ArenaGrid.from_spec(low))).contains("leaves 0 tile(s) above"), "a spike with no room to jump over it is rejected")
	var many := _yard_spec(_yard_rows({
		Vector2i(2, 9): "^", Vector2i(3, 9): "^", Vector2i(4, 9): "^", Vector2i(5, 9): "^", Vector2i(6, 9): "^",
		Vector2i(7, 9): "^", Vector2i(8, 9): "^", Vector2i(9, 9): "^", Vector2i(2, 8): "^",
	}))
	assert_true(str(ArenaRules.placement_problems(many, ArenaGrid.from_spec(many))).contains("permanent spikes (at most"), "more than eight permanent spikes are rejected")
	var timed := _yard_spec(_yard_rows({Vector2i(2, 9): "T", Vector2i(3, 9): "T"}))
	var timed_grid := ArenaGrid.from_spec(timed)
	assert_eq(ArenaRules.placement_problems(timed, timed_grid).size(), 0, "timed spikes are exempt from the permanent spike gates")
	assert_true(timed_grid.is_timed(2, 9), "timed spikes are recorded as timed cells")


func test_mirror_flag_and_symmetric_rows() -> void:
	var rows: Array[String] = ["#..#", ".##.", ".##.", "#..#"]
	var spec := _room_spec(rows)
	spec.mirrored = true
	assert_true(spec.is_mirrored(), "symmetric rows count as mirrored")
	assert_false(str(spec.validation_errors()).contains("mirrored"), "a mirrored arena raises no mirror error")
	assert_eq(ArenaRules.mirror_problems(spec, ArenaGrid.from_spec(spec)).size(), 0)
	var skewed := _room_spec(["#..#", ".#..", ".##.", "#..#"])
	skewed.mirrored = true
	assert_false(skewed.is_mirrored())
	assert_true(str(skewed.validation_errors()).contains("mirrored"), "mirrored flag on asymmetric rows is a validation error")
	assert_true(ArenaRules.mirror_problems(skewed, ArenaGrid.from_spec(skewed)).size() > 0)
	var loose := _room_spec(["#..#", ".#..", ".##.", "#..#"])
	assert_eq(ArenaRules.mirror_problems(loose, ArenaGrid.from_spec(loose)).size(), 0, "asymmetric arenas are allowed when not flagged mirrored")
	var odd := _room_spec(["#.#", ".#.", "#.#"])
	odd.mirrored = true
	assert_false(odd.is_mirrored(), "an odd column count cannot be mirrored")

## Campaign data lives in the reference game's campaign module (not shared).
## Projects without that module skip the campaign-data tests.
