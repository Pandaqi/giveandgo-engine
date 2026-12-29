extends TestKit
## Player sizes and looks: the default compact square body (28 x 28, ~1 tile)
## fits one-tile gaps and corridors, the classic 22 x 34 body and its look stay
## supported, and free body_size values scale the sprite and the collision box
## together.

const TS := 32
const DT := 1.0 / 60.0
## Default compact player (28 x 28) stands on the 160 px floor at y = 146.
const FLOOR_STAND_Y := 146.0


func _room_grid() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 8
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["########", "#......#", "#......#", "#......#", "#......#", "########"])
	return ArenaGrid.from_spec(spec)


func _make_player(grid: ArenaGrid, tune: PlayerTune = null, spawn: Vector2 = Vector2(64.0, 140.0)) -> Player:
	var profile := TuningStore.load_default()
	var player := Player.new()
	track(player)
	player.setup(0, tune if tune != null else profile.player, profile.ball)
	player.bind_arena(grid)
	player.set_balls([])
	player.reset_for_round(spawn)
	return player


func _step(player: Player, frames: int) -> void:
	for _frame in frames:
		player._physics_process(DT)


func _classic_tune() -> PlayerTune:
	for path in TuningStore.list_preset_paths():
		if TuningStore.preset_label(path).to_lower() == "classic":
			var profile := TuningStore.load_profile(path)
			if profile != null:
				return profile.player
	return null


func test_default_square_player_fits_one_tile_gaps_and_corridors() -> void:
	var player := _make_player(_room_grid())
	assert_almost(player.half_extents().x, 14.0, 0.001, "default player half width")
	assert_almost(player.half_extents().y, 14.0, 0.001, "default player half height")
	# Floor with a one-tile hole at col 4: the default player drops through it.
	var shaft_spec := ArenaSpec.new()
	shaft_spec.columns = 10
	shaft_spec.rows = 5
	shaft_spec.tile_size = TS
	shaft_spec.solid_rows = PackedStringArray(["##########", "#........#", "#........#", "####.#####", "##########"])
	var shaft := ArenaGrid.from_spec(shaft_spec)
	var half := player.half_extents()
	var pos := Vector2(4 * TS + 16.0, 48.0)
	var vel := Vector2(0.0, 400.0)
	for _frame in 30:
		pos = TileMover.move(shaft, pos, half, vel, DT).position
	assert_almost(pos.y, 128.0 - half.y, 0.05, "the default player passes the one-tile gap and lands on the floor below")
	assert_almost(pos.x, 4 * TS + 16.0, 0.05, "the gap lets the player fall straight through")
	# A one-tile-high corridor (row 2): the default player runs through it.
	var hall_spec := ArenaSpec.new()
	hall_spec.columns = 14
	hall_spec.rows = 5
	hall_spec.tile_size = TS
	hall_spec.solid_rows = PackedStringArray(["##############", "##############", "#............#", "##############", "##############"])
	var hall := ArenaGrid.from_spec(hall_spec)
	var start := Vector2(48.0, 2 * TS + 16.0)
	assert_false(TileMover.overlaps_solid(hall, start, half), "the default player fits a one-tile-high corridor")
	var run := start
	for _frame in 40:
		var moved := TileMover.move(hall, run, half, Vector2(250.0, 0.0), DT)
		run = moved.position
		assert_eq(moved.hit_x, 0, "no wall hit inside the one-tile corridor")
	assert_true(run.x > 200.0, "the default player runs the full length of the one-tile corridor (x=%.1f)" % run.x)
	# The taller classic body (22 x 34) does not fit that corridor: sizes matter.
	var classic_half := GameSizes.PLAYER_CLASSIC_SIZE * 0.5
	assert_true(TileMover.overlaps_solid(hall, start, classic_half), "the classic body is too tall for a one-tile corridor")


