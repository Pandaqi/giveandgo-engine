class_name PathGrid
extends RefCounted
## Dynamic tile navigation on any ArenaGrid, for 2D platforming worlds: it
## treats every open cell as walkable, so agents can walk, hop up a ledge or
## drop down anywhere in the room (no floor-only restriction). `find_cells`
## returns the shortest 4-neighbour route as cells; `find_steps` and
## `find_path` return tile-centre waypoints with a step kind (&"walk",
## &"hop", &"drop") so a follower can play the jump or fall.

const NONE := Vector2i(-9999, -9999)
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const STEP_WALK := &"walk"
const STEP_HOP := &"hop"
const STEP_DROP := &"drop"

var grid: ArenaGrid
var columns: int = 0
var rows: int = 0
var tile_size: int = 32


func setup(arena_grid: ArenaGrid) -> void:
	grid = arena_grid
	columns = grid.columns if grid != null else 0
	rows = grid.rows if grid != null else 0
	tile_size = grid.tile_size if grid != null else 32


func cell_of(point: Vector2) -> Vector2i:
	var ts := float(maxi(tile_size, 1))
	return Vector2i(int(floor(point.x / ts)), int(floor(point.y / ts)))


func center_of(cell: Vector2i) -> Vector2:
	var ts := float(maxi(tile_size, 1))
	return Vector2((float(cell.x) + 0.5) * ts, (float(cell.y) + 0.5) * ts)


func in_bounds(cell: Vector2i) -> bool:
	return grid != null and cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows


func is_open(cell: Vector2i) -> bool:
	if not in_bounds(cell):
		return false
	return grid.raw_kind(cell.x, cell.y) == TileKind.Kind.EMPTY


## Closest open cell around `cell` (spiral rings, nearest first), or NONE.
func nearest_open(cell: Vector2i, radius: int = 4) -> Vector2i:
	if is_open(cell):
		return cell
	for r in range(1, maxi(radius, 0) + 1):
		var best := NONE
		var best_distance := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var probe := Vector2i(cell.x + dx, cell.y + dy)
				if not is_open(probe):
					continue
				var distance := float(dx * dx + dy * dy)
				if distance < best_distance:
					best = probe
					best_distance = distance
		if best != NONE:
			return best
	return NONE


## Shortest route from one cell to another through open cells. Empty when the
## two cells are the same, out of reach or either end has no open cell near.
func find_cells(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if grid == null:
		return out
	var start := from_cell if is_open(from_cell) else nearest_open(from_cell)
	var goal := to_cell if is_open(to_cell) else nearest_open(to_cell)
	if start == NONE or goal == NONE or start == goal:
		return out
	var prev: Dictionary = {start: start}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size() and not prev.has(goal):
		var cell: Vector2i = queue[head]
		head += 1
		for step in DIRS:
			var next := Vector2i(cell.x + step.x, cell.y + step.y)
			if prev.has(next) or not is_open(next):
				continue
			prev[next] = cell
			queue.append(next)
	if not prev.has(goal):
		return out
	var cells: Array[Vector2i] = []
	var cursor := goal
	while cursor != start:
		cells.append(cursor)
		cursor = prev[cursor] as Vector2i
	cells.reverse()
	out.assign(cells)
	return out


## Route from point to point as waypoints: each step has `cell`, `position`
## (tile centre) and `kind` (&"walk", &"hop" up or &"drop" down). Empty when
## unreachable; `route_or_direct` always returns a usable single step.
func find_steps(from_point: Vector2, to_point: Vector2, direct_fallback: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from_cell := cell_of(from_point)
	var to_cell := cell_of(to_point)
	var start := from_cell if is_open(from_cell) else nearest_open(from_cell)
	var goal := to_cell if is_open(to_cell) else nearest_open(to_cell)
	var cells := find_cells(from_cell, to_cell)
	if cells.is_empty():
		if direct_fallback:
			out.append({"cell": to_cell, "position": to_point, "kind": STEP_WALK})
		elif start == goal and start != NONE and to_point != from_point:
			out.append({"cell": goal, "position": center_of(goal), "kind": STEP_WALK})
		return out
	var previous := start
	for cell in cells:
		out.append({"cell": cell, "position": center_of(cell), "kind": step_kind(previous, cell)})
		previous = cell
	return out


## Waypoints only (tile centres), keeping the old path shape.
func find_path(from_point: Vector2, to_point: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for step in find_steps(from_point, to_point):
		out.append(step["position"] as Vector2)
	return out


## How a move from one cell to the next reads on a side view.
static func step_kind(from_cell: Vector2i, to_cell: Vector2i) -> StringName:
	if to_cell.y < from_cell.y:
		return STEP_HOP
	if to_cell.y > from_cell.y:
		return STEP_DROP
	return STEP_WALK


## Number of open cells reachable from `from_point` (connectivity check).
func reachable_count(from_point: Vector2) -> int:
	if grid == null:
		return 0
	var start := nearest_open(cell_of(from_point))
	if start == NONE:
		return 0
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for step in DIRS:
			var next := Vector2i(cell.x + step.x, cell.y + step.y)
			if seen.has(next) or not is_open(next):
				continue
			seen[next] = true
			queue.append(next)
	return seen.size()
