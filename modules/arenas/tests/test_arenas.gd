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


func test_campaign_arenas_are_valid_and_wrap() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null, "campaign data loads")
	if campaign == null:
		return
	assert_true(campaign.level_count() >= 1, "campaign has arenas")
	for index in campaign.level_count():
		var level := campaign.levels[index]
		assert_true(level != null)
		var arena := level.arena
		if arena == null:
			fail("level %d has no arena" % index)
			continue
		assert_true(arena.is_valid(), "arena %d valid: %s" % [index, str(arena.validation_errors())])
		assert_true(arena.wrap_horizontal and arena.wrap_vertical, "campaign arena %d wraps both ways" % index)
		assert_true(arena.theme != null and arena.theme.atlas != null and arena.theme.background != null, "arena %d has a theme with art" % index)
		assert_eq(arena.columns, 32, "campaign arenas are the tight 32x18 size")
		assert_eq(arena.rows, 18)


func test_campaign_arenas_are_walled_with_a_few_wrap_openings() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null)
	if campaign == null:
		return
	for index in campaign.level_count():
		var level := campaign.levels[index]
		if level == null or level.arena == null:
			continue
		var arena := level.arena
		var grid := ArenaGrid.from_spec(arena)
		assert_eq(ArenaRules.gap_problems(arena, grid).size(), 0, "arena %d passes the edge gap gate: %s" % [index + 1, str(ArenaRules.gap_problems(arena, grid))])
		var gaps := ArenaRules.edge_gaps(arena, grid)
		var h_gaps: Array = gaps["horizontal"]
		var v_gaps: Array = gaps["vertical"]
		assert_true(h_gaps.size() >= ArenaRules.MIN_GAPS_PER_AXIS and h_gaps.size() <= ArenaRules.MAX_GAPS_PER_AXIS, "arena %d has 1..3 horizontal wrap gaps (%d)" % [index + 1, h_gaps.size()])
		assert_true(v_gaps.size() >= ArenaRules.MIN_GAPS_PER_AXIS and v_gaps.size() <= ArenaRules.MAX_GAPS_PER_AXIS, "arena %d has 1..3 vertical wrap gaps (%d)" % [index + 1, v_gaps.size()])
		var opening_tiles := 0
		for gap: Vector2i in h_gaps + v_gaps:
			opening_tiles += gap.y * 2
		assert_true(opening_tiles <= 32, "arena %d has only a few wrap opening tiles (%d)" % [index + 1, opening_tiles])
		var solid_border := 0
		var border_total := arena.columns * 2 + arena.rows * 2
		for col in arena.columns:
			if grid.is_solid(col, 0):
				solid_border += 1
			if grid.is_solid(col, arena.rows - 1):
				solid_border += 1
		for row in arena.rows:
			if grid.is_solid(0, row):
				solid_border += 1
			if grid.is_solid(arena.columns - 1, row):
				solid_border += 1
		assert_eq(solid_border, border_total - opening_tiles, "arena %d border is solid except its wrap gaps (%d of %d border tiles solid)" % [index + 1, solid_border, border_total])
		for wave in level.waves:
			for entry in wave.spawns:
				assert_true(entry.spawn_id >= -1 and entry.spawn_id < arena.enemy_spawns.size(), "wave spawn ids point into the arena spawn list")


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


func test_campaign_enemy_spawns_clear_walls_and_players() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null)
	if campaign == null:
		return
	var widest := Vector2(20.0, 18.0)
	var ts := 32.0
	for index in campaign.level_count():
		var level := campaign.levels[index]
		if level == null or level.arena == null:
			continue
		var arena := level.arena
		var grid := ArenaGrid.from_spec(arena)
		for point in arena.enemy_spawns:
			var settled := TileMover.depenetrate(grid, point, widest)
			assert_true(absf(settled.x - point.x) <= 0.01 and settled.y <= point.y + 0.01, "level %d enemy spawn %s clears walls" % [index + 1, str(point)])
			for player_point in arena.player_spawns:
				var ecol := int(floor(point.x / ts))
				var erow := int(floor(point.y / ts))
				var pcol := int(floor(player_point.x / ts))
				var prow := int(floor(player_point.y / ts))
				var half_cols := floori(arena.columns * 0.5)
				var half_rows := floori(arena.rows * 0.5)
				var dx := absi(posmod(ecol - pcol + half_cols, arena.columns) - half_cols)
				var dy := absi(posmod(erow - prow + half_rows, arena.rows) - half_rows)
				assert_true(maxi(dx, dy) >= 3, "level %d enemy spawn %s is 3+ tiles from player spawn %s" % [index + 1, str(point), str(player_point)])


