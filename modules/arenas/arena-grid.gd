class_name ArenaGrid
extends RefCounted
## Collision view of a tile arena. Handles wrapping on the X and Y axis and
## answers which cells are solid, bouncy or dangerous. Timed spikes ('T') are
## driven by the grid clock: retracted they are SOLID ground, extended they
## are SPIKE hazards.

## Time a retracted timed spike warns (glow) before it pops out, in seconds.
const TIMED_WARN_TIME := 0.5

var columns: int = 40
var rows: int = 22
var tile_size: int = 32
var wrap_x: bool = true
var wrap_y: bool = true
## Seconds within the current timed-spike cycle (0..timed_period).
var time: float = 0.0
var timed_period: float = 3.6
var timed_on_time: float = 1.8

var _cells: PackedByteArray = PackedByteArray()
var _has_timed: bool = false


static func from_spec(spec: ArenaSpec) -> ArenaGrid:
	var grid := ArenaGrid.new()
	if spec == null:
		return grid
	grid.columns = maxi(spec.columns, 1)
	grid.rows = maxi(spec.rows, 1)
	grid.tile_size = maxi(spec.tile_size, 1)
	grid.wrap_x = spec.wrap_horizontal
	grid.wrap_y = spec.wrap_vertical
	grid.timed_period = maxf(spec.timed_spike_period, 0.2)
	grid.timed_on_time = clampf(spec.timed_spike_on_time, 0.05, grid.timed_period - 0.05)
	grid._cells.resize(grid.columns * grid.rows)
	grid._cells.fill(TileKind.Kind.EMPTY)
	for row_index in mini(spec.rows, spec.solid_rows.size()):
		var line: String = spec.solid_rows[row_index]
		for col_index in mini(spec.columns, line.length()):
			grid._cells[row_index * grid.columns + col_index] = TileKind.from_char(line[col_index])
	grid._has_timed = grid._cells.has(TileKind.Kind.TIMED_SPIKE)
	return grid


func width() -> float:
	return float(columns * tile_size)


## Stable identity of this grid's layout and wrap flags (probe cache keys).
func signature() -> String:
	return "%dx%dx%d:%s%s:%s" % [columns, rows, tile_size, "h" if wrap_x else "-", "v" if wrap_y else "-", _cells.hex_encode()]


func height() -> float:
	return float(rows * tile_size)


func size() -> Vector2:
	return Vector2(width(), height())


## Advances the timed-spike clock by `delta` seconds (wraps every period).
func advance(delta: float) -> void:
	if not _has_timed:
		return
	time = fposmod(time + delta, timed_period)


## True when this column/row pair has a timed spike cell.
func is_timed(col: int, row: int) -> bool:
	return raw_kind(col, row) == TileKind.Kind.TIMED_SPIKE


## The cell kind exactly as authored (timed spikes stay TIMED_SPIKE).
func raw_kind(col: int, row: int) -> int:
	var c := col
	var r := row
	if wrap_x:
		c = posmod(c, columns)
	elif c < 0 or c >= columns:
		return TileKind.Kind.SOLID
	if wrap_y:
		r = posmod(r, rows)
	elif r < 0 or r >= rows:
		return TileKind.Kind.SOLID
	return _cells[r * columns + c]


## Effective cell kind right now: timed spikes resolve to SPIKE while they are
## out and SOLID while they rest. Everything else is its authored kind.
func cell_kind(col: int, row: int) -> int:
	var kind := raw_kind(col, row)
	if kind == TileKind.Kind.TIMED_SPIKE:
		return TileKind.Kind.SPIKE if timed_extended(col, row) else TileKind.Kind.SOLID
	return kind


## True while the arena's timed spikes are extended (deadly); every timed cell
## follows the same clock, so the phase is shared and the parameters are kept
## only so callers can ask per cell.
func timed_extended(_col: int = 0, _row: int = 0) -> bool:
	if not _has_timed or timed_period <= 0.0:
		return false
	return fposmod(time, timed_period) < timed_on_time


## True while retracted timed spikes glow just before they pop out.
func timed_glowing() -> bool:
	if not _has_timed or timed_period <= 0.0 or timed_extended():
		return false
	return fposmod(time, timed_period) >= timed_period - TIMED_WARN_TIME


