class_name ArenaRules
extends RefCounted
## Objective arena gates shared by authoring, the level-select preview and the
## tests. Nothing here knows about themes or waves: it only reads the tile grid.
##
## Edge gaps: every wrapping arena must have 1..3 usable wrap gaps per axis
## (horizontal = left/right edge, vertical = top/bottom edge; one is the
## standard for simple arenas such as the first level, three is the maximum
## for arenas that really need it). A gap is a run of 2..4 tiles that is open
## on both opposite edges with one tile of open air behind it, so the heaviest
## ball and the player always fit. Any other open edge tile is an error, a gap
## may not reach an arena corner (corners stay walled).
## Gap depth: after wrapping in at the edge, a body must be able to leave the
## gap lane (turn up/down for a side gap, left/right for a top/bottom gap)
## within MAX_GAP_DEPTH tiles; a longer narrow tunnel feels constricting.
## Mirroring: an arena marked `mirrored` must have identical cells in the left
## and right half (col c == col columns-1-c).
## Open ratio: the share of empty tiles must be at least MIN_OPEN_RATIO and at
## most ABSOLUTE_MAX_OPEN_RATIO (no near-empty boxes). Arenas marked `tight`
## (the Towerfall-like carved ones) must stay at or below TIGHT_OPEN_RATIO.
## Clearance graph: 2x2 blocks of empty air are the nodes bodies travel
## between; every node and every named spawn or gate point must join the ball
## spawns through that graph.
## Placement (wrapping arenas): every bouncy pad needs headroom MIN_PAD_HEADROOM
## tiles straight up so it launches somewhere useful, every permanent spike
## leaves MIN_SPIKE_HEADROOM tiles to jump over it and sits at least
## MIN_SPIKE_SPAWN_GAP tiles (Chebyshev) from every player spawn, and an arena
## holds at most MAX_PERMANENT_SPIKES permanent spikes (use timed 'T' spikes).
## Timed spikes count as filled for every rule here (raw map cells are read).

const MIN_GAP := 2
const MAX_GAP := 4
const MIN_GAPS_PER_AXIS := 1
const MAX_GAPS_PER_AXIS := 3
## Tiles a body may travel through a gap lane before it can turn into open air.
const MAX_GAP_DEPTH := 3
const MIN_OPEN_RATIO := 0.38
const TIGHT_OPEN_RATIO := 0.62
const ABSOLUTE_MAX_OPEN_RATIO := 0.78
const MIN_PAD_HEADROOM := 5
const MIN_SPIKE_HEADROOM := 2
const MIN_SPIKE_SPAWN_GAP := 2
const MAX_PERMANENT_SPIKES := 8


# --- Edge gaps ---------------------------------------------------------------

static func _empty(grid: ArenaGrid, col: int, row: int) -> bool:
	return grid.raw_kind(col, row) == TileKind.Kind.EMPTY


## True when the edge tile at `index` on the given axis is a usable gap tile:
## open on both opposite edges, with one tile of open air behind it.
static func edge_open(spec: ArenaSpec, grid: ArenaGrid, horizontal: bool, index: int) -> bool:
	if horizontal:
		return _empty(grid, 0, index) and _empty(grid, 1, index) \
			and _empty(grid, spec.columns - 1, index) and _empty(grid, spec.columns - 2, index)
	return _empty(grid, index, 0) and _empty(grid, index, 1) \
		and _empty(grid, index, spec.rows - 1) and _empty(grid, index, spec.rows - 2)


static func _edge_touched(grid: ArenaGrid, horizontal: bool, index: int, spec: ArenaSpec) -> bool:
	if horizontal:
		return not grid.is_solid(0, index) or not grid.is_solid(spec.columns - 1, index)
	return not grid.is_solid(index, 0) or not grid.is_solid(index, spec.rows - 1)


## Contiguous runs of true flags on a looped edge, as (start, length).
static func _runs(flags: Array[bool]) -> Array[Vector2i]:
	var count := flags.size()
	var out: Array[Vector2i] = []
	var open_total := 0
	for flag in flags:
		if flag:
			open_total += 1
	if open_total == 0:
		return out
	if open_total == count:
		out.append(Vector2i(0, count))
		return out
	var start := 0
	while start < count and flags[start]:
		start += 1
	var index := 0
	while index < count:
		if not flags[posmod(start + index, count)]:
			index += 1
			continue
		var length := 0
		while length < count and flags[posmod(start + index + length, count)]:
			length += 1
		out.append(Vector2i(posmod(start + index, count), length))
		index += length
	return out


