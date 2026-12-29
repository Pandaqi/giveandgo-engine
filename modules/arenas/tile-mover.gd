class_name TileMover
extends RefCounted
## Moves an axis-aligned body through an ArenaGrid. Collisions are resolved one
## axis at a time, positions wrap around the torus and blocked axes lose their
## velocity. Pure static helpers: easy to test with numbers.

## Longest sub-step per axis. Small steps keep fast bodies from tunnelling
## through one-tile walls even at high speeds.
const MAX_STEP := 8.0
const EPS := 0.001


## Moves `center` with `velocity` for `delta` seconds. Returns the resolved
## position, velocity and collision flags. `hit_x` / `hit_y` sign shows the
## direction of the blocked motion. With `spikes_block` on, spike tiles act as
## plain floor: balls and monsters roll and hop across the top of a spike
## strip instead of sinking into it, while players walk in and get hurt.
##
## A body that starts inside a wall (a ball squeezed against a wall, a spawn
## nudge) is first pushed out along the shortest path; velocity pointing back
## into that tile is cancelled and reported as a hit. This is the only safe
## way to resolve overlap: snapping by movement direction would throw the
## body out the far side of the tile (and wrap it across the arena).
static func move(grid: ArenaGrid, center: Vector2, half: Vector2, velocity: Vector2, delta: float, spikes_block: bool = false) -> MoveResult:
	var result := MoveResult.new()
	var pos := center
	var vel := velocity
	if grid == null or grid.columns <= 0 or grid.rows <= 0:
		result.position = pos + vel * delta
		result.velocity = vel
		return result

	var fix := _depenetrate_info(grid, pos, half, spikes_block)
	var moved := fix.moved
	if moved.length_squared() > EPS * EPS:
		pos = fix.position
		if absf(moved.x) > EPS and vel.x * moved.x < 0.0:
			vel.x = 0.0
			result.hit_x = 1 if moved.x < 0.0 else -1
		if absf(moved.y) > EPS and vel.y * moved.y < 0.0:
			vel.y = 0.0
			result.hit_y = 1 if moved.y < 0.0 else -1
			result.surface = fix.kind

	var remaining_x := vel.x * delta
	while absf(remaining_x) > 0.00001:
		var step_x := clampf(remaining_x, -MAX_STEP, MAX_STEP)
		remaining_x -= step_x
		pos.x += step_x
		pos = grid.wrap_point(pos)
		var hit := _first_solid(grid, pos, half, spikes_block)
		if not bool(hit.get("hit", false)):
			continue
		var rect_x: Rect2 = hit.get("rect", Rect2())
		if step_x > 0.0:
			pos.x = rect_x.position.x - half.x - EPS
			result.hit_x = 1
		else:
			pos.x = rect_x.end.x + half.x + EPS
			result.hit_x = -1
		pos = grid.wrap_point(pos)
		vel.x = 0.0
		break

	var remaining_y := vel.y * delta
	while absf(remaining_y) > 0.00001:
		var step_y := clampf(remaining_y, -MAX_STEP, MAX_STEP)
		remaining_y -= step_y
		pos.y += step_y
		pos = grid.wrap_point(pos)
		var hit_y := _first_solid(grid, pos, half, spikes_block)
		if not bool(hit_y.get("hit", false)):
			continue
		var rect_y: Rect2 = hit_y.get("rect", Rect2())
		if step_y > 0.0:
			pos.y = rect_y.position.y - half.y - EPS
			result.hit_y = 1
		else:
			pos.y = rect_y.end.y + half.y + EPS
			result.hit_y = -1
		pos = grid.wrap_point(pos)
		result.surface = int(hit_y.get("kind", TileKind.Kind.SOLID))
		vel.y = 0.0
		break

	result.position = pos
	result.velocity = vel
	return result


## True when the AABB overlaps any solid or bouncy tile (or a spike tile
## when `spikes_block` is on).
static func overlaps_solid(grid: ArenaGrid, center: Vector2, half: Vector2, spikes_block: bool = false) -> bool:
	if grid == null:
		return false
	return _first_solid(grid, center, half, spikes_block).get("hit", false)


## True when the AABB overlaps any cell of `kind` (for example spikes).
static func overlaps_kind(grid: ArenaGrid, center: Vector2, half: Vector2, kind: int) -> bool:
	if grid == null:
		return false
	return grid.overlaps_kind(center, half, kind)


## Result of depenetrating a body: where it ended up, the total (shortest
## torus) displacement and the kind of tile it was last pushed out of.
class Depenetration:
	extends RefCounted
	var position: Vector2
	var moved: Vector2 = Vector2.ZERO
	var kind: int = TileKind.Kind.EMPTY


## Pushes a body that overlaps solid or bouncy tiles (or spike tiles when
## `spikes_block` is on) out along the shortest path. Used when a body spawns
## next to a wall or is squeezed into one, so it never starts a move while
## already inside a tile. Returns the freed center.
static func depenetrate(grid: ArenaGrid, center: Vector2, half: Vector2, spikes_block: bool = false) -> Vector2:
	return _depenetrate_info(grid, center, half, spikes_block).position


