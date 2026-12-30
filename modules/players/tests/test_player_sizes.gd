extends TestKit
## Player sizes, looks and the shared crew: the default square body (28 x 28,
## ~1 tile) fits one-tile gaps and corridors, free body_size values scale the
## sprite and the collision box together, and the crew sheet ships 12 distinct
## avatars x 18 animation frames in one compact 44 px sheet.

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


func test_crew_sheet_ships_twelve_distinct_avatars_and_eighteen_frames() -> void:
	assert_eq(PlayerAnim.CHARACTER_COUNT, 12, "the crew has 12 avatars")
	assert_eq(PlayerAnim.CHARACTER_NAMES.size(), PlayerAnim.CHARACTER_COUNT, "every avatar has a name")
	assert_eq(PlayerAnim.FRAME_COUNT, 18, "the sheet has 18 animation frames")
	var names := {}
	for name in PlayerAnim.CHARACTER_NAMES:
		names[name] = true
	assert_eq(names.size(), 12, "the 12 avatar names are unique")
	var compact_sheet := load(PlayerVisuals.COMPACT_SHEET_PATH) as Texture2D
	assert_true(compact_sheet != null, "the crew sheet is imported")
	if compact_sheet == null:
		return
	var px := int(PlayerVisuals.COMPACT_FRAME_SIZE)
	assert_eq(compact_sheet.get_width(), px * PlayerAnim.FRAME_COUNT, "18 frames across")
	assert_eq(compact_sheet.get_height(), px * PlayerAnim.CHARACTER_COUNT, "12 avatars down")
	var image := compact_sheet.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var idle_pixels: Array[PackedByteArray] = []
	for row in PlayerAnim.CHARACTER_COUNT:
		var frame := image.get_region(Rect2i(0, row * px, px, px))
		var data := frame.get_data()
		idle_pixels.append(data)
		var neutral := 0
		var own := 0
		for y in px:
			for x in px:
				var c := frame.get_pixel(x, y)
				if c.a <= 0.35:
					continue
				var hi := maxf(c.r, maxf(c.g, c.b))
				var lo := minf(c.r, minf(c.g, c.b))
				if hi - lo < 0.05 and hi > 0.24:
					neutral += 1
				elif hi - lo >= 0.05:
					own += 1
		assert_true(neutral > 40, "avatar %d has team-colour cloth (%d neutral px)" % [row, neutral])
		assert_true(own > 40, "avatar %d has its own colours and ink (%d own px)" % [row, own])
	for a in PlayerAnim.CHARACTER_COUNT:
		for b in range(a + 1, PlayerAnim.CHARACTER_COUNT):
			assert_true(idle_pixels[a] != idle_pixels[b], "avatars %d and %d look different" % [a, b])


func _python_list(text: String, key: String) -> Array[String]:
	var out: Array[String] = []
	var start := text.find(key + " = [")
	if start < 0:
		return out
	var end := text.find("]", start)
	var block := text.substr(start, end - start)
	var regex := RegEx.new()
	regex.compile("\"([A-Za-z0-9_]+)\"")
	for found in regex.search_all(block):
		out.append(found.get_string(1))
	return out


func test_crew_generator_matches_player_anim_contract() -> void:
	var path := "res://giveandgo-engine/tools/art/crew/sheets.py"
	assert_true(FileAccess.file_exists(path), "crew generator source is available")
	if not FileAccess.file_exists(path):
		return
	var text := FileAccess.get_file_as_string(path)
	var names := _python_list(text, "AVATAR_NAMES")
	assert_eq(names.size(), PlayerAnim.CHARACTER_NAMES.size(), "generator and game list the same avatars")
	for i in mini(names.size(), PlayerAnim.CHARACTER_NAMES.size()):
		assert_eq(names[i], PlayerAnim.CHARACTER_NAMES[i], "avatar row %d has the same name in sheets.py and PlayerAnim" % i)
	var frames := _python_list(text, "FRAME_NAMES")
	var enum_names: Array = PlayerAnim.Frame.keys()
	assert_eq(frames.size(), PlayerAnim.FRAME_COUNT, "generator poses match PlayerAnim.FRAME_COUNT")
	assert_eq(enum_names.size(), frames.size(), "PlayerAnim.Frame has one entry per generator pose")
	for i in mini(frames.size(), enum_names.size()):
		assert_eq(frames[i], str(enum_names[i]), "frame %d has the same name in sheets.py and PlayerAnim.Frame" % i)


func test_portrait_tints_team_cloth_and_keeps_own_colours() -> void:
	var plain := PlayerPortrait.texture(0, Color.WHITE)
	var red := PlayerPortrait.texture(0, Color(1.0, 0.2, 0.2, 1.0))
	assert_true(plain != null and red != null, "portrait textures build from the crew sheet")
	if plain == null or red == null:
		return
	assert_true(PlayerPortrait.texture(0, Color(1.0, 0.2, 0.2, 1.0)) == red, "portraits are cached per avatar and colour")
	var a := plain.get_image()
	var b := red.get_image()
	if a.is_compressed():
		a.decompress()
	if b.is_compressed():
		b.decompress()
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var tinted := 0
	var kept := 0
	for y in a.get_height():
		for x in a.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if ca.a <= 0.35:
				continue
			if ca.is_equal_approx(cb):
				kept += 1
			elif is_equal_approx(cb.r, ca.r) and cb.g < ca.g and cb.b < ca.b:
				tinted += 1
	assert_true(tinted > 40, "team-colour cloth takes the player colour (%d px)" % tinted)
	assert_true(kept > 40, "ink and own colours stay untouched (%d px)" % kept)