## True while a retracted timed spike is about to pop out (warning glow).
func timed_warning(col: int, row: int) -> bool:
	return is_timed(col, row) and timed_glowing()


func is_solid(col: int, row: int) -> bool:
	return TileKind.is_solid(cell_kind(col, row))


## Authored solidity (timed spikes count as floor here, never as air).
func raw_is_solid(col: int, row: int) -> bool:
	return TileKind.is_solid(raw_kind(col, row)) or raw_kind(col, row) == TileKind.Kind.TIMED_SPIKE


func wrap_point(point: Vector2) -> Vector2:
	return WrapMath.wrap_point(point, size(), wrap_x, wrap_y)


func nearest_delta(from: Vector2, to: Vector2) -> Vector2:
	return WrapMath.nearest_delta(from, to, size(), wrap_x, wrap_y)


func nearest_distance(from: Vector2, to: Vector2) -> float:
	return WrapMath.nearest_distance(from, to, size(), wrap_x, wrap_y)


## True when any effective tile of `kind` overlaps the AABB at `center` with
## half extents `half`.
func overlaps_kind(center: Vector2, half: Vector2, kind: int) -> bool:
	if _cells.is_empty():
		return false
	var ts := float(tile_size)
	var left := center.x - half.x
	var right := center.x + half.x
	var top := center.y - half.y
	var bottom := center.y + half.y
	for cy in range(int(floor(top / ts)), int(floor((bottom - 0.0001) / ts)) + 1):
		for cx in range(int(floor(left / ts)), int(floor((right - 0.0001) / ts)) + 1):
			if cell_kind(cx, cy) != kind:
				continue
			var rect := _nearest_tile_rect(cx, cy, center, ts)
			if left < rect.end.x - 0.001 and right > rect.position.x + 0.001 \
					and top < rect.end.y - 0.001 and bottom > rect.position.y + 0.001:
				return true
	return false


## Top y of the first solid or bouncy tile below `from_y` in column `x`, in
## unwrapped world coordinates (a platform below a wrapping bottom edge gives a
## value past the arena height). NAN when there is no platform below.
func floor_below(x: float, from_y: float) -> float:
	if _cells.is_empty():
		return NAN
	var ts := float(tile_size)
	var col := int(floor(x / ts))
	var start_row := int(floor(from_y / ts))
	for step in range(1, rows + 1):
		var row := start_row + step
		if not wrap_y and (row < 0 or row >= rows):
			return NAN
		var kind := cell_kind(col, row)
		if kind == TileKind.Kind.SOLID or kind == TileKind.Kind.BOUNCY:
			return float(row) * ts
	return NAN


## Distance along `direction` from `from` to the first solid tile, capped at
## `max_length`. Stops at the arena edge on wrapping axes, so the ray never
## stretches across the screen through a wrap seam.
func ray_distance(from: Vector2, direction: Vector2, max_length: float, step: float = 3.0) -> float:
	if _cells.is_empty() or direction.length_squared() < 0.000001 or max_length <= 0.0:
		return 0.0
	var dir := direction.normalized()
	var size_x := width()
	var size_y := height()
	var travelled := 0.0
	var point := from
	while travelled < max_length:
		var next := point + dir * step
		if wrap_x and (next.x < 0.0 or next.x >= size_x):
			break
		if wrap_y and (next.y < 0.0 or next.y >= size_y):
			break
		point = next
		travelled += step
		var col := int(floor(point.x / float(tile_size)))
		var row := int(floor(point.y / float(tile_size)))
		if is_solid(col, row):
			return maxf(travelled - step, 0.0)
	return minf(travelled, max_length)


func _nearest_tile_rect(col: int, row: int, near: Vector2, ts: float) -> Rect2:
	var rx := float(col) * ts
	var ry := float(row) * ts
	if wrap_x and columns > 0:
		rx += roundf((near.x - (rx + ts * 0.5)) / width()) * width()
	if wrap_y and rows > 0:
		ry += roundf((near.y - (ry + ts * 0.5)) / height()) * height()
	return Rect2(rx, ry, ts, ts)
