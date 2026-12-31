class_name ArenaBalance
extends RefCounted
## Even-fill gates for free-layout arenas. They stop the two easy shortcuts
## that make an arena feel empty or cheated: stacking everything on one floor
## line and padding the border with thick wall slabs to pass the open-ratio
## gate. The gates read the tile grid only, so authoring, arena-report and
## tests share the same numbers.
##
## - Interior fill: all cells except the outer border ring. Each quadrant of
##   the interior holds between MIN_QUADRANT_FILL and MAX_QUADRANT_FILL of
##   filled tiles, and the spread between its fullest and emptiest quadrant is
##   at most MAX_QUADRANT_SPREAD (structures reach every quadrant alike).
## - No dominant floor or wall: no interior row or column is more than
##   MAX_LINE_FILL filled (no single continuous floor line or thick pillar).
## - Thin edges: the second row in from the top/bottom and the second column
##   in from the left/right stay at or below MAX_SECOND_LAYER filled. The
##   outer ring carries the wrap gaps and corners; the layer behind it should
##   be open play space, not a thick wall.
## - No solid block thicker than MAX_SOLID_BLOCK: no all-filled 3x3 square in
##   the interior.
##
## Arenas opt in with ArenaSpec.balanced = true (Foodball kitchens and new
## free-layout games); mirrored campaign arenas keep their existing gate set.

const MIN_INTERIOR_FILL := 0.20
const MAX_INTERIOR_FILL := 0.46
const MIN_QUADRANT_FILL := 0.14
const MAX_QUADRANT_FILL := 0.50
const MAX_QUADRANT_SPREAD := 0.14
const MAX_LINE_FILL := 0.50
const MAX_SECOND_LAYER := 0.40
const MAX_SOLID_BLOCK := 2


static func _filled(grid: ArenaGrid, col: int, row: int) -> bool:
	return grid.raw_kind(col, row) != TileKind.Kind.EMPTY


## All balance numbers for one arena.
static func report(spec: ArenaSpec, grid: ArenaGrid) -> Dictionary:
	var quadrants: Array[float] = [0.0, 0.0, 0.0, 0.0]
	if spec == null or grid == null or spec.columns < 5 or spec.rows < 5:
		return {"interior_fill": 0.0, "quadrants": quadrants, "quadrant_spread": 0.0,
			"row_max": 0.0, "column_max": 0.0, "second_layer_max": 0.0, "solid_blocks": 0}
	var half_col := int(float(spec.columns) * 0.5)
	var half_row := int(float(spec.rows) * 0.5)
	var counts: Array[int] = [0, 0, 0, 0]
	var totals: Array[int] = [0, 0, 0, 0]
	var interior_filled := 0
	for row in range(1, spec.rows - 1):
		for col in range(1, spec.columns - 1):
			var quadrant := (0 if col < half_col else 1) + (0 if row < half_row else 2)
			totals[quadrant] += 1
			if _filled(grid, col, row):
				counts[quadrant] += 1
				interior_filled += 1
	for index in 4:
		quadrants[index] = float(counts[index]) / float(maxi(totals[index], 1))
	var interior_total := maxi((spec.columns - 2) * (spec.rows - 2), 1)
	var row_max := 0.0
	for row in range(1, spec.rows - 1):
		var count := 0
		for col in range(1, spec.columns - 1):
			if _filled(grid, col, row):
				count += 1
		row_max = maxf(row_max, float(count) / float(spec.columns - 2))
	var column_max := 0.0
	for col in range(1, spec.columns - 1):
		var count := 0
		for row in range(1, spec.rows - 1):
			if _filled(grid, col, row):
				count += 1
		column_max = maxf(column_max, float(count) / float(spec.rows - 2))
	var second_layer := 0.0
	var top_count := 0
	var bottom_count := 0
	for col in spec.columns:
		if _filled(grid, col, 1):
			top_count += 1
		if _filled(grid, col, spec.rows - 2):
			bottom_count += 1
	second_layer = maxf(second_layer, float(top_count) / float(spec.columns))
	second_layer = maxf(second_layer, float(bottom_count) / float(spec.columns))
	var left_count := 0
	var right_count := 0
	for row in spec.rows:
		if _filled(grid, 1, row):
			left_count += 1
		if _filled(grid, spec.columns - 2, row):
			right_count += 1
	second_layer = maxf(second_layer, float(left_count) / float(spec.rows))
	second_layer = maxf(second_layer, float(right_count) / float(spec.rows))
	var blocks := 0
	for row in range(1, spec.rows - 3):
		for col in range(1, spec.columns - 3):
			var full := true
			for dy in 3:
				for dx in 3:
					if not _filled(grid, col + dx, row + dy):
						full = false
						break
				if not full:
					break
			if full:
				blocks += 1
	var fullest := 0.0
	var emptiest := 1.0
	for value: float in quadrants:
		fullest = maxf(fullest, value)
		emptiest = minf(emptiest, value)
	var spread := fullest - emptiest
	return {"interior_fill": float(interior_filled) / float(interior_total),
		"quadrants": quadrants, "quadrant_spread": spread,
		"row_max": row_max, "column_max": column_max,
		"second_layer_max": second_layer, "solid_blocks": blocks}


