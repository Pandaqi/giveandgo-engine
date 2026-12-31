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
## This is the free-air graph used by flying or abstract agents; grounded
## agents use `reachable_ground_cells` instead.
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


# --- Grounded platformer routing ---------------------------------------------
# A grounded agent (a customer, a guard, a walking NPC) obeys the arena the
# way a platformer body does: it stands on solid tiles, walks along floors,
# jumps up or across a gap with limited reach and falls off ledges under
# gravity. `find_ground_steps` plans such a route over standing cells only and
# returns `walk`, `hop` and `drop` steps; `PlatformFollower` plays them with
# real gravity arcs so nobody glides through walls or floats to a table.

const GROUND_JUMP_UP := 2
const GROUND_JUMP_SPAN := 3
const GROUND_MAX_DROP := 14
## Jump physics shared by the planner and PlatformFollower: a fixed leap speed
## under gravity. The apex is JUMP_SPEED^2 / (2 * GRAVITY) px, about 2.8 tiles.
const GROUND_JUMP_SPEED := 520.0
const GROUND_JUMP_GRAVITY := 1500.0
const COST_WALK := 1.0
const COST_HOP := 1.6
const COST_DROP := 1.2


## True when a body can stand in `cell`: open air with a solid (or retracted
## timed-spike) tile directly below.
func is_standable(cell: Vector2i) -> bool:
	if not is_open(cell):
		return false
	var below := cell.y + 1
	if grid.wrap_y:
		below = posmod(below, rows)
	elif below < 0 or below >= rows:
		return false
	var kind := grid.raw_kind(cell.x, below)
	return TileKind.is_solid(kind) or kind == TileKind.Kind.TIMED_SPIKE


## Closest standing cell around `cell` (spiral rings, nearest first), or NONE.
func nearest_standable(cell: Vector2i, radius: int = 6) -> Vector2i:
	if is_standable(cell):
		return cell
	for r in range(1, maxi(radius, 0) + 1):
		var best := NONE
		var best_distance := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var probe := Vector2i(cell.x + dx, cell.y + dy)
				if not is_standable(probe):
					continue
				var distance := float(dx * dx + dy * dy)
				if distance < best_distance:
					best = probe
					best_distance = distance
		if best != NONE:
			return best
	return NONE


