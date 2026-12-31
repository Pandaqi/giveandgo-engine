extends TestKit
## Engine placement support: support checks (floor / wall / ceiling / floating),
## footprint validation, nearest-spot search and a live PlacementSet that can
## move and drag placed items interactively while keeping the rule.

const ROWS: Array[String] = [
	"##########",
	"#........#",
	"#........#",
	"#...##...#",
	"#........#",
	"#........#",
	"#........#",
	"##########",
]


func _grid(rows: Array[String]) -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = rows[0].length()
	spec.rows = rows.size()
	spec.tile_size = 32
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(rows)
	return ArenaGrid.from_spec(spec)


func test_support_checks_floor_wall_ceiling_and_floating() -> void:
	var grid := _grid(ROWS)
	var floor_rule := PlacementRule.floor_item(&"chair")
	assert_true(PlacementSolver.is_open_cell(grid, Vector2i(2, 6)), "open cell is open")
	assert_false(PlacementSolver.is_open_cell(grid, Vector2i(0, 0)), "solid cell is not open")
	assert_true(PlacementSolver.floor_below(grid, Vector2i(2, 6)), "floor below a grounded cell")
	assert_false(PlacementSolver.floor_below(grid, Vector2i(2, 3)), "no floor directly below row 3")
	assert_true(PlacementSolver.fits(grid, Vector2i(2, 6), floor_rule), "a floor item fits on the ground")
	var floating := PlacementSolver.problems(grid, Vector2i(2, 3), floor_rule)
	assert_true(floating.has("no floor below"), "a floor item rejects a hanging cell")
	assert_true(PlacementSolver.fits(grid, Vector2i(4, 2), floor_rule), "a floor item fits on the platform row")
	var blocked := PlacementSolver.problems(grid, Vector2i(4, 3), floor_rule)
	assert_true(blocked.has("blocked cell"), "a solid footprint cell is reported")
	assert_false(PlacementSolver.fits(grid, Vector2i(-1, 6), floor_rule), "outside the arena is rejected")
	var wall_rule := PlacementRule.wall_item(&"shelf", PlacementRule.WALL_HORIZONTAL)
	assert_true(PlacementSolver.fits(grid, Vector2i(1, 2), wall_rule), "a wall item hangs from the side wall")
	assert_true(PlacementSolver.touches_wall(grid, Vector2i(1, 2), Vector2i.ONE, PlacementRule.WALL_LEFT))
	assert_false(PlacementSolver.fits(grid, Vector2i(5, 1), wall_rule), "a wall item needs an allowed wall")
	var ceiling_rule := PlacementRule.ceiling_item(&"lamp")
	assert_true(PlacementSolver.fits(grid, Vector2i(5, 1), ceiling_rule), "a ceiling item hangs from the roof")
	assert_true(PlacementSolver.ceiling_above(grid, Vector2i(5, 1)), "ceiling above is detected")
	var shelf_rule := PlacementRule.floor_or_wall(&"shelf", PlacementRule.WALL_HORIZONTAL)
	assert_true(PlacementSolver.fits(grid, Vector2i(1, 2), shelf_rule), "floor-or-wall accepts a wall")
	assert_true(PlacementSolver.fits(grid, Vector2i(2, 6), shelf_rule), "floor-or-wall accepts a floor")
	assert_false(PlacementSolver.fits(grid, Vector2i(5, 1), shelf_rule), "floor-or-wall rejects open air")
	var air_rule := PlacementRule.floating(&"banner")
	assert_true(PlacementSolver.fits(grid, Vector2i(5, 1), air_rule), "a floating rule accepts open air")
	var wide := PlacementRule.floor_item(&"bench", 2)
	assert_true(PlacementSolver.fits(grid, Vector2i(4, 2), wide), "a two-tile bench fits on the platform")
	assert_true(PlacementSolver.problems(grid, Vector2i(9, 6), wide).has("outside arena"), "wide footprint leaving the arena is rejected")