## Human-readable gate failures (empty = the fill is spread evenly).
static func problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := PackedStringArray()
	if spec == null or grid == null:
		return errors
	var info := report(spec, grid)
	var interior := float(info["interior_fill"])
	if interior < MIN_INTERIOR_FILL:
		errors.append("too empty inside the border: %.0f%% filled (need at least %.0f%%; spread structures across the play space)" % [interior * 100.0, MIN_INTERIOR_FILL * 100.0])
	elif interior > MAX_INTERIOR_FILL:
		errors.append("too crammed inside the border: %.0f%% filled (at most %.0f%%)" % [interior * 100.0, MAX_INTERIOR_FILL * 100.0])
	var quadrants: Array = info["quadrants"] as Array
	for index in 4:
		var share := float(quadrants[index])
		if share < MIN_QUADRANT_FILL:
			errors.append("quadrant %d is nearly empty: %.0f%% filled (need at least %.0f%%; spread structures across every quadrant)" % [index + 1, share * 100.0, MIN_QUADRANT_FILL * 100.0])
		elif share > MAX_QUADRANT_FILL:
			errors.append("quadrant %d is too crowded: %.0f%% filled (at most %.0f%%)" % [index + 1, share * 100.0, MAX_QUADRANT_FILL * 100.0])
	if float(info["quadrant_spread"]) > MAX_QUADRANT_SPREAD:
		errors.append("quadrants are out of balance: %.0f%% spread between fullest and emptiest (at most %.0f%%)" % [float(info["quadrant_spread"]) * 100.0, MAX_QUADRANT_SPREAD * 100.0])
	if float(info["row_max"]) > MAX_LINE_FILL:
		errors.append("one row holds %.0f%% of the arena (at most %.0f%%; no single floor line)" % [float(info["row_max"]) * 100.0, MAX_LINE_FILL * 100.0])
	if float(info["column_max"]) > MAX_LINE_FILL:
		errors.append("one column holds %.0f%% of the arena (at most %.0f%%; no thick pillar)" % [float(info["column_max"]) * 100.0, MAX_LINE_FILL * 100.0])
	if float(info["second_layer_max"]) > MAX_SECOND_LAYER:
		errors.append("a thick wall slab sits behind the border: the second layer is %.0f%% filled (at most %.0f%%; keep walls one tile thick)" % [float(info["second_layer_max"]) * 100.0, MAX_SECOND_LAYER * 100.0])
	if int(info["solid_blocks"]) > 0:
		errors.append("%d solid 3x3 block(s) inside the play space (blocks may be at most %dx%d)" % [int(info["solid_blocks"]), MAX_SOLID_BLOCK, MAX_SOLID_BLOCK])
	return errors


static func summary_line(info: Dictionary) -> String:
	var quadrants: Array = info["quadrants"] as Array
	return "fill %.0f%%  quadrants %.0f/%.0f/%.0f/%.0f%%  row %.0f%%  col %.0f%%  edge %.0f%%  blocks %d" % [
		float(info["interior_fill"]) * 100.0,
		float(quadrants[0]) * 100.0, float(quadrants[1]) * 100.0,
		float(quadrants[2]) * 100.0, float(quadrants[3]) * 100.0,
		float(info["row_max"]) * 100.0, float(info["column_max"]) * 100.0,
		float(info["second_layer_max"]) * 100.0, int(info["solid_blocks"]),
	]
