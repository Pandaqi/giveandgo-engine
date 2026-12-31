class_name ArenaScale
extends RefCounted
## Grows a mirrored arena for more players. Every step adds 4 columns and 2
## rows: a mirrored pair of solid columns (duplicated on both halves, away
## from the wrap gaps, never pads or spikes) and two rows at the vertical
## centre. The upper new row carries 4-wide bridge stones under the
## duplicated columns (and a 2-wide stone at the centre when the arena needs
## it to pass the open-void gate); the lower new row stays open, so monsters
## can walk or fall past the single-tile stones. On the second step of a tight
## arena both new rows carry the 4-wide column bridge (the safer double-row
## bridge), so slimes keep crossing the centre without splitting into narrow
## pillars. Candidate column pairs are tried in score order, each with and
## without the centre stone; when a try passes design and openness but cuts
## the 2x2 clearance graph (a sealed pocket between the bridge stones), the
## same candidate is retried with the bridge widened into one slab across the
## centre. Every try is checked against ArenaRules.design_problems,
## ArenaOpenness.problems and the clearance graph; the first try that passes
## all three is used, so scaling never yields an illegal, hollow or cut-off
## arena. When no candidate passes all three, the step is skipped and the
## arena keeps its previous size. The grown arena remembers its base size and
## cell maps so goal placements and other base points can be moved along.

const MAX_STEPS := 3
const COLUMNS_PER_STEP := 4
const ROWS_PER_STEP := 2
const SOLID := "#"
const EMPTY := "."
const GROW_CACHE_LIMIT := 128

static var _grow_cache: Dictionary = {}


## Returns `base` grown by up to `steps` safe steps (the same object when it
## cannot grow). The base resource is never modified.
static func scaled(base: ArenaSpec, steps: int) -> ArenaSpec:
	if base == null or steps <= 0:
		return base
	if not base.mirrored or base.columns % 2 != 0 or base.columns < 12 or base.rows < 8:
		return base
	var current := base.duplicate(true) as ArenaSpec
	if current == null:
		return base
	current.base_columns = base.columns
	current.base_rows = base.rows
	current.column_map = PackedInt32Array()
	current.row_map = PackedInt32Array()
	for col in base.columns:
		current.column_map.append(col)
	for row in base.rows:
		current.row_map.append(row)
	for _step in mini(steps, MAX_STEPS):
		var next := _grow_once(current)
		if next == null:
			break
		current = next
	return current


## Every grown step up to `steps` must stay legal: ArenaRules design, the
## 2x2 clearance graph and ArenaOpenness. Empty means the arena can safely
## grow.
static func grown_problems(base: ArenaSpec, steps: int = 2) -> PackedStringArray:
	var issues := PackedStringArray()
	if base == null:
		return issues
	for step in range(1, mini(steps, MAX_STEPS) + 1):
		var grown := scaled(base, step)
		var grid := ArenaGrid.from_spec(grown)
		for message in ArenaRules.design_problems(grown, grid):
			issues.append("grown %d: %s" % [step, message])
		for message in ArenaOpenness.problems(grown, grid):
			issues.append("grown %d: %s" % [step, message])
		for message in _clearance_problems(grown, grid):
			issues.append("grown %d: %s" % [step, message])
	return issues


## Maps a point given in base-arena pixels into the grown arena's pixels.
static func map_base_point(arena: ArenaSpec, point: Vector2) -> Vector2:
	if arena == null or arena.column_map.is_empty() or arena.base_columns <= 0 or arena.base_rows <= 0:
		return point
	var ts := float(maxi(arena.tile_size, 1))
	var cell := Vector2(point.x / ts, point.y / ts)
	var col := clampi(int(floor(cell.x)), 0, arena.base_columns - 1)
	var row := clampi(int(floor(cell.y)), 0, arena.base_rows - 1)
	if row >= arena.row_map.size():
		return point
	var fx: float = cell.x - floorf(cell.x)
	var fy: float = cell.y - floorf(cell.y)
	return Vector2((float(arena.column_map[col]) + fx) * ts, (float(arena.row_map[row]) + fy) * ts)


## Copies goal placements with their positions moved along the arena growth.
static func remap_goals(goals: Array[GoalPlacement], arena: ArenaSpec) -> Array[GoalPlacement]:
	var out: Array[GoalPlacement] = []
	for goal in goals:
		if goal == null:
			continue
		if arena == null or arena.column_map.is_empty():
			out.append(goal)
			continue
		var moved := goal.duplicate() as GoalPlacement
		moved.position = map_base_point(arena, goal.position)
		out.append(moved)
	return out