## Usable edge gap runs: {"horizontal": [(start_row, tiles)], "vertical": [(start_col, tiles)]}.
static func edge_gaps(spec: ArenaSpec, grid: ArenaGrid) -> Dictionary:
	var h_flags: Array[bool] = []
	for row in spec.rows:
		h_flags.append(edge_open(spec, grid, true, row))
	var v_flags: Array[bool] = []
	for col in spec.columns:
		v_flags.append(edge_open(spec, grid, false, col))
	return {"horizontal": _runs(h_flags), "vertical": _runs(v_flags)}


static func gap_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := PackedStringArray()
	if spec.columns <= 0 or spec.rows <= 0:
		return errors
	var gaps := edge_gaps(spec, grid)
	var axes: Array[Dictionary] = [
		{"name": "horizontal", "wraps": spec.wrap_horizontal, "gaps": gaps["horizontal"], "unit": "row", "count": spec.rows},
		{"name": "vertical", "wraps": spec.wrap_vertical, "gaps": gaps["vertical"], "unit": "col", "count": spec.columns},
	]
	for axis in axes:
		var list: Array = axis["gaps"]
		var horizontal := str(axis["name"]) == "horizontal"
		var index_count := int(axis["count"])
		for index in index_count:
			if _edge_touched(grid, horizontal, index, spec) and not edge_open(spec, grid, horizontal, index):
				errors.append("%s edge opening at %s %d is not a usable gap (needs 2+ tiles, open air behind it and a matching gap on the other side)" % [axis["name"], axis["unit"], index])
		if not bool(axis["wraps"]):
			if not list.is_empty():
				errors.append("%s edge has an opening but that axis does not wrap" % axis["name"])
			continue
		if list.is_empty() or list.size() < MIN_GAPS_PER_AXIS:
			errors.append("wrapping arena has %d %s edge gap(s) (need %d..%d)" % [list.size(), axis["name"], MIN_GAPS_PER_AXIS, MAX_GAPS_PER_AXIS])
			continue
		if list.size() > MAX_GAPS_PER_AXIS:
			errors.append("%d %s edge gaps (at most %d)" % [list.size(), axis["name"], MAX_GAPS_PER_AXIS])
		for gap: Vector2i in list:
			if gap.y < MIN_GAP or gap.y > MAX_GAP:
				errors.append("%s gap at %s %d is %d tiles (need %d..%d)" % [axis["name"], axis["unit"], gap.x, gap.y, MIN_GAP, MAX_GAP])
			for step in gap.y:
				var at := posmod(gap.x + step, index_count)
				if at == 0 or at == index_count - 1:
					errors.append("%s gap at %s %d reaches an arena corner (keep the corners walled)" % [axis["name"], axis["unit"], gap.x])
					break
	return errors


## How many tiles a body travels along a side gap lane from one edge inward
## before a 2x2 patch lets it turn up or down out of the lane. -1 = never.
static func _horizontal_depth_from(grid: ArenaGrid, start_row: int, length: int, from_right: bool) -> int:
	var end_row := start_row + length - 1
	# A 2x2 body fills lane columns c and c+1; the anchor `col` is that left
	# column. Entering from the right edge it sits at columns-2 first.
	for offset in maxi(grid.columns - 1, 1):
		var col := grid.columns - 2 - offset if from_right else offset
		if start_row > 0 and anchor_clear(grid, col, start_row - 1):
			return offset
		if end_row + 1 < grid.rows and anchor_clear(grid, col, end_row):
			return offset
	return -1


## Side gap depth: the slower of the left and right edges, because a body can
## wrap in from either side (equal on mirrored arenas, not on free layouts).
static func _horizontal_depth(grid: ArenaGrid, start_row: int, length: int) -> int:
	var left := _horizontal_depth_from(grid, start_row, length, false)
	var right := _horizontal_depth_from(grid, start_row, length, true)
	return -1 if left < 0 or right < 0 else maxi(left, right)