## Depenetration plus what moved.
static func _depenetrate_info(grid: ArenaGrid, center: Vector2, half: Vector2, spikes_block: bool) -> Depenetration:
	var out := Depenetration.new()
	out.position = center
	if grid == null or grid.columns <= 0 or grid.rows <= 0:
		return out
	var pos := center
	var ts := float(grid.tile_size)
	var total := Vector2.ZERO
	var last_kind: int = TileKind.Kind.EMPTY
	for _pass in 8:
		var left := pos.x - half.x
		var right := pos.x + half.x
		var top := pos.y - half.y
		var bottom := pos.y + half.y
		var found := false
		var best := Vector2.ZERO
		var best_length := INF
		for cy in range(int(floor(top / ts)), int(floor((bottom - 0.0001) / ts)) + 1):
			for cx in range(int(floor(left / ts)), int(floor((right - 0.0001) / ts)) + 1):
				var kind := grid.cell_kind(cx, cy)
				if kind != TileKind.Kind.SOLID and kind != TileKind.Kind.BOUNCY and not (spikes_block and kind == TileKind.Kind.SPIKE):
					continue
				var rect := _nearest_rect(grid, cx, cy, pos, ts)
				if left >= rect.end.x - EPS or right <= rect.position.x + EPS \
						or top >= rect.end.y - EPS or bottom <= rect.position.y + EPS:
					continue
				found = true
				var pushes: Array[Vector2] = [
					Vector2(0.0, rect.position.y - half.y - EPS - pos.y),
					Vector2(rect.end.x + half.x + EPS - pos.x, 0.0),
					Vector2(rect.position.x - half.x - EPS - pos.x, 0.0),
					Vector2(0.0, rect.end.y + half.y + EPS - pos.y),
				]
				for push in pushes:
					var push_length := push.length()
					if push_length < best_length:
						best_length = push_length
						best = push
						last_kind = kind
		if not found:
			break
		var next_pos := grid.wrap_point(pos + best)
		total += grid.nearest_delta(pos, next_pos)
		pos = next_pos
	out.position = pos
	out.moved = total
	out.kind = last_kind
	return out


## Horizontal nudge that frees a head bump on a ceiling corner. Returns the
## offset to apply (zero when no nudge works). `preferred` is +1 or -1.
static func corner_nudge(
	grid: ArenaGrid,
	center: Vector2,
	half: Vector2,
	max_shift: float,
	preferred: float,
	up_probe: float
) -> Vector2:
	if grid == null or max_shift <= 0.0:
		return Vector2.ZERO
	var directions: Array[float] = [preferred, -preferred]
	var shift := 1.0
	while shift <= max_shift:
		for direction in directions:
			var candidate := center + Vector2(direction * shift, 0.0)
			if overlaps_solid(grid, candidate, half):
				continue
			if overlaps_solid(grid, candidate + Vector2(0.0, -up_probe), half):
				continue
			return Vector2(direction * shift, 0.0)
		shift += 1.0
	return Vector2.ZERO


static func _first_solid(grid: ArenaGrid, center: Vector2, half: Vector2, spikes_block: bool = false) -> Dictionary:
	var ts := float(grid.tile_size)
	var left := center.x - half.x
	var right := center.x + half.x
	var top := center.y - half.y
	var bottom := center.y + half.y
	for cy in range(int(floor(top / ts)), int(floor((bottom - 0.0001) / ts)) + 1):
		for cx in range(int(floor(left / ts)), int(floor((right - 0.0001) / ts)) + 1):
			var kind := grid.cell_kind(cx, cy)
			if kind != TileKind.Kind.SOLID and kind != TileKind.Kind.BOUNCY and not (spikes_block and kind == TileKind.Kind.SPIKE):
				continue
			var rect := _nearest_rect(grid, cx, cy, center, ts)
			if left < rect.end.x - EPS and right > rect.position.x + EPS \
					and top < rect.end.y - EPS and bottom > rect.position.y + EPS:
				return {"hit": true, "rect": rect, "kind": kind}
	return {"hit": false, "rect": Rect2(), "kind": TileKind.Kind.EMPTY}


static func _nearest_rect(grid: ArenaGrid, col: int, row: int, near: Vector2, ts: float) -> Rect2:
	var rx := float(col) * ts
	var ry := float(row) * ts
	if grid.wrap_x and grid.columns > 0:
		rx += roundf((near.x - (rx + ts * 0.5)) / grid.width()) * grid.width()
	if grid.wrap_y and grid.rows > 0:
		ry += roundf((near.y - (ry + ts * 0.5)) / grid.height()) * grid.height()
	return Rect2(rx, ry, ts, ts)


## Wraps a point into the arena; without a grid the point is returned as is.
static func wrap_point(grid: ArenaGrid, point: Vector2) -> Vector2:
	if grid == null:
		return point
	return grid.wrap_point(point)