static func _grow_once(spec: ArenaSpec) -> ArenaSpec:
	var cache_key := _grow_key(spec)
	if _grow_cache.has(cache_key):
		var cached: Variant = _grow_cache[cache_key]
		return (cached as ArenaSpec).duplicate(true) if cached != null else null
	var double_bridge := spec.tight and spec.columns > spec.base_columns
	var result: ArenaSpec = null
	for pair in _candidate_pairs(spec, floori(spec.columns * 0.5)):
		for centre_stone: bool in [false, true]:
			for widen: bool in [false, true]:
				var cand := _grown(spec, pair, centre_stone, double_bridge, widen)
				var grid := ArenaGrid.from_spec(cand)
				if not ArenaRules.design_problems(cand, grid).is_empty():
					continue
				if not ArenaOpenness.problems(cand, grid).is_empty():
					continue
				if not _clearance_problems(cand, grid).is_empty():
					continue
				result = cand
				break
			if result != null:
				break
		if result != null:
			break
	if _grow_cache.size() >= GROW_CACHE_LIMIT:
		_grow_cache.clear()
	_grow_cache[cache_key] = result
	return result.duplicate(true) if result != null else null


## Everything `_grow_once` reads from the input arena, packed into a digest.
static func _grow_key(spec: ArenaSpec) -> String:
	var parts := PackedStringArray([
		str(spec.tight), str(spec.columns), str(spec.rows), str(spec.base_columns), str(spec.base_rows), str(spec.tile_size),
		str(spec.wrap_horizontal), str(spec.wrap_vertical), str(spec.mirrored), str(spec.balanced),
		str(spec.timed_spike_period), str(spec.timed_spike_on_time),
		"|".join(spec.solid_rows), str(spec.player_spawns), str(spec.ball_spawns), str(spec.enemy_spawns),
		str(spec.target_spots), str(spec.markers), str(spec.column_map), str(spec.row_map),
	])
	return "|".join(parts).md5_text()


static func _clearance_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var checks := _point_groups(spec)
	return ArenaRules.clearance_problems(spec, grid, checks)


## Every named point group the gates check, including marker groups.
static func _point_groups(spec: ArenaSpec) -> Dictionary:
	var checks := {"player": spec.player_spawns, "ball": spec.ball_spawns, "enemy": spec.enemy_spawns, "target": spec.target_spots}
	for key: Variant in spec.markers.keys():
		var points: Array[Vector2] = []
		var raw: Variant = spec.markers[key]
		if raw is Array:
			for point: Variant in raw:
				if point is Vector2:
					points.append(point)
		checks["marker:%s" % str(key)] = points
	return checks


