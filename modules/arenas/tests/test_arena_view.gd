extends TestKit
## ArenaView: baking for null and valid specs, tile blit bounds, decor rune
## placement and deterministic firefly seeding.

const TS := 32
const REFERENCE_THEME := "res://giveandgo-engine/modules/arenas/themes/reference/duel-court/theme.tres"


func _spec(theme: TileTheme, all_solid: bool = true) -> ArenaSpec:
	var spec := ArenaSpec.new()
	spec.columns = 32
	spec.rows = 18
	spec.tile_size = TS
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	spec.solid_rows = PackedStringArray()
	for row in spec.rows:
		if all_solid or row == 0 or row == spec.rows - 1:
			spec.solid_rows.append("#".repeat(spec.columns))
		else:
			spec.solid_rows.append("#" + ".".repeat(spec.columns - 2) + "#")
	spec.theme = theme
	spec.player_spawns = [Vector2(96.0, 96.0)]
	spec.ball_spawns = [Vector2(128.0, 96.0)]
	return spec


func _view() -> ArenaView:
	var view := ArenaView.new()
	view.name = "TestArenaView"
	track(view)
	return view


func _atlas_pixels(theme: TileTheme) -> Image:
	var image := theme.atlas.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


func test_build_null_spec_clears_the_view() -> void:
	var view := _view()
	view.build(null)
	assert_false(view.is_built(), "null spec leaves the view empty")
	assert_true(view._texture == null, "null spec has no baked texture")
	assert_eq(view._size, Vector2.ZERO)
	assert_eq(view._motes.size(), 0, "null spec has no fireflies")
	view.build(_spec(load(REFERENCE_THEME) as TileTheme))
	assert_true(view.is_built())
	view.build(null)
	assert_false(view.is_built(), "building null again clears a previous arena")
	assert_eq(view._motes.size(), 0)
	assert_true(view._texture == null)


func test_bake_null_and_valid_specs() -> void:
	var view := _view()
	var theme := load(REFERENCE_THEME) as TileTheme
	var spec := _spec(theme, false)
	var grid := ArenaGrid.from_spec(spec)
	assert_true(view._bake(null, theme, TS) == null, "baking a null grid returns null")
	var bare := TileTheme.new()
	bare.display_name = "Bare"
	assert_true(view._bake(grid, bare, TS) == null, "baking a theme without atlas returns null")
	assert_true(view._bake(grid, null, TS) == null, "baking a null theme returns null")
	var texture := view._bake(grid, theme, TS)
	assert_true(texture != null, "a valid spec bakes a texture")
	if texture == null:
		return
	var image := texture.get_image()
	assert_eq(image.get_width(), spec.columns * TS)
	assert_eq(image.get_height(), spec.rows * TS)
	# Regression: an inverted bounds check used to skip tiles on the lower rows.
	for col in spec.columns:
		assert_true(image.get_pixel(col * TS + 16, (spec.rows - 1) * TS + 16).a > 0.9, "bottom row tile %d is drawn" % col)
		assert_true(image.get_pixel(col * TS + 16, 16).a > 0.9, "top row tile %d is drawn" % col)
	var inside := image.get_pixel(16 * TS + 16, 8 * TS + 16)
	assert_true(inside.a < 0.01, "empty interior cells stay transparent")
	view.build(spec)
	assert_true(view.is_built())
	assert_true(view._texture != null, "build bakes through the public entry point")


func test_decor_rune_placement_and_baked_pixels() -> void:
	var view := _view()
	var theme := load(REFERENCE_THEME) as TileTheme
	var name_seed := hash(theme.display_name)
	var placed := 0
	for row in 18:
		for col in 32:
			var index := view._decor_index(col, row, name_seed)
			assert_true(index == -1 or index == ArenaView.DECOR_INDEX or index == ArenaView.DECOR_INDEX + 1, "decor index is a rune slot or none")
			if index >= 0:
				placed += 1
	assert_true(placed > 10, "runes are scattered across the grid")
	assert_eq(view._decor_index(5, 5, name_seed), view._decor_index(5, 5, name_seed), "decor choice is deterministic")
	var other_seed := hash("another-theme-name")
	var differs := false
	for row in 18:
		for col in 32:
			if view._decor_index(col, row, name_seed) != view._decor_index(col, row, other_seed):
				differs = true
	assert_true(differs, "decor pattern depends on the theme name")
	# All-solid arena: every tile is interior (mask 15), so runes are allowed.
	var spec := _spec(theme, true)
	view.build(spec)
	var first_image := view._texture.get_image() if view._texture != null else null
	assert_true(first_image != null, "solid arena baked")
	if first_image == null:
		return
	var atlas := _atlas_pixels(theme)
	var plain_x := (15 % ArenaView.ATLAS_COLUMNS) * TS
	var plain_y := floori(15.0 / ArenaView.ATLAS_COLUMNS) * TS
	var rune_cell := Vector2i(-1, -1)
	var plain_cell := Vector2i(-1, -1)
	for row in 18:
		for col in 32:
			var index := view._decor_index(col, row, name_seed)
			if index >= 0 and rune_cell.x < 0:
				rune_cell = Vector2i(col, row)
			elif index < 0 and plain_cell.x < 0:
				plain_cell = Vector2i(col, row)
	assert_true(rune_cell.x >= 0 and plain_cell.x >= 0, "both a rune cell and a plain cell exist")
	var rune_diff := 0
	var plain_diff := 0
	for y in TS:
		for x in TS:
			var plain := atlas.get_pixel(plain_x + x, plain_y + y)
			if first_image.get_pixel(rune_cell.x * TS + x, rune_cell.y * TS + y) != plain:
				rune_diff += 1
			if first_image.get_pixel(plain_cell.x * TS + x, plain_cell.y * TS + y) != plain:
				plain_diff += 1
	assert_true(rune_diff > 20, "the chosen rune cell is painted with the decor tile")
	assert_eq(plain_diff, 0, "plain interior cells keep the plain solid tile")
	view.build(spec)
	var second_image := view._texture.get_image() if view._texture != null else null
	assert_true(second_image != null and second_image.get_data() == first_image.get_data(), "baking the same arena twice gives the same pixels")