func test_campaign_arenas_have_no_bottomless_columns() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null)
	if campaign == null:
		return
	for index in campaign.level_count():
		var level := campaign.levels[index]
		if level == null or level.arena == null:
			continue
		var grid := ArenaGrid.from_spec(level.arena)
		for col in grid.columns:
			var has_floor := false
			for row in grid.rows:
				var kind := grid.cell_kind(col, row)
				if kind == TileKind.Kind.SOLID or kind == TileKind.Kind.BOUNCY:
					has_floor = true
					break
			assert_true(has_floor, "level %d column %d has a solid tile (no endless fall shaft)" % [index + 1, col])


func test_campaign_arenas_pass_design_gates() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null)
	if campaign == null:
		return
	for index in campaign.level_count():
		var level := campaign.levels[index]
		if level == null or level.arena == null:
			continue
		var arena := level.arena
		var grid := ArenaGrid.from_spec(arena)
		var label := "arena %d (%s)" % [index + 1, arena.display_name]
		var gap_errors := ArenaRules.gap_problems(arena, grid)
		assert_eq(gap_errors.size(), 0, "%s passes the edge gap gate: %s" % [label, str(gap_errors)])
		var gaps := ArenaRules.edge_gaps(arena, grid)
		var horizontal: Array = gaps["horizontal"]
		var vertical: Array = gaps["vertical"]
		assert_true(horizontal.size() >= 1 and horizontal.size() <= ArenaRules.MAX_GAPS_PER_AXIS, "%s has 1..3 horizontal edge gaps (%d)" % [label, horizontal.size()])
		assert_true(vertical.size() >= 1 and vertical.size() <= ArenaRules.MAX_GAPS_PER_AXIS, "%s has 1..3 vertical edge gaps (%d)" % [label, vertical.size()])
		for gap: Vector2i in horizontal + vertical:
			assert_true(gap.y >= ArenaRules.MIN_GAP and gap.y <= ArenaRules.MAX_GAP, "%s edge gap %s is 2..4 tiles" % [label, str(gap)])
		assert_true(arena.mirrored and arena.is_mirrored(), "%s is marked mirrored and its halves match" % label)
		assert_eq(ArenaRules.mirror_problems(arena, grid).size(), 0, "%s passes the mirror gate" % label)
		assert_eq(ArenaRules.ratio_problems(arena, grid).size(), 0, "%s open ratio %.2f is in range" % [label, ArenaRules.open_ratio(arena, grid)])
		var info := ArenaRules.analyze(arena, grid)
		assert_eq((info["reached"] as Dictionary).size(), (info["anchors"] as Dictionary).size(), "%s clearance graph is fully connected" % label)
	var first := campaign.levels[0].arena
	assert_eq(first.display_name, "Mossy Ruins")
	assert_true(first.tight, "arena 1 is the tight reference arena")
	var first_grid := ArenaGrid.from_spec(first)
	assert_true(ArenaRules.open_ratio(first, first_grid) <= ArenaRules.TIGHT_OPEN_RATIO, "arena 1 stays at or below the tight open ratio")
	var first_gaps := ArenaRules.edge_gaps(first, first_grid)
	assert_eq((first_gaps["horizontal"] as Array).size(), 1, "arena 1 has a single simple side wrap gap")
	assert_eq((first_gaps["vertical"] as Array).size(), 1, "arena 1 has a single simple top/bottom wrap shaft")
	# Later arenas stay modest too: never more than two gaps per axis, and the
	# total gap count grows only gradually across the campaign.
	var previous_total := 2
	for index in range(1, campaign.level_count()):
		var level := campaign.levels[index]
		if level == null or level.arena == null:
			continue
		var grid := ArenaGrid.from_spec(level.arena)
		var gaps := ArenaRules.edge_gaps(level.arena, grid)
		var h_count: int = (gaps["horizontal"] as Array).size()
		var v_count: int = (gaps["vertical"] as Array).size()
		# Early arenas stay simple; only the late full-climb arenas (4-5) may use
		# the maximum of three shafts on an axis.
		var per_axis_limit := 2 if index <= 2 else ArenaRules.MAX_GAPS_PER_AXIS
		assert_true(h_count <= per_axis_limit, "arena %d stays within %d horizontal gaps (%d)" % [index + 1, per_axis_limit, h_count])
		assert_true(v_count <= per_axis_limit, "arena %d stays within %d vertical gaps (%d)" % [index + 1, per_axis_limit, v_count])
		var total := h_count + v_count
		assert_true(total <= previous_total + 2, "arena %d adds at most two wrap points over the previous arena (%d vs %d)" % [index + 1, total, previous_total])
		previous_total = maxi(previous_total, total)