## Same for a top/bottom gap: rows travelled from either edge inward before the
## lane opens left or right; the slower edge wins.
static func _vertical_depth_from(grid: ArenaGrid, start_col: int, length: int, from_bottom: bool) -> int:
	var end_col := start_col + length - 1
	# The 2x2 body fills lane rows r and r+1; its top row is `row`.
	for offset in maxi(grid.rows - 1, 1):
		var row := grid.rows - 2 - offset if from_bottom else offset
		if start_col > 0 and anchor_clear(grid, start_col - 1, row):
			return offset
		if end_col + 1 < grid.columns and anchor_clear(grid, end_col, row):
			return offset
	return -1


static func _vertical_depth(grid: ArenaGrid, start_col: int, length: int) -> int:
	var top := _vertical_depth_from(grid, start_col, length, false)
	var bottom := _vertical_depth_from(grid, start_col, length, true)
	return -1 if top < 0 or bottom < 0 else maxi(top, bottom)


## Turn depth of every edge gap, in tiles, aligned with edge_gaps().
static func gap_depths(spec: ArenaSpec, grid: ArenaGrid) -> Dictionary:
	var gaps := edge_gaps(spec, grid)
	var h_depths: Array[int] = []
	for gap: Vector2i in gaps["horizontal"]:
		h_depths.append(_horizontal_depth(grid, gap.x, gap.y))
	var v_depths: Array[int] = []
	for gap: Vector2i in gaps["vertical"]:
		v_depths.append(_vertical_depth(grid, gap.x, gap.y))
	return {"horizontal": h_depths, "vertical": v_depths}


## Rejects gaps whose lane stays a narrow tunnel longer than MAX_GAP_DEPTH.
static func gap_depth_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := PackedStringArray()
	if spec.columns <= 0 or spec.rows <= 0:
		return errors
	var gaps := edge_gaps(spec, grid)
	var depths := gap_depths(spec, grid)
	var axes: Array[Dictionary] = [
		{"name": "horizontal", "wraps": spec.wrap_horizontal, "gaps": gaps["horizontal"], "depths": depths["horizontal"], "unit": "row"},
		{"name": "vertical", "wraps": spec.wrap_vertical, "gaps": gaps["vertical"], "depths": depths["vertical"], "unit": "col"},
	]
	for axis in axes:
		if not bool(axis["wraps"]):
			continue
		var list: Array = axis["gaps"]
		var depth_list: Array = axis["depths"]
		for index in list.size():
			var gap: Vector2i = list[index]
			var depth: int = depth_list[index]
			if depth < 0:
				errors.append("%s gap at %s %d never opens into 2x2 clear air (no room to turn after the wrap)" % [axis["name"], axis["unit"], gap.x])
			elif depth > MAX_GAP_DEPTH:
				errors.append("%s gap at %s %d is a %d-tile tunnel before open air (at most %d tiles deep; open up the space behind the wrap)" % [axis["name"], axis["unit"], gap.x, depth, MAX_GAP_DEPTH])
	return errors


# --- Mirroring ---------------------------------------------------------------

## True when the left half equals the mirrored right half (cell for cell).
static func is_mirrored(spec: ArenaSpec, grid: ArenaGrid) -> bool:
	if spec.columns % 2 != 0:
		return false
	for row in spec.rows:
		for col in floori(spec.columns * 0.5):
			if grid.raw_kind(col, row) != grid.raw_kind(spec.columns - 1 - col, row):
				return false
	return true


static func mirror_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := PackedStringArray()
	if not spec.mirrored:
		return errors
	if spec.columns % 2 != 0:
		errors.append("mirrored arena needs an even column count")
	elif not is_mirrored(spec, grid):
		errors.append("arena is marked mirrored but the right half does not match the left half")
	return errors


# --- Open ratio --------------------------------------------------------------

## Share of empty tiles in the whole arena (0..1). Pads and spikes count as filled.
static func open_ratio(spec: ArenaSpec, grid: ArenaGrid) -> float:
	var total := spec.columns * spec.rows
	if total <= 0:
		return 0.0
	var open := 0
	for row in spec.rows:
		for col in spec.columns:
			if grid.raw_kind(col, row) == TileKind.Kind.EMPTY:
				open += 1
	return float(open) / float(total)


static func ratio_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := PackedStringArray()
	var ratio := open_ratio(spec, grid)
	if ratio < MIN_OPEN_RATIO:
		errors.append("arena is too cramped: %.0f%% open (need at least %.0f%%)" % [ratio * 100.0, MIN_OPEN_RATIO * 100.0])
	elif spec.tight and ratio > TIGHT_OPEN_RATIO:
		errors.append("tight arena is too open: %.0f%% open (at most %.0f%%; erase less)" % [ratio * 100.0, TIGHT_OPEN_RATIO * 100.0])
	elif ratio > ABSOLUTE_MAX_OPEN_RATIO:
		errors.append("arena is mostly empty air: %.0f%% open (at most %.0f%%)" % [ratio * 100.0, ABSOLUTE_MAX_OPEN_RATIO * 100.0])
	return errors