## True when the jump arc from one standing cell to another stays in open air.
## Uses the same gravity arc as PlatformFollower so the planned route and the
## played jump agree on every sample.
func _jump_clear(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	var from := center_of(from_cell)
	var to := center_of(to_cell)
	var dy := to.y - from.y
	var disc := GROUND_JUMP_SPEED * GROUND_JUMP_SPEED + 2.0 * GROUND_JUMP_GRAVITY * dy
	if disc <= 0.0:
		return false
	var flight := (GROUND_JUMP_SPEED + sqrt(disc)) / GROUND_JUMP_GRAVITY
	var ts := float(maxi(tile_size, 1))
	for sample in range(1, 16):
		var t := flight * float(sample) / 16.0
		var x := lerpf(from.x, to.x, t / flight)
		var y := from.y - GROUND_JUMP_SPEED * t + 0.5 * GROUND_JUMP_GRAVITY * t * t
		var cell := Vector2i(int(floor(x / ts)), int(floor(y / ts)))
		if not is_open(cell):
			return false
	return true


## Shortest grounded route from one cell to another: walk, hop and drop moves
## over standing cells only. Empty when unreachable or the cells coincide.
func find_ground_cells(from_point: Vector2, to_point: Vector2, jump_up: int = GROUND_JUMP_UP,
		jump_span: int = GROUND_JUMP_SPAN) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if grid == null:
		return out
	var start := nearest_standable(cell_of(from_point))
	var goal := nearest_standable(cell_of(to_point))
	if start == NONE or goal == NONE or start == goal:
		return out
	var dist: Dictionary = {start: 0.0}
	var prev: Dictionary = {start: start}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var best_index := 0
		var best_cost := INF
		for index in frontier.size():
			var cost := float(dist[frontier[index]])
			if cost < best_cost:
				best_cost = cost
				best_index = index
		var cell: Vector2i = frontier[best_index]
		frontier.remove_at(best_index)
		if cell == goal:
			break
		for edge: Dictionary in _ground_edges(cell, jump_up, jump_span):
			var next: Vector2i = edge["to"] as Vector2i
			var next_cost := best_cost + float(edge["cost"])
			if dist.has(next) and float(dist[next]) <= next_cost:
				continue
			dist[next] = next_cost
			prev[next] = cell
			if not frontier.has(next):
				frontier.append(next)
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


## Legal grounded moves out of one standing cell.
func _ground_edges(cell: Vector2i, jump_up: int, jump_span: int) -> Array[Dictionary]:
	var edges: Array[Dictionary] = []
	# Walk to the neighbouring floor cell on the same row.
	for dx: int in [-1, 1]:
		var walk := Vector2i(cell.x + dx, cell.y)
		if is_standable(walk):
			edges.append({"to": walk, "kind": STEP_WALK, "cost": COST_WALK})
	# Jumps: up to `jump_up` tiles higher within `jump_span` columns, or across
	# a gap on the same row.
	for rise in range(0, maxi(jump_up, 0) + 1):
		for dx in range(-jump_span, jump_span + 1):
			if rise == 0 and absi(dx) < 2:
				continue
			if absi(dx) > jump_span or (rise > 0 and absi(dx) > jump_span):
				continue
			var target := Vector2i(cell.x + dx, cell.y - rise)
			if target.y < 0 or not in_bounds(target) or not is_standable(target):
				continue
			if not _jump_clear(cell, target):
				continue
			edges.append({"to": target, "kind": STEP_HOP, "cost": COST_HOP + 0.15 * float(rise)})
	# Drops: step off a ledge into the next open column and fall straight down
	# to the first solid tile below.
	for dx: int in [-1, 1]:
		var side := Vector2i(cell.x + dx, cell.y)
		if not is_open(side):
			continue
		for step in range(1, GROUND_MAX_DROP + 1):
			var row := cell.y + step
			if row >= rows:
				if not grid.wrap_y:
					break
				row = posmod(row, rows)
			var kind := grid.raw_kind(side.x, row)
			if not (TileKind.is_solid(kind) or kind == TileKind.Kind.TIMED_SPIKE):
				continue
			var landing := Vector2i(side.x, posmod(row - 1, rows) if grid.wrap_y else row - 1)
			if is_standable(landing):
				edges.append({"to": landing, "kind": STEP_DROP, "cost": COST_DROP + 0.06 * float(step)})
			break
	return edges


## Grounded route as waypoints: each step has `cell`, `position` (tile centre)
## and `kind` (&"walk", &"hop" up/across or &"drop" down). Empty when there is
## no grounded route; an end point in the same cell returns one walk step.
func find_ground_steps(from_point: Vector2, to_point: Vector2, jump_up: int = GROUND_JUMP_UP,
		jump_span: int = GROUND_JUMP_SPAN) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if grid == null:
		return out
	var start := nearest_standable(cell_of(from_point))
	var goal := nearest_standable(cell_of(to_point))
	if start == NONE or goal == NONE:
		return out
	if start == goal:
		if from_point.distance_to(to_point) > 0.5:
			out.append({"cell": goal, "position": center_of(goal), "kind": STEP_WALK})
		return out
	var cells := find_ground_cells(from_point, to_point, jump_up, jump_span)
	if cells.is_empty():
		return out
	var previous := start
	for cell in cells:
		var kind: StringName = STEP_WALK
		if cell.y < previous.y:
			kind = STEP_HOP
		elif cell.y > previous.y:
			kind = STEP_DROP
		elif absi(cell.x - previous.x) >= 2:
			kind = STEP_HOP
		out.append({"cell": cell, "position": center_of(cell), "kind": kind})
		previous = cell
	return out


## All standing cells a grounded agent can reach from `from_point`.
func reachable_ground_cells(from_point: Vector2, jump_up: int = GROUND_JUMP_UP,
		jump_span: int = GROUND_JUMP_SPAN) -> Dictionary:
	var seen: Dictionary = {}
	if grid == null:
		return seen
	var start := nearest_standable(cell_of(from_point))
	if start == NONE:
		return seen
	seen[start] = true
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for edge: Dictionary in _ground_edges(cell, jump_up, jump_span):
			var next: Vector2i = edge["to"] as Vector2i
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen
