extends RefCounted
## Grid helpers for the demo bot (tools/dev/bot-pilot.gd). Pure functions:
## a route planner over the arena's 2x2 air graph (the same nodes the arena
## clearance gate uses, so every route it finds is physically reachable,
## including wrap passages), plus simple ledge, shaft and danger checks.
## No state, no nodes.


## True when the tile at (col, row) is floor a player can stand on.
static func is_floor_cell(grid: ArenaGrid, col: int, row: int) -> bool:
	if grid == null or col < 0 or col >= grid.columns or row < 0 or row >= grid.rows:
		return false
	var kind := grid.cell_kind(col, row)
	return kind == TileKind.Kind.SOLID or kind == TileKind.Kind.BOUNCY


## Direction (-1 or 1) to walk to get off the ledge we stand on and drop
## toward `target_x`: toward the target's column when the ledge ends before
## it, else toward the nearer end of the ledge. Never dithers in place.
static func drop_dir(grid: ArenaGrid, player: Player, target_x: float) -> float:
	if grid == null:
		return 1.0 if player.slot % 2 == 0 else -1.0
	var ts := float(grid.tile_size)
	var origin := player.global_position
	var col := clampi(int(floor(origin.x / ts)), 0, grid.columns - 1)
	var foot_row := int(floor((origin.y + player.half_extents().y + 4.0) / ts))
	var left := col
	while left - 1 >= 0 and is_floor_cell(grid, left - 1, foot_row):
		left -= 1
	var right := col
	while right + 1 < grid.columns and is_floor_cell(grid, right + 1, foot_row):
		right += 1
	if left <= 0 and right >= grid.columns - 1:
		return 1.0 if player.slot % 2 == 0 else -1.0
	var left_x := float(left) * ts
	var right_x := float(right + 1) * ts
	if target_x < left_x - 8.0:
		return -1.0
	if target_x > right_x + 8.0:
		return 1.0
	var left_walk := origin.x - (left_x + 12.0)
	var right_walk := (right_x - 12.0) - origin.x
	return -1.0 if left_walk <= right_walk else 1.0


## True when spikes sit just ahead of the player at foot level.
static func spike_ahead(grid: ArenaGrid, player: Player, dir: float) -> bool:
	if grid == null:
		return false
	var ts := float(grid.tile_size)
	for ahead: float in [20.0, 36.0, 52.0]:
		for depth: float in [12.0, 28.0, 44.0]:
			var point := player.global_position + Vector2(dir * ahead, depth)
			if grid.cell_kind(int(floor(point.x / ts)), int(floor(point.y / ts))) == TileKind.Kind.SPIKE:
				return true
	return false


## True when `col` has a solid or bouncy tile at or below `row` (wrapping).
static func has_ground_below(grid: ArenaGrid, col: int, row: int) -> bool:
	if grid == null:
		return true
	for step in grid.rows:
		var r := row + step
		if grid.wrap_y:
			r = posmod(r, grid.rows)
		elif r >= grid.rows:
			return false
		var c := posmod(col, grid.columns) if grid.wrap_x else col
		if is_floor_cell(grid, c, r):
			return true
	return false


## Steering (-1 or 1) toward the closest column with ground when the player
## is falling down a shaft with no floor in its column; 0 when safe.
static func shaft_escape(grid: ArenaGrid, wrap_vertical: bool, player: Player) -> float:
	if grid == null or not wrap_vertical:
		return 0.0
	var ts := float(grid.tile_size)
	var cols := grid.columns
	var col := posmod(int(floor(player.global_position.x / ts)), cols)
	var row := int(floor((player.global_position.y + player.half_extents().y + 2.0) / ts))
	if has_ground_below(grid, col, row):
		return 0.0
	for dist in range(1, 7):
		for dir: int in [-1, 1]:
			if has_ground_below(grid, posmod(col + dir * dist, cols), row):
				return float(dir)
	return 0.0


## True when the floor stops just ahead of the player (a ledge, gap or pit).
static func ledge_ahead(grid: ArenaGrid, player: Player, dir: float) -> bool:
	if grid == null:
		return false
	var ts := float(grid.tile_size)
	var foot_y := player.global_position.y + player.half_extents().y + 4.0
	for ahead: float in [16.0, 26.0]:
		var col := int(floor((player.global_position.x + dir * ahead) / ts))
		var supported := false
		for depth: float in [0.0, 32.0, 64.0]:
			if grid.is_solid(col, int(floor((foot_y + depth) / ts))):
				supported = true
				break
		if not supported:
			return true
	return false


## Plans a route from `from` to `to` across the arena's 2x2 air graph (all
## nodes connected to the ball spawns, wrapping included). Returns waypoints
## (centres of the 2x2 blocks) ending at `to`. Empty when no route exists or
## both points share one block.
static func route(spec: ArenaSpec, grid: ArenaGrid, from: Vector2, to: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if spec == null or grid == null:
		return out
	var info := ArenaRules.analyze(spec, grid)
	var anchors: Dictionary = info["reached"] if not (info["reached"] as Dictionary).is_empty() else info["anchors"]
	var ts := float(grid.tile_size)
	var start_cell := ArenaRules.cell_of(spec, from)
	var goal_cell := ArenaRules.cell_of(spec, to)
	var starts: Array[Vector2i] = []
	var goals := {}
	for anchor: Vector2i in anchors.keys():
		var covers_start := _anchor_covers(anchor, start_cell, grid)
		if covers_start:
			starts.append(anchor)
		if _anchor_covers(anchor, goal_cell, grid):
			goals[anchor] = true
	if starts.is_empty() or goals.is_empty():
		return out
	var parent := {}
	var queue: Array[Vector2i] = []
	for anchor in starts:
		parent[anchor] = anchor
		queue.append(anchor)
	var found := Vector2i(-1, -1)
	var head := 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		if goals.has(current):
			found = current
			break
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var col: int = current.x + step.x
			var row: int = current.y + step.y
			if step.x != 0 and (col < 0 or col >= grid.columns):
				if not grid.wrap_x:
					continue
				col = posmod(col, grid.columns)
			if step.y != 0 and (row < 0 or row >= grid.rows):
				if not grid.wrap_y:
					continue
				row = posmod(row, grid.rows)
			var next := Vector2i(col, row)
			if anchors.has(next) and not parent.has(next):
				parent[next] = current
				queue.append(next)
	if found.x < 0:
		return out
	var chain: Array[Vector2i] = []
	var walk := found
	while true:
		chain.push_front(walk)
		var prev: Vector2i = parent[walk]
		if prev == walk:
			break
		walk = prev
	for anchor: Vector2i in chain:
		out.append(Vector2(float(anchor.x) * ts + ts, float(anchor.y) * ts + ts))
	out.append(to)
	return out


static func _anchor_covers(anchor: Vector2i, cell: Vector2i, grid: ArenaGrid) -> bool:
	for dr in 2:
		for dc in 2:
			var col := anchor.x + dc
			var row := anchor.y + dr
			if col >= grid.columns or col < 0:
				if not grid.wrap_x:
					continue
				col = posmod(col, grid.columns)
			if row >= grid.rows or row < 0:
				if not grid.wrap_y:
					continue
				row = posmod(row, grid.rows)
			if col == cell.x and row == cell.y:
				return true
	return false