func _lantern_value(lanterns: Array[Vector3], index: int) -> Vector3:
	return lanterns[index] if index < lanterns.size() else Vector3.ZERO


func test_lanterns_hang_under_ceilings_and_drive_the_light_passes() -> void:
	var view := _view()
	var mossy := load(REFERENCE_THEME) as TileTheme
	var crystal := (load(REFERENCE_THEME) as TileTheme).duplicate(true) as TileTheme
	crystal.display_name = "Other Court"
	var spec := _spec(mossy, false)
	var grid := ArenaGrid.from_spec(spec)
	view.build(spec)
	assert_true(view._shade.visible and view._glow.visible and view._vignette.visible, "a themed arena turns the lighting layers on")
	assert_true(view._lanterns.size() >= 2 and view._lanterns.size() <= ArenaView.LANTERN_COUNT, "lanterns are seeded (got %d)" % view._lanterns.size())
	var first := view._lanterns.duplicate()
	for lantern in view._lanterns:
		var col := int(floor(lantern.x / TS))
		var row := int(floor((lantern.y - 14.0) / TS))
		assert_true(col >= 1 and col < spec.columns - 1, "the lantern hangs inside the arena columns")
		assert_eq(grid.raw_kind(col, row), TileKind.Kind.EMPTY, "the lantern cell is open air")
		assert_true(grid.raw_is_solid(col, row - 1), "the lantern hangs under a solid ceiling tile")
		assert_true(lantern.z > 0.0, "the lantern carries a light strength")
	for i in view._lanterns.size():
		for j in range(i + 1, view._lanterns.size()):
			var a: Vector3 = view._lanterns[i]
			var b: Vector3 = view._lanterns[j]
			assert_true(absf(a.x - b.x) >= TS * ArenaView.LANTERN_MIN_SPACING or absf(a.y - b.y) >= TS * 4.0, "lantern pools stay spread out")
	assert_eq(view._shade_material.get_shader_parameter("lantern_a"), _lantern_value(view._lanterns, 0), "the shade pass gets the first lantern spot")
	assert_eq(view._glow_material.get_shader_parameter("lantern_b"), _lantern_value(view._lanterns, 1), "the glow pass gets the second lantern spot")
	assert_eq(view._shade_material.get_shader_parameter("rect_size"), ArenaView.LIGHT_RECT.size, "the light pass covers the arena margin")
	assert_eq(view._vignette.layer, 1, "the vignette sits below the HUD layers")
	view.build(spec)
	assert_eq(view._lanterns, first, "the same arena seeds the same lanterns")
	view.build(_spec(crystal, false))
	assert_ne(view._lanterns, first, "a different theme seeds a different set of lanterns")
	# An all-solid block has no ceilings to hang from: light spots stay zero.
	view.build(_spec(mossy, true))
	assert_eq(view._lanterns.size(), 0, "an all-solid arena has nothing to hang lanterns from")
	assert_eq(view._shade_material.get_shader_parameter("lantern_a"), Vector3.ZERO, "no lantern means a zero light spot")
	assert_true(view._shade.visible, "the lighting stays on for a themed arena")
	# Bare themes without a backdrop stay flat and unlit.
	view.build(_spec(TileTheme.new(), false))
	assert_false(view._shade.visible or view._glow.visible or view._vignette.visible, "a bare theme hides the lighting layers")
	view.build(spec)
	assert_true(view._shade.visible, "building a themed arena again shows the lighting")
	view.build(null)
	assert_false(view._shade.visible or view._glow.visible or view._vignette.visible, "clearing the arena hides the lighting")
	assert_eq(view._lanterns.size(), 0, "clearing the arena clears the lanterns")


func test_firefly_seeding_follows_the_theme() -> void:
	var view := _view()
	var mossy := load(REFERENCE_THEME) as TileTheme
	var crystal := (load(REFERENCE_THEME) as TileTheme).duplicate(true) as TileTheme
	crystal.display_name = "Other Court"
	var spec := _spec(mossy, false)
	view.build(spec)
	assert_eq(view._motes.size(), ArenaView.MOTE_COUNT, "a built arena seeds the full firefly flock")
	var first := view._motes.duplicate()
	for mote in view._motes:
		assert_true(mote.x >= 24.0 and mote.x <= ArenaView.MOTE_AREA.x - 24.0, "firefly x stays inside the mote area")
		assert_true(mote.y >= 120.0 and mote.y <= ArenaView.MOTE_AREA.y - 70.0, "firefly y stays inside the mote area")
	view.build(spec)
	assert_eq(view._motes, first, "the same theme seeds the same fireflies")
	view.build(_spec(crystal, false))
	assert_eq(view._motes.size(), ArenaView.MOTE_COUNT)
	assert_ne(view._motes, first, "a different theme seeds a different flock")
	view.build(_spec(TileTheme.new(), false))
	assert_eq(view._motes.size(), ArenaView.MOTE_COUNT, "a theme without a name still seeds fireflies")
	view.build(null)
	assert_eq(view._motes.size(), 0, "clearing the arena clears the fireflies")
