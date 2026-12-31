class_name ArenaOpenness
extends RefCounted
## Objective comfort gates for arenas: no giant empty gaps, and healthy
## throwing lines. They keep an arena readable and fun without dictating where
## platforms go.
##
## Open void: no 6 x 6 block of empty air anywhere in the arena (largest empty
## square at most 5 x 5 tiles). A bigger hole has no floor or wall to stand
## on, jump to or grab, so players and monsters get lost or stuck in it.
##
## Throwing lines: from every standing spot (an empty cell with open air above
## and a solid or bouncy tile below) cast 32 straight rays at even angles (all
## diagonals included) and look for other standing spots along straight clear
## lines. An arena passes when:
## - the average spot has 5 or more clear rays of 5+ tiles (of 32);
## - 80% or more of the spots have two or more clear rays of 7+ tiles;
## - 80% or more of the spots have a clear ray of 8+ tiles;
## - 80% or more of the spots can reach another standing spot 6+ tiles away
##   along a straight clear line, and the average spot sees 6 or more of them.
## `tools/dev/arena-report.gd` prints these numbers for every shipped arena.
##
## Speed: `report()` works on a flat cell byte table (0 empty, 1 solid/bouncy,
## 2 hazard/other) instead of calling `grid.raw_kind()` inside the hot ray and
## line loops, stops rays once they pass the longest threshold (8+ tiles), and
## caches its result per grid signature. The numbers are identical to the
## reference sampling (0.1 tile steps).

const MAX_EMPTY_SQUARE := 5
const RAY_COUNT := 32
const RAY_TILES := 5.0
const LONG_RAY_TILES := 7.0
const SMASH_TILES := 8.0
const TARGET_TILES := 6.0
const MIN_SPOTS := 12
const MIN_AVG_LONG_RAYS := 5.0
const MIN_TWO_LONG_FRACTION := 0.8
const MIN_SMASH_FRACTION := 0.8
const MIN_REACH_FRACTION := 0.8
const MIN_AVG_TARGETS := 6.0
const RAY_RANGE := 24.0
const STEP := 0.1
const CELL_EMPTY := 0
const CELL_STAND := 1
const CELL_OTHER := 2
const REPORT_CACHE_LIMIT := 256

static var _report_cache: Dictionary = {}


## All openness numbers for one arena. Keys: empty_square (side length in
## tiles), empty_square_at (top-left cell), spots, avg_long_rays (average
## count of clear 5+ tile rays per spot), two_long (share of spots with 2+
## clear 7+ tile rays), smash (share with a clear 8+ tile ray), reach (share
## that can see another standing spot 6+ tiles away), avg_targets (average
## number of such spots).
static func report(spec: ArenaSpec, grid: ArenaGrid) -> Dictionary:
	var cols := spec.columns
	var rows := spec.rows
	var key := "%d|%d|%s" % [cols, rows, grid.signature()]
	if _report_cache.has(key):
		return (_report_cache[key] as Dictionary).duplicate()
	var cells := _cell_table(grid, cols, rows)
	var square := _largest_empty_square(cells, cols, rows)
	var spots := _standing_cells(cells, cols, rows)
	var dirs: Array[Vector2] = []
	for k in RAY_COUNT:
		var angle := TAU * float(k) / float(RAY_COUNT)
		dirs.append(Vector2(cos(angle), sin(angle)))
	var rays_long := 0
	var two_long := 0
	var smash := 0
	for cell in spots:
		var origin := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
		var long_count := 0
		var has_smash := false
		for dir in dirs:
			var length := _ray_length(cells, cols, rows, origin, dir)
			if length >= RAY_TILES:
				rays_long += 1
			if length >= LONG_RAY_TILES:
				long_count += 1
			if length >= SMASH_TILES:
				has_smash = true
		if long_count >= 2:
			two_long += 1
		if has_smash:
			smash += 1
	var targets: Array[int] = []
	targets.resize(spots.size())
	targets.fill(0)
	var target_range_sq := TARGET_TILES * TARGET_TILES
	for i in spots.size():
		var ax := float(spots[i].x) + 0.5
		var ay := float(spots[i].y) + 0.5
		for j in range(i + 1, spots.size()):
			var bx := float(spots[j].x) + 0.5
			var by := float(spots[j].y) + 0.5
			var dx := bx - ax
			var dy := by - ay
			if dx * dx + dy * dy < target_range_sq:
				continue
			if _line_clear(cells, cols, rows, ax, ay, dx, dy):
				targets[i] += 1
				targets[j] += 1
	var count := spots.size()
	var total_targets := 0
	var reach := 0
	for value in targets:
		total_targets += value
		if value >= 1:
			reach += 1
	var divisor := float(maxi(count, 1))
	var result := {
		"empty_square": square.x,
		"empty_square_at": Vector2i(square.y, square.z),
		"spots": count,
		"avg_long_rays": float(rays_long) / divisor,
		"two_long": float(two_long) / divisor,
		"smash": float(smash) / divisor,
		"reach": float(reach) / divisor,
		"avg_targets": float(total_targets) / divisor,
	}
	if _report_cache.size() >= REPORT_CACHE_LIMIT:
		_report_cache.clear()
	_report_cache[key] = result.duplicate()
	return result