## Grows the arena by one step with the left-half column pair (pair, pair+1)
## duplicated on both halves and two empty rows inserted at the vertical
## centre. Spawns, targets and cell maps move along. The upper new row gets a
## 4-wide bridge stone under the duplicated columns on each half (and, when
## `centre_stone` is true, a 2-wide stone at the centre); `widen_bridge` joins
## the two halves into one slab across the centre. The lower new row stays
## open, or repeats the 4-wide column bridge (joined too when both flags are
## set) when `double_bridge` is true (second step of a tight arena).
static func _grown(spec: ArenaSpec, pair: int, centre_stone: bool = false, double_bridge: bool = false, widen_bridge: bool = false) -> ArenaSpec:
	var cols := spec.columns
	var rows := spec.rows
	var half := floori(cols * 0.5)
	var new_cols := cols + COLUMNS_PER_STEP
	var new_rows := rows + ROWS_PER_STEP
	var insert_row := floori(rows * 0.5)
	var x_map := PackedInt32Array()
	x_map.resize(cols)
	for col in cols:
		if col < half:
			x_map[col] = col if col < pair else col + 2
		else:
			var left_col := cols - 1 - col
			var mapped := left_col if left_col < pair else left_col + 2
			x_map[col] = new_cols - 1 - mapped
	var y_map := PackedInt32Array()
	y_map.resize(rows)
	for row in rows:
		y_map[row] = row if row < insert_row else row + ROWS_PER_STEP
	# Bridge stones in the upper inserted row keep the taller arena from opening
	# a giant empty square in the middle.
	var bridge := ""
	var lower_bridge := ""
	var centre := floori((new_cols - 2) * 0.5)
	for col in new_cols:
		var left_pair := col >= pair and col < pair + 4
		var right_pair := col >= new_cols - 4 - pair and col < new_cols - pair
		var middle := centre_stone and col >= centre and col < centre + 2
		var joined := widen_bridge and col >= pair and col < new_cols - pair
		bridge += SOLID if left_pair or right_pair or middle or joined else EMPTY
		lower_bridge += SOLID if double_bridge and (left_pair or right_pair or joined) else EMPTY
	var new_lines := PackedStringArray()
	for row in rows:
		if row == insert_row:
			new_lines.append(bridge)
			new_lines.append(lower_bridge)
		var left := spec.solid_rows[row].substr(0, half)
		var grown_left := left.substr(0, pair) + left.substr(pair, 2) + left.substr(pair)
		new_lines.append(grown_left + _reversed(grown_left))
	var cand := spec.duplicate(true) as ArenaSpec
	cand.columns = new_cols
	cand.rows = new_rows
	cand.solid_rows = new_lines
	cand.player_spawns = _map_points(spec.player_spawns, spec.tile_size, x_map, y_map)
	cand.ball_spawns = _map_points(spec.ball_spawns, spec.tile_size, x_map, y_map)
	cand.enemy_spawns = _map_points(spec.enemy_spawns, spec.tile_size, x_map, y_map)
	cand.target_spots = _map_points(spec.target_spots, spec.tile_size, x_map, y_map)
	var moved_markers := {}
	for key: Variant in spec.markers.keys():
		var points: Array[Vector2] = []
		var raw: Variant = spec.markers[key]
		if raw is Array:
			for point: Variant in raw:
				if point is Vector2:
					points.append(point)
		moved_markers[key] = _map_points(points, spec.tile_size, x_map, y_map)
	cand.markers = moved_markers
	cand.column_map = _compose(spec.column_map, x_map)
	cand.row_map = _compose(spec.row_map, y_map)
	cand.base_columns = spec.base_columns
	cand.base_rows = spec.base_rows
	return cand


## Candidate left-half column pairs (p, p+1) to duplicate, best first: both
## columns plain solid on the top and bottom edge rows (so wrap gaps never
## change), no pads, spikes or timed tiles inside; more solid cells score
## higher and equal scores keep the right-most pair first.
static func _candidate_pairs(spec: ArenaSpec, half: int) -> Array[int]:
	var pairs: Array[int] = []
	if spec.solid_rows.size() != spec.rows or half < 6:
		return pairs
	var top: String = spec.solid_rows[0]
	var bottom: String = spec.solid_rows[spec.rows - 1]
	var ranked: Array[Vector2i] = []
	for p in range(2, half - 3):
		if top[p] != SOLID or top[p + 1] != SOLID or bottom[p] != SOLID or bottom[p + 1] != SOLID:
			continue
		var score := 0
		var safe := true
		for row in spec.rows:
			var line: String = spec.solid_rows[row]
			for offset in 2:
				var tile := line[p + offset]
				if tile == SOLID:
					score += 1
				elif tile != EMPTY:
					safe = false
					break
			if not safe:
				break
		if safe:
			ranked.append(Vector2i(score, p))
	ranked.sort_custom(_pair_first)
	for entry in ranked:
		pairs.append(entry.y)
	return pairs


static func _pair_first(a: Vector2i, b: Vector2i) -> bool:
	if a.x != b.x:
		return a.x > b.x
	return a.y > b.y


static func _map_points(points: Array[Vector2], tile_size: int, x_map: PackedInt32Array, y_map: PackedInt32Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var ts := float(maxi(tile_size, 1))
	for point in points:
		var cell := Vector2(point.x / ts, point.y / ts)
		var col := clampi(int(floor(cell.x)), 0, x_map.size() - 1)
		var row := clampi(int(floor(cell.y)), 0, y_map.size() - 1)
		var fx: float = cell.x - floorf(cell.x)
		var fy: float = cell.y - floorf(cell.y)
		out.append(Vector2((float(x_map[col]) + fx) * ts, (float(y_map[row]) + fy) * ts))
	return out


static func _compose(previous: PackedInt32Array, step_map: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(previous.size())
	for index in previous.size():
		out[index] = step_map[clampi(previous[index], 0, step_map.size() - 1)]
	return out


static func _reversed(text: String) -> String:
	var out := ""
	for index in range(text.length() - 1, -1, -1):
		out += text[index]
	return out