# --- 2x2 clearance graph -----------------------------------------------------

static func anchor_clear(grid: ArenaGrid, col: int, row: int) -> bool:
	for dr in 2:
		for dc in 2:
			var cc := col + dc
			var rr := row + dr
			if cc >= grid.columns:
				if not grid.wrap_x:
					return false
				cc = posmod(cc, grid.columns)
			if rr >= grid.rows:
				if not grid.wrap_y:
					return false
				rr = posmod(rr, grid.rows)
			if grid.raw_kind(cc, rr) != TileKind.Kind.EMPTY:
				return false
	return true


static func anchors(spec: ArenaSpec, grid: ArenaGrid) -> Dictionary:
	var out := {}
	for row in spec.rows:
		for col in spec.columns:
			if anchor_clear(grid, col, row):
				out[Vector2i(col, row)] = true
	return out


static func cell_of(spec: ArenaSpec, point: Vector2) -> Vector2i:
	return Vector2i(int(floor(point.x / float(spec.tile_size))), int(floor(point.y / float(spec.tile_size))))


static func _covers(anchor: Vector2i, cell: Vector2i, columns: int, rows: int) -> bool:
	for dr in 2:
		for dc in 2:
			if posmod(anchor.x + dc, columns) == cell.x and posmod(anchor.y + dr, rows) == cell.y:
				return true
	return false