## Human-readable gate failures (empty = the arena is open enough and its
## throwing lines are healthy).
static func problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var errors := PackedStringArray()
	var info := report(spec, grid)
	var size := int(info["empty_square"])
	if size > MAX_EMPTY_SQUARE:
		var at: Vector2i = info["empty_square_at"]
		errors.append("open void: a %dx%d square of empty air at cell (%d,%d) has no floor or wall inside; the largest may be %dx%d" % [size, size, at.x, at.y, MAX_EMPTY_SQUARE, MAX_EMPTY_SQUARE])
	var spots := int(info["spots"])
	if spots < MIN_SPOTS:
		errors.append("only %d standing spots to throw from (need %d)" % [spots, MIN_SPOTS])
		return errors
	var avg_rays := float(info["avg_long_rays"])
	if avg_rays < MIN_AVG_LONG_RAYS:
		errors.append("throwing lines: average %.1f clear 5-tile directions per spot (need %.1f of %d)" % [avg_rays, MIN_AVG_LONG_RAYS, RAY_COUNT])
	var two_long := float(info["two_long"])
	if two_long < MIN_TWO_LONG_FRACTION:
		errors.append("throwing lines: only %.0f%% of spots have two 7+ tile lines (need %.0f%%)" % [two_long * 100.0, MIN_TWO_LONG_FRACTION * 100.0])
	var smash := float(info["smash"])
	if smash < MIN_SMASH_FRACTION:
		errors.append("throwing lines: only %.0f%% of spots have an 8+ tile line (need %.0f%%)" % [smash * 100.0, MIN_SMASH_FRACTION * 100.0])
	var reach := float(info["reach"])
	if reach < MIN_REACH_FRACTION:
		errors.append("throwing lines: only %.0f%% of spots can hit another spot 6+ tiles away (need %.0f%%)" % [reach * 100.0, MIN_REACH_FRACTION * 100.0])
	var avg_targets := float(info["avg_targets"])
	if avg_targets < MIN_AVG_TARGETS:
		errors.append("throwing lines: average %.1f far target spots per spot (need %.1f)" % [avg_targets, MIN_AVG_TARGETS])
	return errors


## Compact numbers for authoring logs and tool output.
static func summary_line(info: Dictionary) -> String:
	return "void %dx%d  lines %.1f dirs 7+ %.0f%% 8+ %.0f%% reach %.0f%% targets %.1f" % [
		int(info["empty_square"]), int(info["empty_square"]), float(info["avg_long_rays"]),
		float(info["two_long"]) * 100.0, float(info["smash"]) * 100.0,
		float(info["reach"]) * 100.0, float(info["avg_targets"]),
	]


## Flat cell table: 0 empty, 1 solid or bouncy (standable floor), 2 anything
## else (spikes, pads, other hazards => blocking for lines).
static func _cell_table(grid: ArenaGrid, cols: int, rows: int) -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(cols * rows)
	for row in rows:
		for col in cols:
			var kind := grid.raw_kind(col, row)
			if kind == TileKind.Kind.EMPTY:
				cells[row * cols + col] = CELL_EMPTY
			elif kind == TileKind.Kind.SOLID or kind == TileKind.Kind.BOUNCY:
				cells[row * cols + col] = CELL_STAND
			else:
				cells[row * cols + col] = CELL_OTHER
	return cells


## Largest all-empty axis-aligned square as (side, top-left col, top-left row).
static func _largest_empty_square(cells: PackedByteArray, cols: int, rows: int) -> Vector3i:
	var best := 0
	var best_col := 0
	var best_row := 0
	var previous: Array[int] = []
	previous.resize(cols)
	previous.fill(0)
	for row in rows:
		var current: Array[int] = []
		current.resize(cols)
		current.fill(0)
		var row_offset := row * cols
		for col in cols:
			if cells[row_offset + col] != CELL_EMPTY:
				continue
			var up := previous[col]
			var left := current[col - 1] if col > 0 else 0
			var diagonal := previous[col - 1] if col > 0 else 0
			var size := 1 + mini(up, mini(left, diagonal))
			current[col] = size
			if size > best:
				best = size
				best_col = col - size + 1
				best_row = row - size + 1
		previous = current
	return Vector3i(best, best_col, best_row)


## Standing spots: open cell, open air above it, solid or bouncy tile below.
static func _standing_cells(cells: PackedByteArray, cols: int, rows: int) -> Array[Vector2i]:
	var spots: Array[Vector2i] = []
	for row in range(1, rows - 1):
		var row_offset := row * cols
		var above_offset := row_offset - cols
		var below_offset := row_offset + cols
		for col in cols:
			if cells[row_offset + col] != CELL_EMPTY:
				continue
			if cells[above_offset + col] != CELL_EMPTY:
				continue
			if cells[below_offset + col] == CELL_STAND:
				spots.append(Vector2i(col, row))
	return spots


## Clear distance of a ray in tiles. Stops once it is past the longest
## threshold (8+ tiles) because longer values never change a gate.
static func _ray_length(cells: PackedByteArray, cols: int, rows: int, origin: Vector2, dir: Vector2) -> float:
	var dist := 0.0
	var cap := SMASH_TILES + STEP * 2.0
	while dist < RAY_RANGE:
		dist += STEP
		var col := int(floor(origin.x + dir.x * dist))
		var row := int(floor(origin.y + dir.y * dist))
		if col < 0 or col >= cols or row < 0 or row >= rows:
			return dist - STEP
		if cells[row * cols + col] != CELL_EMPTY:
			return dist - STEP
		if dist >= cap:
			return SMASH_TILES + STEP
	return RAY_RANGE


static func _line_clear(cells: PackedByteArray, cols: int, rows: int, ax: float, ay: float, dx: float, dy: float) -> bool:
	var distance := sqrt(dx * dx + dy * dy)
	var steps := int(ceil(distance / STEP))
	for index in range(1, steps):
		var t := float(index) / float(steps)
		var col := int(floor(ax + dx * t))
		var row := int(floor(ay + dy * t))
		if col < 0 or col >= cols or row < 0 or row >= rows:
			return false
		if cells[row * cols + col] != CELL_EMPTY:
			return false
	return true