func test_compact_default_player_is_one_tile_square_and_classic_look_still_works() -> void:
	var profile := TuningStore.load_default()
	var compact_tune := profile.player
	assert_eq(compact_tune.look, PlayerTune.Look.COMPACT, "the default player look is compact")
	assert_almost(compact_tune.body_size.x, GameSizes.TILE * 0.875, 0.001, "default body is 28 px wide")
	assert_almost(compact_tune.body_size.y, GameSizes.TILE * 0.875, 0.001, "default body is 28 px tall (square, ~1 tile)")
	var grid := _room_grid()
	var compact_player := _make_player(grid)
	assert_true(compact_player.half_extents() == Vector2(14.0, 14.0), "collision box is 28 x 28")
	var compact_visuals := compact_player._visuals
	assert_eq(compact_visuals.look(), PlayerTune.Look.COMPACT, "visuals use the compact sheet")
	assert_eq(compact_visuals.sheet_path(), PlayerVisuals.COMPACT_SHEET_PATH)
	assert_true(compact_visuals.body_scale().is_equal_approx(Vector2.ONE), "compact sprite draws 1:1")
	var compact_sheet := load(PlayerVisuals.COMPACT_SHEET_PATH) as Texture2D
	assert_true(compact_sheet != null, "the compact sheet is imported")
	if compact_sheet != null:
		assert_eq(compact_sheet.get_width(), int(PlayerVisuals.COMPACT_FRAME_SIZE) * PlayerAnim.FRAME_COUNT, "12 frames across")
		assert_eq(compact_sheet.get_height(), int(PlayerVisuals.COMPACT_FRAME_SIZE) * PlayerAnim.CHARACTER_COUNT, "4 characters down")
	_step(compact_player, 20)
	assert_true(compact_player.is_on_floor_state(), "compact player lands")
	assert_almost(compact_player.global_position.y, FLOOR_STAND_Y, 0.2, "compact player stands with its feet on the floor")
	# Classic look from the classic preset: taller 22 x 34 body and its own sheet.
	var classic_tune := _classic_tune()
	assert_true(classic_tune != null, "classic preset exists")
	if classic_tune != null:
		assert_eq(classic_tune.look, PlayerTune.Look.CLASSIC, "classic preset uses the classic look")
		assert_true(classic_tune.body_size.is_equal_approx(GameSizes.PLAYER_CLASSIC_SIZE), "classic body is 22 x 34")
		assert_almost(classic_tune.body_radius, GameSizes.PLAYER_CLASSIC_BODY_RADIUS, 0.001)
		var classic_player := _make_player(grid, classic_tune)
		assert_true(classic_player.half_extents() == Vector2(11.0, 17.0), "classic collision box is 22 x 34")
		var classic_visuals := classic_player._visuals
		assert_eq(classic_visuals.look(), PlayerTune.Look.CLASSIC, "visuals switch to the classic sheet")
		assert_eq(classic_visuals.sheet_path(), PlayerVisuals.CLASSIC_SHEET_PATH)
		assert_true(classic_visuals.body_scale().is_equal_approx(Vector2.ONE), "classic sprite draws 1:1")
		assert_almost(classic_visuals.base_y(), PlayerVisuals.SPRITE_Y, 0.001, "classic feet line up with its collision box")
		_step(classic_player, 20)
		assert_almost(classic_player.global_position.y, 160.0 - 17.0, 0.2, "classic player stands at its own height")


func test_any_player_size_works_with_the_default_look() -> void:
	# Both looks scale their sheet to a free body_size: square 1-tile, small
	# and tall sizes all stay supported by the same player code.
	var sizes: Array[Vector2] = [Vector2(32.0, 32.0), Vector2(20.0, 20.0), Vector2(26.0, 36.0)]
	for size in sizes:
		var tune := TuningStore.load_default().player.duplicate(true) as PlayerTune
		tune.body_size = size
		tune.body_radius = minf(size.x, size.y) * 0.5
		var player := _make_player(_room_grid(), tune)
		assert_true(player.half_extents().is_equal_approx(size * 0.5), "collision box follows body_size %s" % str(size))
		var visuals := player._visuals
		assert_true(visuals.body_scale().is_equal_approx(size / GameSizes.PLAYER_SIZE), "sprite scales to body_size %s" % str(size))
		assert_almost(visuals.base_y(), size.y * 0.5 + PlayerVisuals.SPRITE_Y - 14.0 * (size.y / GameSizes.PLAYER_SIZE.y), 0.001, "scaled feet stay on the box bottom for %s" % str(size))
		_step(player, 24)
		assert_true(player.is_on_floor_state(), "player of size %s lands on the floor" % str(size))
		assert_almost(player.global_position.y, 160.0 - size.y * 0.5, 0.3, "player of size %s stands on the floor" % str(size))
	# The compact body fits a one-tile-high slot (body 28 px < 32 px tile) while
	# the classic body (34 px) does not; both fit a two-tile gate.
	assert_true(GameSizes.PLAYER_SIZE.y + 2.0 <= GameSizes.TILE, "compact player fits a one-tile-high opening")
	assert_true(GameSizes.PLAYER_CLASSIC_SIZE.y > GameSizes.TILE, "classic player needs a two-tile opening")
	assert_true(GameSizes.PLAYER_CLASSIC_SIZE.y + 8.0 < GameSizes.GATE_TILES * GameSizes.TILE, "classic player fits a two-tile gate with slack")
