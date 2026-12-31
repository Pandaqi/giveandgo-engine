class_name PlacementSolver
extends RefCounted
## Pure placement queries on a tile arena: is the footprint open, is there a
## floor below us and do we need one, does the thing touch a wall or ceiling,
## and where is the best nearby spot that satisfies a PlacementRule. No nodes,
## so every check runs in authoring, tests and live tools alike.


const NONE := Vector2i(-9999, -9999)


static func is_none(cell: Vector2i) -> bool:
	return cell == NONE


static func in_bounds(grid: ArenaGrid, cell: Vector2i) -> bool:
	if grid == null:
		return false
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid.columns and cell.y < grid.rows


static func is_open_cell(grid: ArenaGrid, cell: Vector2i) -> bool:
	if not in_bounds(grid, cell):
		return false
	return grid.raw_kind(cell.x, cell.y) == TileKind.Kind.EMPTY


## True when at least one column of the footprint has a solid tile directly
## below it. Timed spikes count as floor (they are solid while retracted).
static func floor_below(grid: ArenaGrid, cell: Vector2i, size: Vector2i = Vector2i.ONE) -> bool:
	if grid == null:
		return false
	var row := cell.y + maxi(size.y, 1)
	if row < 0 or row >= grid.rows:
		return false
	for dx in maxi(size.x, 1):
		var col := cell.x + dx
		if col < 0 or col >= grid.columns:
			continue
		if grid.raw_is_solid(col, row):
			return true
	return false


## True when a solid tile touches the footprint on an allowed wall side.
static func touches_wall(grid: ArenaGrid, cell: Vector2i, size: Vector2i, mask: int) -> bool:
	if grid == null:
		return false
	var width := maxi(size.x, 1)
	var height := maxi(size.y, 1)
	if mask & PlacementRule.WALL_LEFT:
		for dy in height:
			if _solid_at(grid, cell.x - 1, cell.y + dy):
				return true
	if mask & PlacementRule.WALL_RIGHT:
		for dy in height:
			if _solid_at(grid, cell.x + width, cell.y + dy):
				return true
	if mask & PlacementRule.WALL_TOP:
		for dx in width:
			if _solid_at(grid, cell.x + dx, cell.y - 1):
				return true
	if mask & PlacementRule.WALL_BOTTOM:
		for dx in width:
			if _solid_at(grid, cell.x + dx, cell.y + height):
				return true
	return false


static func ceiling_above(grid: ArenaGrid, cell: Vector2i, size: Vector2i = Vector2i.ONE) -> bool:
	return touches_wall(grid, cell, size, PlacementRule.WALL_TOP)


static func _solid_at(grid: ArenaGrid, col: int, row: int) -> bool:
	if col < 0 or row < 0 or col >= grid.columns or row >= grid.rows:
		return false
	return grid.raw_is_solid(col, row)


## Support problems for one cell: empty when the rule is satisfied. The floor
## is checked strictly when `needs_floor` is true; otherwise any enabled
## support (floor, wall, ceiling) counts. `needs_support = false` skips it.
static func support_problems(grid: ArenaGrid, cell: Vector2i, rule: PlacementRule) -> Array[String]:
	var out: Array[String] = []
	if grid == null or rule == null or not rule.needs_support:
		return out
	var size := Vector2i(maxi(rule.size.x, 1), maxi(rule.size.y, 1))
	var on_floor := floor_below(grid, cell, size)
	if rule.needs_floor:
		if not on_floor:
			out.append("no floor below")
		return out
	if on_floor:
		return out
	if rule.wall_hang and touches_wall(grid, cell, size, rule.wall_mask):
		return out
	if rule.ceiling_hang and ceiling_above(grid, cell, size):
		return out
	out.append("needs floor, wall or ceiling support")
	return out


## Every problem that stops `rule` from being placed at `cell`: footprint
## outside the arena or blocked, then missing support. Empty means valid.
static func problems(grid: ArenaGrid, cell: Vector2i, rule: PlacementRule) -> Array[String]:
	var out: Array[String] = []
	if grid == null or rule == null:
		out.append("missing arena or rule")
		return out
	var size := Vector2i(maxi(rule.size.x, 1), maxi(rule.size.y, 1))
	for dy in size.y:
		for dx in size.x:
			var probe := Vector2i(cell.x + dx, cell.y + dy)
			if not in_bounds(grid, probe):
				if not out.has("outside arena"):
					out.append("outside arena")
			elif rule.clear_footprint and grid.raw_kind(probe.x, probe.y) != TileKind.Kind.EMPTY:
				if not out.has("blocked cell"):
					out.append("blocked cell")
	out.append_array(support_problems(grid, cell, rule))
	return out


static func fits(grid: ArenaGrid, cell: Vector2i, rule: PlacementRule) -> bool:
	return problems(grid, cell, rule).is_empty()


## Higher is better: floor support beats hanging, hanging beats floating.
static func quality(grid: ArenaGrid, cell: Vector2i, rule: PlacementRule) -> int:
	if grid == null or rule == null:
		return 0
	var size := Vector2i(maxi(rule.size.x, 1), maxi(rule.size.y, 1))
	var score := 0
	if floor_below(grid, cell, size):
		score += 4
	if touches_wall(grid, cell, size, PlacementRule.WALL_ANY):
		score += 2
	if ceiling_above(grid, cell, size):
		score += 1
	if not support_problems(grid, cell, rule).is_empty():
		score -= 100
	return score


## True when a footprint at `cell` overlaps any blocked cell.
static func overlaps_blocked(cell: Vector2i, size: Vector2i, blocked: Dictionary) -> bool:
	if blocked.is_empty():
		return false
	var width := maxi(size.x, 1)
	var height := maxi(size.y, 1)
	for dy in height:
		for dx in width:
			if blocked.has(Vector2i(cell.x + dx, cell.y + dy)):
				return true
	return false


## Best valid cell near `origin`: nearest first (spiral rings), then the
## higher quality spot. `blocked` maps cells already taken to true.
static func find(grid: ArenaGrid, origin: Vector2i, rule: PlacementRule, blocked: Dictionary = {},
		max_radius: int = 12) -> Vector2i:
	if grid == null or rule == null:
		return NONE
	var size := Vector2i(maxi(rule.size.x, 1), maxi(rule.size.y, 1))
	for radius in range(0, maxi(max_radius, 0) + 1):
		var best := NONE
		var best_distance := INF
		var best_quality := -9999
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var cell := Vector2i(origin.x + dx, origin.y + dy)
				if not fits(grid, cell, rule) or overlaps_blocked(cell, size, blocked):
					continue
				var distance := float(dx * dx + dy * dy)
				var spot_quality := quality(grid, cell, rule)
				if distance < best_distance or (distance == best_distance and spot_quality > best_quality):
					best = cell
					best_distance = distance
					best_quality = spot_quality
		if best != NONE:
			return best
	return NONE
