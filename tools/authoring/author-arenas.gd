extends RefCounted
## Authors the engine's reference arena: Duel Court, the shared Versus arena
## (a compact mirrored duel arena around three wrap shafts, side steps, mid
## shelves and a top bridge; no enemies or spikes). Imports MapBuilder, the
## gates and the reference theme written by author-themes.gd.

const AuthorIO := preload("res://giveandgo-engine/tools/authoring/author-io.gd")
const MapBuilder := preload("res://giveandgo-engine/tools/authoring/map-builder.gd")
const ArenaGates := preload("res://giveandgo-engine/tools/authoring/arena-gates.gd")

const DUEL_COURT_PATH := "res://giveandgo-engine/modules/lobby/versus/duel-court/arena.tres"
const THEME_PATH := "res://giveandgo-engine/modules/arenas/themes/reference/duel-court/theme.tres"
const COLUMNS := 32
const ROWS := 18
const PLAYERS: Array = [[4, 14], [27, 14], [9, 14], [22, 14], [5, 11], [26, 11], [10, 8], [21, 8]]
const BALLS: Array = [[7, 14], [24, 14]]


func run() -> bool:
	var theme := load(THEME_PATH) as TileTheme
	if theme == null:
		push_error("arenas: reference theme missing at %s (run tools/generate-assets.py themes, import, then author)" % THEME_PATH)
		return false
	var d := _shell(MapBuilder.new(COLUMNS, ROWS))
	d.put(4, 12, 5, 1)
	d.put(23, 12, 5, 1)
	d.put(9, 9, 5, 1)
	d.put(18, 9, 5, 1)
	d.put(13, 6, 6, 1)
	d.put(6, 4, 5, 1)
	d.put(21, 4, 5, 1)
	d.put(1, 7, 3, 1)
	d.put(28, 7, 3, 1)
	d.put(10, 15, 2, 1, "B")
	d.put(20, 15, 2, 1, "B")
	var spec := d.build("Duel Court", theme, true, _cells(PLAYERS), _cells(BALLS), [] as Array[Vector2i], true)
	var issues := ArenaGates.problems(spec, true, true, false, 2)
	for message in issues:
		push_error("arenas: %s: %s" % [spec.display_name, message])
	if not AuthorIO.save(spec, DUEL_COURT_PATH):
		return false
	print("arena: %s (%s)  |  %s" % [spec.display_name, DUEL_COURT_PATH.get_base_dir().get_file(), ArenaRules.summary_line(spec)])
	return issues.is_empty()


## Walled shell with doorways in each side wall and three wrap shafts.
func _shell(m: MapBuilder) -> MapBuilder:
	m.put(0, 0, COLUMNS, 1)
	m.put(0, ROWS - 1, COLUMNS, 1)
	m.put(0, 0, 1, ROWS)
	m.put(COLUMNS - 1, 0, 1, ROWS)
	m.put(1, 15, COLUMNS - 2, 2)
	m.carve(0, 13, 1, 2)
	m.carve(COLUMNS - 1, 13, 1, 2)
	m.carve(0, 10, 1, 2)
	m.carve(COLUMNS - 1, 10, 1, 2)
	m.carve(15, 0, 2, 2)
	m.carve(15, 15, 2, 3)
	m.carve(12, 0, 2, 2)
	m.carve(12, 15, 2, 3)
	m.carve(COLUMNS - 14, 0, 2, 2)
	m.carve(COLUMNS - 14, 15, 2, 3)
	return m


func _cells(values: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for value: Variant in values:
		var pair: Array = value as Array
		out.append(Vector2i(int(pair[0]), int(pair[1])))
	return out