## Floods the clearance graph from the first ball spawn.
## Returns {"anchors", "reached", "covered"} (dictionaries keyed by Vector2i).
static func analyze(spec: ArenaSpec, grid: ArenaGrid) -> Dictionary:
	var all := anchors(spec, grid)
	var seed_point: Vector2 = spec.ball_spawns[0] if not spec.ball_spawns.is_empty() else spec.center_px()
	var seed_cell := cell_of(spec, seed_point)
	var reached := {}
	var queue: Array[Vector2i] = []
	for anchor: Vector2i in all.keys():
		if _covers(anchor, seed_cell, spec.columns, spec.rows):
			reached[anchor] = true
			queue.append(anchor)
	var head := 0
	while head < queue.size():
		var anchor: Vector2i = queue[head]
		head += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var col: int = anchor.x + step.x
			var row: int = anchor.y + step.y
			if step.x != 0 and (col < 0 or col >= spec.columns):
				if not spec.wrap_horizontal:
					continue
				col = posmod(col, spec.columns)
			if step.y != 0 and (row < 0 or row >= spec.rows):
				if not spec.wrap_vertical:
					continue
				row = posmod(row, spec.rows)
			var next := Vector2i(col, row)
			if all.has(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	var covered := {}
	for anchor: Vector2i in reached.keys():
		for dr in 2:
			for dc in 2:
				covered[Vector2i(posmod(anchor.x + dc, spec.columns), posmod(anchor.y + dr, spec.rows))] = true
	return {"anchors": all, "reached": reached, "covered": covered}


## Human-readable clearance problems: points outside the graph, and any 2x2
## patch of open air cut off from the ball spawns.
static func clearance_problems(spec: ArenaSpec, grid: ArenaGrid, named_points: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	var info := analyze(spec, grid)
	var all: Dictionary = info["anchors"]
	var reached: Dictionary = info["reached"]
	var covered: Dictionary = info["covered"]
	if reached.is_empty():
		result.append("no empty 2x2 tile patch at the ball spawn")
	for point_name: String in named_points.keys():
		for point: Vector2 in named_points[point_name]:
			if not covered.has(cell_of(spec, point)):
				result.append("%s point at %s is not in a 2x2 clear patch joined to the ball spawns" % [point_name, str(point)])
	for anchor: Vector2i in all.keys():
		if not reached.has(anchor):
			result.append("2x2 air pocket at cell (%d,%d) is cut off from the ball spawns" % [anchor.x, anchor.y])
	return result


# --- Placement gates ---------------------------------------------------------

## Tiles of clear air straight above (col, row) up to the first filled cell.
static func headroom(grid: ArenaGrid, col: int, row: int) -> int:
	var clear := 0
	var r := row - 1
	while r >= 0 and grid.raw_kind(col, r) == TileKind.Kind.EMPTY:
		clear += 1
		r -= 1
	return clear


## Tiles between two cells on one axis, honouring wrapping when it is on.
static func _axis_gap(delta: int, count: int, wraps: bool) -> int:
	if count <= 0:
		return absi(delta)
	if wraps:
		var half := floori(float(count) * 0.5)
		return absi(posmod(delta + half, count) - half)
	return absi(delta)


## Bouncy pads must launch into open air, permanent spikes must be jumpable and
## away from player spawns, and the permanent spike count stays small.
static func placement_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := PackedStringArray()
	var spikes := 0
	for row in spec.rows:
		for col in spec.columns:
			var kind := grid.raw_kind(col, row)
			if kind == TileKind.Kind.BOUNCY:
				var clear_above := headroom(grid, col, row)
				if clear_above < MIN_PAD_HEADROOM:
					errors.append("bouncy pad at cell (%d,%d) has only %d tiles of headroom (need %d to launch freely)" % [col, row, clear_above, MIN_PAD_HEADROOM])
			elif kind == TileKind.Kind.SPIKE:
				spikes += 1
				var room := headroom(grid, col, row)
				if room < MIN_SPIKE_HEADROOM:
					errors.append("spike at cell (%d,%d) leaves %d tile(s) above (need %d to jump over it)" % [col, row, room, MIN_SPIKE_HEADROOM])
				for spawn in spec.player_spawns:
					var cell := cell_of(spec, spawn)
					var dx := _axis_gap(cell.x - col, spec.columns, spec.wrap_horizontal)
					var dy := _axis_gap(cell.y - row, spec.rows, spec.wrap_vertical)
					if maxi(dx, dy) < MIN_SPIKE_SPAWN_GAP:
						errors.append("spike at cell (%d,%d) is right beside the player spawn at cell (%d,%d)" % [col, row, cell.x, cell.y])
						break
	if spikes > MAX_PERMANENT_SPIKES:
		errors.append("%d permanent spikes (at most %d: use timed spikes or fewer)" % [spikes, MAX_PERMANENT_SPIKES])
	return errors


# --- Combined report ---------------------------------------------------------

## Every design gate in one list: gaps, mirror, open ratio and, on wrapping
## arenas (campaign and lab), the pad and spike placement gates.
static func design_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := gap_problems(spec, grid)
	errors.append_array(gap_depth_problems(spec, grid))
	errors.append_array(mirror_problems(spec, grid))
	errors.append_array(ratio_problems(spec, grid))
	if spec.wrap_horizontal:
		errors.append_array(placement_problems(spec, grid))
	return errors


## Compact numbers for authoring logs and debug lines.
static func summary(spec: ArenaSpec) -> Dictionary:
	var grid := ArenaGrid.from_spec(spec)
	var gaps := edge_gaps(spec, grid)
	var depths := gap_depths(spec, grid)
	var info := analyze(spec, grid)
	return {
		"open_ratio": open_ratio(spec, grid),
		"horizontal_gaps": gaps["horizontal"],
		"vertical_gaps": gaps["vertical"],
		"horizontal_depths": depths["horizontal"],
		"vertical_depths": depths["vertical"],
		"mirrored": is_mirrored(spec, grid),
		"tight": spec.tight,
		"anchors": (info["anchors"] as Dictionary).size(),
		"reached": (info["reached"] as Dictionary).size(),
	}


static func _max_depth(depths: Array) -> int:
	var worst := 0
	for depth: int in depths:
		if depth < 0:
			return -1
		worst = maxi(worst, depth)
	return worst


static func summary_line(spec: ArenaSpec) -> String:
	var info := summary(spec)
	var horizontal: Array = info["horizontal_gaps"]
	var vertical: Array = info["vertical_gaps"]
	return "open %.0f%%  gaps H%d/V%d  depth H%d/V%d  mirrored %s%s  air %d/%d" % [
		float(info["open_ratio"]) * 100.0,
		horizontal.size(), vertical.size(),
		_max_depth(info["horizontal_depths"]), _max_depth(info["vertical_depths"]),
		"yes" if bool(info["mirrored"]) else "no",
		"  tight" if bool(info["tight"]) else "",
		int(info["reached"]), int(info["anchors"]),
	]