func test_default_player_uses_the_crew_sheet_and_free_sizes_scale_it() -> void:
	var profile := TuningStore.load_default()
	var compact_tune := profile.player
	assert_almost(compact_tune.body_size.x, GameSizes.TILE * 0.875, 0.001, "default body is 28 px wide")
	assert_almost(compact_tune.body_size.y, GameSizes.TILE * 0.875, 0.001, "default body is 28 px tall (square, ~1 tile)")
	var grid := _room_grid()
	var compact_player := _make_player(grid)
	assert_true(compact_player.half_extents() == Vector2(14.0, 14.0), "collision box is 28 x 28")
	var compact_visuals := compact_player._visuals
	assert_eq(compact_visuals.sheet_path(), PlayerVisuals.COMPACT_SHEET_PATH, "visuals use the crew sheet")
	assert_true(compact_visuals.body_scale().is_equal_approx(Vector2.ONE), "crew sprite draws 1:1 for the default body")
	assert_almost(compact_visuals.base_y(), PlayerVisuals.SPRITE_Y, 0.001, "crew feet line up with the collision box")
	_step(compact_player, 20)
	assert_true(compact_player.is_on_floor_state(), "compact player lands")
	assert_almost(compact_player.global_position.y, FLOOR_STAND_Y, 0.2, "compact player stands with its feet on the floor")
	# Every avatar row can be selected on the same player without errors.
	for row in PlayerAnim.CHARACTER_COUNT:
		compact_player.apply_skin(row, Color(0.2, 0.8, 0.9, 1.0))
		assert_eq(compact_player.character, row, "avatar %d applies to the player" % row)
	# Free body sizes scale the crew sheet and the collision box together.
	var sizes: Array[Vector2] = [Vector2(32.0, 32.0), Vector2(20.0, 20.0), Vector2(22.0, 34.0)]
	for size in sizes:
		var tune := TuningStore.load_default().player.duplicate(true) as PlayerTune
		tune.body_size = size
		tune.body_radius = minf(size.x, size.y) * 0.5
		var player := _make_player(grid, tune)
		assert_true(player.half_extents().is_equal_approx(size * 0.5), "collision box follows body_size %s" % str(size))
		var visuals := player._visuals
		assert_true(visuals.body_scale().is_equal_approx(size / GameSizes.PLAYER_SIZE), "sprite scales to body_size %s" % str(size))
		assert_almost(visuals.base_y(), size.y * 0.5 + PlayerVisuals.SPRITE_Y - 14.0 * (size.y / GameSizes.PLAYER_SIZE.y), 0.001, "scaled feet stay on the box bottom for %s" % str(size))
		_step(player, 24)
		assert_true(player.is_on_floor_state(), "player of size %s lands on the floor" % str(size))
		assert_almost(player.global_position.y, 160.0 - size.y * 0.5, 0.3, "player of size %s stands on the floor" % str(size))
	# The default body fits a one-tile-high slot (28 px < 32 px tile) while a
	# taller 22 x 34 body does not; both fit a two-tile gate.
	assert_true(GameSizes.PLAYER_SIZE.y + 2.0 <= GameSizes.TILE, "default player fits a one-tile-high opening")
	var tall_size := Vector2(22.0, 34.0)
	assert_true(tall_size.y > GameSizes.TILE, "a 34 px tall body needs a taller opening")
	assert_true(tall_size.y + 8.0 < GameSizes.GATE_TILES * GameSizes.TILE, "the tallest free body fits a two-tile gate with slack")


func test_classic_preset_keeps_the_crew_look() -> void:
	var classic_tune: PlayerTune = null
	for path in TuningStore.list_preset_paths():
		if TuningStore.preset_label(path).to_lower() == "classic":
			var classic_profile := TuningStore.load_profile(path)
			if classic_profile != null:
				classic_tune = classic_profile.player
			break
	assert_true(classic_tune != null, "classic preset exists")
	if classic_tune == null:
		return
	var player := _make_player(_room_grid(), classic_tune)
	var visuals := player._visuals
	assert_eq(visuals.sheet_path(), PlayerVisuals.COMPACT_SHEET_PATH, "classic preset draws the crew sheet too")
	assert_true(visuals.body_scale().is_equal_approx(Vector2.ONE), "classic uses the default 28 x 28 body and crew scale")
	_step(player, 20)
	assert_almost(player.global_position.y, FLOOR_STAND_Y, 0.2, "classic player stands on the floor")


func test_animation_frames_cover_movement_ball_play_and_hurt() -> void:
	assert_eq(PlayerAnim.RUN_FRAMES.size(), 4, "four run frames")
	var frames := [PlayerAnim.Frame.IDLE, PlayerAnim.Frame.JUMP, PlayerAnim.Frame.FALL, PlayerAnim.Frame.KICK, PlayerAnim.Frame.THROW, PlayerAnim.Frame.HOLD, PlayerAnim.Frame.CATCH, PlayerAnim.Frame.CHEER, PlayerAnim.Frame.DASH, PlayerAnim.Frame.HURT, PlayerAnim.Frame.CLING]
	var seen := {}
	for frame: int in frames:
		assert_true(frame >= 0 and frame < PlayerAnim.FRAME_COUNT, "frame %d exists in the sheet" % frame)
		seen[frame] = true
	assert_eq(seen.size(), frames.size(), "all current-action frames are distinct")
