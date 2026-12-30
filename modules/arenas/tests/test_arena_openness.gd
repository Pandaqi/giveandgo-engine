extends TestKit
## ArenaOpenness gate: the empty-void limit and the throwing-line health of an
## arena (standing spots, long clear lines, far targets).

const TS := 32
const OTHER_SHIPPED: Array[String] = [
	"res://giveandgo-engine/modules/lab/data/lab-arena.tres",
	"res://giveandgo-engine/modules/arcade/arenas/sunny-yard/arena.tres",
	"res://giveandgo-engine/modules/arcade/arenas/bumper-loft/arena.tres",
	"res://giveandgo-engine/modules/lobby/versus/duel-court/arena.tres",
]


## Every shipped arena: one per campaign level folder (so new levels join
## automatically) plus the lab, arcade and versus arenas.
func _shipped() -> Array[String]:
	var paths: Array[String] = []
	for name in _campaign_folders():
		paths.append("res://giveandgo-engine/modules/campaign/levels/%s/arena.tres" % name)
	for path in OTHER_SHIPPED:
		if ResourceLoader.exists(path):
			paths.append(path)
	return paths


func _campaign_folders() -> Array[String]:
	var names: Array[String] = []
	var dir := DirAccess.open("res://giveandgo-engine/modules/campaign/levels")
	if dir == null:
		return names
	for name in dir.get_directories():
		if FileAccess.file_exists("res://giveandgo-engine/modules/campaign/levels/%s/arena.tres" % name):
			names.append(name)
	names.sort()
	return names


func _spec(rows: Array[String]) -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.columns = rows[0].length()
	spec.rows = rows.size()
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(rows)
	return spec


## 16 x 16 solid block with one square hole of empty air, side x side, at (4,4).
func _block_with_hole(side: int) -> ArenaSpec:
	var rows: Array[String] = []
	for row in 16:
		var line := ""
		for col in 16:
			var hole := col >= 4 and col < 4 + side and row >= 4 and row < 4 + side
			line += "." if hole else "#"
		rows.append(line)
	return _spec(rows)


## 30 x 18 hall cut into 1-tile-wide shafts by walls: 15 floor spots, but each
## spot can only throw straight up.
func _shaft_hall() -> ArenaSpec:
	var rows: Array[String] = []
	var line := ""
	for col in 30:
		line += "." if col % 2 == 1 else "#"
	for row in 16:
		rows.append(line)
	rows.append("#".repeat(30))
	rows.append("#".repeat(30))
	return _spec(rows)


func _has_message(problems: PackedStringArray, needle: String) -> bool:
	for message in problems:
		if message.contains(needle):
			return true
	return false


func test_void_gate_rejects_6x6_empty_square() -> void:
	var spec := _block_with_hole(6)
	var grid := ArenaGrid.from_spec(spec)
	var info := ArenaOpenness.report(spec, grid)
	assert_eq(int(info["empty_square"]), 6, "the 6 x 6 hole is measured")
	assert_eq(info["empty_square_at"], Vector2i(4, 4), "the hole corner is reported")
	var problems := ArenaOpenness.problems(spec, grid)
	assert_true(_has_message(problems, "open void"), "a 6 x 6 empty square fails the void gate: %s" % [problems])
	var five := _block_with_hole(5)
	var five_grid := ArenaGrid.from_spec(five)
	assert_eq(int(ArenaOpenness.report(five, five_grid)["empty_square"]), 5, "the 5 x 5 hole is measured")
	assert_true(not _has_message(ArenaOpenness.problems(five, five_grid), "open void"), "a 5 x 5 empty square passes the void gate")


func test_throwing_lines_reject_a_constricted_hall() -> void:
	var spec := _shaft_hall()
	var grid := ArenaGrid.from_spec(spec)
	var info := ArenaOpenness.report(spec, grid)
	assert_eq(int(info["spots"]), 15, "one standing spot per shaft")
	assert_eq(int(info["empty_square"]), 1, "no void in the shaft hall")
	assert_true(float(info["avg_long_rays"]) < 2.0, "only the straight-up ray is long: %.1f" % float(info["avg_long_rays"]))
	assert_eq(float(info["two_long"]), 0.0, "no spot has two long rays")
	assert_eq(float(info["reach"]), 0.0, "no spot sees another spot 6+ tiles away")
	var problems := ArenaOpenness.problems(spec, grid)
	assert_true(not _has_message(problems, "open void"), "the void gate itself passes")
	assert_true(_has_message(problems, "average"), "too few long rays per spot is reported: %s" % [problems])
	assert_true(_has_message(problems, "two 7+ tile lines"), "missing second long lines is reported")
	assert_true(_has_message(problems, "hit another spot"), "missing far targets is reported")


func test_shipped_arenas_pass_openness_gate() -> void:
	for path: String in _shipped():
		var spec := load(path) as ArenaSpec
		assert_true(spec != null, "loads %s" % path)
		if spec == null:
			continue
		var grid := ArenaGrid.from_spec(spec)
		var problems := ArenaOpenness.problems(spec, grid)
		assert_eq(problems.size(), 0, "%s: %s" % [spec.display_name, ", ".join(problems)])


func test_grown_arenas_keep_openness() -> void:
	for path: String in _shipped():
		var spec := load(path) as ArenaSpec
		if spec == null or not spec.mirrored or spec.base_columns > 0:
			continue
		var grown := ArenaScale.scaled(spec, 1)
		if grown == spec:
			continue
		var grid := ArenaGrid.from_spec(grown)
		var problems := ArenaOpenness.problems(grown, grid)
		assert_eq(problems.size(), 0, "%s grown: %s" % [spec.display_name, ", ".join(problems)])