func test_nearest_valid_spot_search() -> void:
	var grid := _grid(ROWS)
	var chair := PlacementRule.floor_item(&"chair")
	var spot := PlacementSolver.find(grid, Vector2i(2, 3), chair, {}, 10)
	assert_true(PlacementSolver.is_none(spot) == false, "a valid spot exists")
	assert_true(PlacementSolver.fits(grid, spot, chair), "the found spot is valid")
	assert_eq(spot, Vector2i(4, 2), "the nearest floor spot is on the platform above")
	var blocked: Dictionary = {}
	for dx in 2:
		blocked[Vector2i(4 + dx, 2)] = true
	var detour := PlacementSolver.find(grid, Vector2i(2, 3), chair, blocked, 10)
	assert_true(PlacementSolver.is_none(detour) == false and detour != Vector2i(4, 2), "blocked cells are skipped")
	assert_true(PlacementSolver.overlaps_blocked(Vector2i(4, 2), Vector2i(2, 1), blocked), "footprint overlap is detected")
	var none := PlacementSolver.find(grid, Vector2i(2, 3), chair, blocked, 0)
	assert_true(PlacementSolver.is_none(none), "radius 0 finds nothing when the origin is blocked")
	assert_true(PlacementSolver.quality(grid, Vector2i(2, 6), chair) > PlacementSolver.quality(grid, Vector2i(2, 3), chair), "floor spots score higher than hanging ones")


func test_placement_set_place_move_and_drag() -> void:
	var grid := _grid(ROWS)
	var placed := PlacementSet.new()
	placed.setup(grid)
	var rejected: Array = []
	var moved: Array = []
	placed.rejected.connect(func(id: StringName, _cell: Vector2i, _problems: Array) -> void: rejected.append(id))
	placed.moved.connect(func(id: StringName, from: Vector2i, to: Vector2i) -> void: moved.append([id, from, to]))
	var chair := PlacementRule.floor_item(&"chair")
	assert_true(placed.place(&"chair_a", Vector2i(2, 6), chair, {"kind": "chair"}), "a valid chair is placed")
	assert_eq(placed.count(), 1)
	assert_eq(placed.cell_of(&"chair_a"), Vector2i(2, 6))
	assert_eq(placed.data_of(&"chair_a"), {"kind": "chair"})
	assert_false(placed.place(&"chair_b", Vector2i(2, 6), chair), "two items cannot share a cell")
	assert_true(rejected.has(&"chair_b"), "a rejected placement is reported")
	var spot := placed.find_and_place(&"chair_b", Vector2i(2, 3), chair)
	assert_true(PlacementSolver.is_none(spot) == false and spot != Vector2i(2, 6), "find_and_place picks another valid spot")
	assert_eq(placed.count(), 2)
	assert_true(placed.move(&"chair_a", Vector2i(3, 6)), "a placed item moves to another valid cell")
	assert_eq(placed.cell_of(&"chair_a"), Vector2i(3, 6))
	assert_false(placed.move(&"chair_a", Vector2i(2, 3)), "a move that breaks the floor rule is refused")
	assert_eq(placed.cell_of(&"chair_a"), Vector2i(3, 6), "the refused move keeps the old cell")
	assert_true(placed.grab(&"chair_a"), "an item can be grabbed")
	assert_true(placed.is_dragging())
	assert_true(placed.drag_to(Vector2i(4, 6)), "dragging to a valid cell previews")
	assert_false(placed.drag_to(Vector2i(2, 3)), "dragging to an invalid cell is refused")
	assert_eq(placed.drag_cell(), Vector2i(4, 6), "the preview stays on the last valid cell")
	assert_eq(placed.end_drag(), Vector2i(4, 6), "ending the drag commits the preview")
	assert_eq(placed.cell_of(&"chair_a"), Vector2i(4, 6))
	assert_true(placed.grab(&"chair_a"))
	assert_true(placed.drag_to(Vector2i(5, 6)))
	placed.cancel_drag()
	assert_eq(placed.cell_of(&"chair_a"), Vector2i(4, 6), "a cancelled drag leaves the item in place")
	var wall := PlacementRule.wall_item(&"shelf")
	assert_true(placed.set_rule(&"chair_a", wall), "a placed item accepts a new rule that still fits")
	var tall := PlacementRule.floor_item(&"tall")
	tall.size = Vector2i(1, 3)
	assert_false(placed.set_rule(&"chair_a", tall), "a rule whose footprint hits the floor is refused")
	var bench := PlacementRule.floor_item(&"bench", 2)
	assert_true(placed.place(&"bench", Vector2i(1, 6), bench), "a wide item takes its full footprint")
	assert_false(placed.place(&"chair_c", Vector2i(2, 6), chair), "the second footprint cell counts as occupied")
	assert_true(placed.remove(&"chair_a"), "an item can be removed")
	assert_false(placed.has(&"chair_a"))
	var used := placed.occupied_cells()
	assert_true(used.has(Vector2i(1, 6)) and used.has(Vector2i(2, 6)), "occupied cells cover the whole footprint")
	assert_eq(placed.ids().size(), 2, "the placed lists the remaining items")