func test_arena_scale_grows_arenas_for_more_players() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null, "campaign data loads")
	if campaign == null:
		return
	for index in campaign.level_count():
		var base := campaign.levels[index].arena
		if base == null:
			continue
		assert_eq(ArenaScale.scaled(base, 0), base, "zero steps keeps the base arena")
		assert_eq(ArenaScale.scaled(base, -2), base, "negative steps keep the base arena")
		var grown := ArenaScale.scaled(base, 1)
		assert_ne(grown, base, "level %d arena grows for 3+ players" % (index + 1))
		assert_eq(grown.columns, 36, "one step adds 4 columns")
		assert_eq(grown.rows, 20, "one step adds 2 rows")
		assert_true(grown.mirrored and grown.is_mirrored(), "grown arena stays mirrored")
		assert_true(grown.is_valid(), "grown arena is valid: %s" % str(grown.validation_errors()))
		var errors := ArenaRules.design_problems(grown, ArenaGrid.from_spec(grown))
		assert_eq(errors.size(), 0, "grown arena passes every design gate: %s" % str(errors))
		assert_eq(grown.player_spawns.size(), base.player_spawns.size(), "every player spawn is kept")
		var grown_grid := ArenaGrid.from_spec(grown)
		for point in grown.player_spawns:
			assert_true(point.x > 0.0 and point.x < grown.size_px().x and point.y > 0.0 and point.y < grown.size_px().y, "spawn stays inside the grown arena")
		for key: String in ["player_spawns", "ball_spawns", "enemy_spawns"]:
			for point: Vector2 in grown.get(key):
				var cell := ArenaRules.cell_of(grown, point)
				assert_eq(grown_grid.raw_kind(posmod(cell.x, grown.columns), posmod(cell.y, grown.rows)), TileKind.Kind.EMPTY, "level %d grown %s at cell %s sits in open air" % [index + 1, key, str(cell)])
		var goal_point := ArenaScale.map_base_point(grown, Vector2(16.0 * 32.0 + 16.0, 4.0 * 32.0 + 16.0))
		assert_true(goal_point.x > 0.0 and goal_point.x < grown.size_px().x and goal_point.y > 0.0 and goal_point.y < grown.size_px().y, "goal maps inside the grown arena")
		assert_eq(base.columns, 32, "base arena stays 32 wide")
		assert_eq(base.rows, 18, "base arena stays 18 tall")
		assert_true(base.column_map.is_empty(), "base arena has no growth map")
		for col in base.columns:
			assert_eq(grown.column_map[col] + grown.column_map[base.columns - 1 - col], grown.columns - 1, "level %d column map keeps mirrors aligned" % (index + 1))
		for goal in campaign.levels[index].goals:
			var goal_cell := ArenaRules.cell_of(grown, ArenaScale.map_base_point(grown, goal.position))
			assert_eq(grown_grid.raw_kind(posmod(goal_cell.x, grown.columns), posmod(goal_cell.y, grown.rows)), TileKind.Kind.EMPTY, "level %d mapped goal stays in open air" % (index + 1))
		for steps: int in [2, 3]:
			var more := ArenaScale.scaled(base, steps)
			assert_eq(ArenaRules.design_problems(more, ArenaGrid.from_spec(more)).size(), 0, "level %d arena stays legal at %d steps" % [index + 1, steps])
			var more_grid := ArenaGrid.from_spec(more)
			for key: String in ["player_spawns", "ball_spawns", "enemy_spawns"]:
				for point: Vector2 in more.get(key):
					var cell := ArenaRules.cell_of(more, point)
					assert_eq(more_grid.raw_kind(posmod(cell.x, more.columns), posmod(cell.y, more.rows)), TileKind.Kind.EMPTY, "level %d %d-step %s at %s is in open air" % [index + 1, steps, key, str(cell)])
	var first := campaign.levels[0].arena
	var three := ArenaScale.scaled(first, 3)
	assert_true(three.rows >= 20, "repeated steps grow the arena where gates allow")
	assert_eq(ArenaRules.design_problems(three, ArenaGrid.from_spec(three)).size(), 0, "three-step arena still passes every gate")
	var again := ArenaScale.scaled(first, 3)
	assert_eq(three.columns, again.columns, "scaling is deterministic")
	assert_eq(three.solid_rows, again.solid_rows, "scaling produces the same map every time")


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
