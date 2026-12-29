extends RefCounted
## Authoring helper: builds a tile map from rectangle stamps, then turns it
## into an ArenaSpec with spawn points. '#' solid, 'B' bouncy, '^' spikes, '.' air.
## One tile is GameSizes.TILE pixels; arenas are 32 x 18 tiles.
##
## Two ways to work, both supported:
## - paint: start empty and `put` solid rectangles;
## - carve: `filled()` / `filled_half()` start completely solid and `erase()`
##   removes open-air rectangles. `MapBuilder.half(32, 18)` edits only the left
##   half; the right half is mirrored automatically (ArenaSpec.mirrored = true).

const CHAR_EMPTY := 46
const TILE := 32

var columns: int = 40
var rows: int = 22
## When true the builder only holds the left half and to_rows() mirrors it.
var mirror: bool = false
var _cells: PackedByteArray = PackedByteArray()


func _init(cols: int = 40, row_count: int = 22) -> void:
	columns = cols
	rows = row_count
	_cells.resize(source_columns() * rows)
	_cells.fill(CHAR_EMPTY)


## Width actually stored: half the arena when mirroring.
func source_columns() -> int:
	return floori(columns * 0.5) if mirror else columns


## A mirrored builder: edit the left half only, the right half copies it.
static func half(full_columns: int, row_count: int) -> RefCounted:
	var builder: Variant = new(full_columns, row_count)
	if full_columns % 2 != 0:
		push_error("MapBuilder.half needs an even column count, got %d" % full_columns)
	builder.mirror = true
	builder._cells.resize(builder.source_columns() * row_count)
	builder._cells.fill(CHAR_EMPTY)
	return builder


## A completely filled (solid) map, ready to be carved with erase().
static func filled(cols: int, row_count: int) -> RefCounted:
	var builder: Variant = new(cols, row_count)
	builder.fill_solid("#")
	return builder


## A completely filled mirrored map: carve only the left half.
static func filled_half(full_columns: int, row_count: int) -> RefCounted:
	var builder := half(full_columns, row_count)
	builder.fill_solid("#")
	return builder


func fill_solid(ch: String = "#") -> RefCounted:
	_cells.fill(ch.unicode_at(0))
	return self


## Stamps a rectangle of one tile kind. Rects may be chained.
func put(col: int, row: int, w: int, h: int, ch: String = "#") -> RefCounted:
	var code := ch.unicode_at(0)
	for rr in range(maxi(row, 0), mini(row + h, rows)):
		for cc in range(maxi(col, 0), mini(col + w, source_columns())):
			_cells[rr * source_columns() + cc] = code
	return self


## Clears a rectangle back to empty air: a doorway, wrap opening or chamber.
func carve(col: int, row: int, w: int, h: int) -> RefCounted:
	return put(col, row, w, h, ".")


## Erase open-air rectangle from a filled map (same as carve; named for the
## carve-from-filled workflow).
func erase(col: int, row: int, w: int, h: int) -> RefCounted:
	return carve(col, row, w, h)


## How much of the filled source area has been erased into open air (0..1).
func erased_ratio() -> float:
	var total := source_columns() * rows
	if total <= 0:
		return 0.0
	var open := 0
	for index in total:
		if _cells[index] == CHAR_EMPTY:
			open += 1
	return float(open) / float(total)


func to_rows() -> PackedStringArray:
	var result := PackedStringArray()
	for r in rows:
		var line := ""
		for c in source_columns():
			line += String.chr(_cells[r * source_columns() + c])
		if mirror:
			line = line + line.reverse()
		result.append(line)
	return result


static func center(col: int, row: int) -> Vector2:
	return Vector2(col * TILE + TILE * 0.5, row * TILE + TILE * 0.5)


static func cell_center(cell: Vector2i) -> Vector2:
	return center(cell.x, cell.y)


static func points(cells: Array[Vector2i]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for cell in cells:
		out.append(cell_center(cell))
	return out


## `declare_mirrored` marks an already symmetric full-width map as mirrored.
func build(display_name: String, theme: TileTheme, wrap_edges: bool, player_cells: Array[Vector2i] = [],
		ball_cells: Array[Vector2i] = [], enemy_cells: Array[Vector2i] = [],
		declare_mirrored: bool = false) -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.display_name = display_name
	spec.theme = theme
	spec.columns = columns
	spec.rows = rows
	spec.tile_size = TILE
	spec.wrap_horizontal = wrap_edges
	spec.wrap_vertical = wrap_edges
	spec.mirrored = mirror or declare_mirrored
	spec.solid_rows = to_rows()
	spec.player_spawns = points(player_cells)
	spec.ball_spawns = points(ball_cells)
	spec.enemy_spawns = points(enemy_cells)
	return spec
