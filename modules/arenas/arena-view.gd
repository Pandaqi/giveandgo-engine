class_name ArenaView
extends Node2D
## Draws the tile arena as pixel art. The grid is baked into one texture per
## level (autotiled from neighbours, so neighbours wrap around the torus too)
## and drawn as wrapped copies so camera shake never shows an empty edge.
## Timed spikes are baked as floor and drawn on top from the grid clock: a dark
## slot while retracted, a pulsing warning glow just before they pop, and the
## atlas spike tile while extended.
## A few interior stone tiles get a carved rune from the atlas decor slots,
## and drifting fireflies tinted by the theme accent add life on top.
##
## Lighting: small pixel lanterns hang under ceilings and seed a warm pool of
## light each. Two shader passes sit over the static arena (never over the
## actors): a multiply shade that darkens the ambient scene and lifts the moon
## pool, the lantern pools and the play space, and an additive glow pass for
## the lantern halos. A screen-space vignette layer frames the picture below
## the HUD. Together they give the flat backdrop clear light and dark areas.

const SCREEN_SIZE := Vector2(1280.0, 720.0)
## Visible world area at zoom 1.25 for the 32x18 tile arenas (1280x720 view).
const BACKGROUND_RECT := Rect2(0.0, 0.0, 1024.0, 576.0)
const AUTOTILE_COUNT := 16
const BOUNCY_INDEX := 16
const SPIKE_INDEX := 17
const DECOR_INDEX := 18
const ATLAS_COLUMNS := 4
const DECOR_CHANCE := 8
const MOTE_COUNT := 18
const MOTE_AREA := Vector2(1280.0, 704.0)
## Hanging lanterns: pixel lanterns under ceilings, each with a warm light pool
## and an additive halo. They are purely decorative (collision never sees them).
const LANTERN_COUNT := 4
const LANTERN_MIN_SPACING := 7.0
## World rect covered by the lighting passes: a margin around the arena so
## camera shake never shows an unlit edge.
const LIGHT_RECT := Rect2(-128.0, -128.0, 1280.0, 832.0)
const VIGNETTE_STRENGTH := 0.5

## Shared uniforms and falloff for the two light passes: the light rect, the
## warm accent and moon tints, the moon spot and the four lantern spots
## (xy = world position, z = strength, zero when unused).
const LIGHT_COMMON := """
uniform vec2 rect_origin = vec2(0.0, 0.0);
uniform vec2 rect_size = vec2(1024.0, 576.0);
uniform vec3 warm : source_color = vec3(1.0, 0.78, 0.42);
uniform vec3 moon_tint : source_color = vec3(0.55, 0.78, 1.0);
uniform vec3 moon = vec3(760.0, 90.0, 0.5);
uniform vec3 lantern_a = vec3(0.0);
uniform vec3 lantern_b = vec3(0.0);
uniform vec3 lantern_c = vec3(0.0);
uniform vec3 lantern_d = vec3(0.0);

// 0..1 light amount of one spot: strength * flicker * linear falloff.
float spot_falloff(vec2 world, vec3 spot, float radius, float seed) {
	if (spot.z <= 0.0) {
		return 0.0;
	}
	float flicker = 0.85 + 0.15 * sin(TIME * 7.3 + seed) * sin(TIME * 2.7 + seed * 2.1);
	return spot.z * flicker * (1.0 - clamp(distance(world, spot.xy) / radius, 0.0, 1.0));
}
"""

## Multiply pass over the static arena: ambient night tint plus the moon pool,
## the lantern pools and a small lift toward the top of the play space.
const SHADE_SHADER := "shader_type canvas_item;\nrender_mode blend_mul, unshaded;\n" + LIGHT_COMMON + """
uniform vec3 ambient : source_color = vec3(0.58, 0.66, 0.74);

float pool(vec2 world, vec3 spot, float radius, float seed) {
	float f = spot_falloff(world, spot, radius, seed);
	return f * f;
}

void fragment() {
	vec2 world = rect_origin + UV * rect_size;
	vec3 light = ambient;
	light += moon_tint * pool(world, moon, 380.0, 0.6);
	light += warm * pool(world, lantern_a, 180.0, 1.3);
	light += warm * pool(world, lantern_b, 180.0, 2.9);
	light += warm * pool(world, lantern_c, 180.0, 4.1);
	light += warm * pool(world, lantern_d, 180.0, 5.7);
	light += vec3(0.07, 0.08, 0.09) * (1.0 - UV.y);
	COLOR = vec4(clamp(light, vec3(0.0), vec3(1.15)), 1.0);
}
"""

## Additive pass: tight warm halos around the lanterns and a faint moon sheen.
const GLOW_SHADER := "shader_type canvas_item;\nrender_mode blend_add, unshaded;\n" + LIGHT_COMMON + """
float halo(vec2 world, vec3 spot, float radius, float seed) {
	float f = spot_falloff(world, spot, radius, seed);
	return f * f * f;
}

void fragment() {
	vec2 world = rect_origin + UV * rect_size;
	vec3 add = moon_tint * halo(world, moon, 210.0, 0.6) * 0.22;
	add += warm * halo(world, lantern_a, 64.0, 1.3) * 0.42;
	add += warm * halo(world, lantern_b, 64.0, 2.9) * 0.42;
	add += warm * halo(world, lantern_c, 64.0, 4.1) * 0.42;
	add += warm * halo(world, lantern_d, 64.0, 5.7) * 0.42;
	COLOR = vec4(add, 1.0);
}
"""

## Screen-space vignette: a soft dark frame in the corners, below the HUD.
const VIGNETTE_SHADER := """
shader_type canvas_item;

uniform float strength = 0.5;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.72, 1.42, sqrt(p.x * p.x * 0.85 + p.y * p.y * 1.15));
	COLOR = vec4(0.015, 0.025, 0.06, edge * strength);
}
"""

var _texture: ImageTexture
var _spike_texture: ImageTexture
var _background: Texture2D
var _accent: Color = Color(1.0, 0.9, 0.6, 1.0)
var _motes: Array[Vector3] = []
## Hanging lanterns: (x, y, strength). Seeded per theme and arena shape.
var _lanterns: Array[Vector3] = []
var _shade: ColorRect
var _glow: ColorRect
var _vignette: CanvasLayer
var _shade_material: ShaderMaterial
var _glow_material: ShaderMaterial
## Timed spike cells: (col, row, 0).
var _timed: Array[Vector3i] = []
var _tile_size: float = 32.0
var _timed_extended: bool = false
var _timed_warning: bool = false
var _size: Vector2 = Vector2.ZERO
var _has_arena: bool = false
var _time: float = 0.0
## Lighting and mote bounds follow the arena size (base 32x18 = the constants).
var _light_rect: Rect2 = LIGHT_RECT
var _mote_area: Vector2 = MOTE_AREA


func _init() -> void:
	z_index = -10
	set_process(true)
	_shade_material = ShaderMaterial.new()
	_shade_material.shader = Shader.new()
	_shade_material.shader.code = SHADE_SHADER
	_shade = _make_light_rect(_shade_material, 1)
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = Shader.new()
	_glow_material.shader.code = GLOW_SHADER
	_glow = _make_light_rect(_glow_material, 2)
	_vignette = CanvasLayer.new()
	_vignette.name = "Vignette"
	_vignette.layer = 1
	add_child(_vignette)
	var frame := ColorRect.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.position = Vector2.ZERO
	frame.size = SCREEN_SIZE
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = Shader.new()
	vignette_material.shader.code = VIGNETTE_SHADER
	vignette_material.set_shader_parameter("strength", VIGNETTE_STRENGTH)
	frame.material = vignette_material
	_vignette.add_child(frame)
	_set_lighting_visible(false)


func _make_light_rect(shader_material: ShaderMaterial, order: int) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "LightPass%d" % order
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = LIGHT_RECT.position
	rect.size = LIGHT_RECT.size
	rect.color = Color.WHITE
	rect.material = shader_material
	rect.z_index = order
	add_child(rect)
	return rect


func _set_lighting_visible(on: bool) -> void:
	_shade.visible = on
	_glow.visible = on
	_vignette.visible = on


func _process(delta: float) -> void:
	if not _has_arena:
		return
	_time += delta
	queue_redraw()


## Timed-spike phase resolved by the collision grid: extended (spikes out) or
## glowing (retracted, about to pop). The view never computes the schedule.
func set_timed_phase(extended: bool, warning: bool) -> void:
	if _timed_extended == extended and _timed_warning == warning:
		return
	_timed_extended = extended
	_timed_warning = warning
	queue_redraw()


func build(spec: ArenaSpec) -> void:
	_has_arena = false
	_texture = null
	_spike_texture = null
	_background = null
	_size = Vector2.ZERO
	_timed.clear()
	_timed_extended = false
	_timed_warning = false
	_motes.clear()
	_lanterns.clear()
	_light_rect = LIGHT_RECT
	_mote_area = MOTE_AREA
	if spec == null:
		_set_lighting_visible(false)
		queue_redraw()
		return
	var grid := ArenaGrid.from_spec(spec)
	_size = grid.size()
	_tile_size = float(maxi(spec.tile_size, 1))
	_light_rect = Rect2(-128.0, -128.0, maxf(_size.x + 256.0, LIGHT_RECT.size.x), maxf(_size.y + 256.0, LIGHT_RECT.size.y))
	_mote_area = Vector2(maxf(MOTE_AREA.x, _size.x), maxf(MOTE_AREA.y, _size.y + 128.0))
	for row in grid.rows:
		for col in grid.columns:
			if grid.raw_kind(col, row) == TileKind.Kind.TIMED_SPIKE:
				_timed.append(Vector3i(col, row, 0))
	if spec.theme != null:
		_background = spec.theme.background
		_accent = spec.theme.accent
		if spec.theme.atlas != null:
			_texture = _bake(grid, spec.theme, spec.tile_size)
			_spike_texture = _atlas_tile(spec.theme, SPIKE_INDEX, spec.tile_size)
	_seed_motes(spec)
	_seed_lanterns(grid, spec)
	_has_arena = true
	_apply_lighting()
	queue_redraw()


func is_built() -> bool:
	return _has_arena


func timed_cell_count() -> int:
	return _timed.size()


func _seed_motes(spec: ArenaSpec) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spec.theme.display_name) if spec.theme != null else 7
	for _index in MOTE_COUNT:
		_motes.append(Vector3(
			rng.randf_range(24.0, _mote_area.x - 24.0),
			rng.randf_range(120.0, _mote_area.y - 70.0),
			rng.randf() * TAU))


## Picks up to LANTERN_COUNT empty cells that sit right under a solid ceiling
## with open air below, spread out so the light pools cover the arena unevenly
## like real lanterns. Deterministic for a theme name and arena shape.
func _seed_lanterns(grid: ArenaGrid, spec: ArenaSpec) -> void:
	_lanterns.clear()
	if grid == null or grid.columns <= 2 or grid.rows <= 2:
		return
	var ts := float(maxi(grid.tile_size, 1))
	var candidates: Array[Vector2i] = []
	for row in range(1, grid.rows):
		for col in range(1, grid.columns - 1):
			if grid.raw_kind(col, row) != TileKind.Kind.EMPTY:
				continue
			if not grid.raw_is_solid(col, row - 1):
				continue
			if row + 1 < grid.rows and grid.raw_kind(col, row + 1) != TileKind.Kind.EMPTY:
				continue
			candidates.append(Vector2i(col, row))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spec.theme.display_name) if spec.theme != null else 7
	for index in range(candidates.size() - 1, 0, -1):
		var swap := rng.randi_range(0, index)
		var held := candidates[index]
		candidates[index] = candidates[swap]
		candidates[swap] = held
	for cell in candidates:
		if _lanterns.size() >= LANTERN_COUNT:
			break
		var cell_pos := Vector2(float(cell.x) * ts, float(cell.y) * ts)
		var close := false
		for chosen in _lanterns:
			if absf(cell_pos.x - chosen.x) < ts * LANTERN_MIN_SPACING and absf(cell_pos.y + 14.0 - chosen.y) < ts * 4.0:
				close = true
				break
		if close:
			continue
		_lanterns.append(Vector3((float(cell.x) + 0.5) * ts, cell_pos.y + 14.0, rng.randf_range(0.72, 0.95)))


## Hands the lanterns, the moon spot and the theme accent to the light passes.
func _apply_lighting() -> void:
	var lit := _has_arena and _background != null
	_set_lighting_visible(lit)
	if not lit:
		return
	var warm := Vector3(_accent.r, _accent.g, _accent.b)
	var moon := Vector3(_size.x * 0.747, _size.y * 0.194, 0.5)
	for rect: ColorRect in [_shade, _glow]:
		rect.position = _light_rect.position
		rect.size = _light_rect.size
	for pass_material: ShaderMaterial in [_shade_material, _glow_material]:
		pass_material.set_shader_parameter("rect_origin", _light_rect.position)
		pass_material.set_shader_parameter("rect_size", _light_rect.size)
		pass_material.set_shader_parameter("warm", warm)
		pass_material.set_shader_parameter("moon", moon)
		for index in 4:
			var spot := Vector3.ZERO
			if index < _lanterns.size():
				spot = _lanterns[index]
			pass_material.set_shader_parameter("lantern_%s" % "abcd"[index], spot)


func _draw() -> void:
	if not _has_arena:
		return
	if _background != null:
		draw_texture_rect(_background, Rect2(Vector2.ZERO, _size), false, Color.WHITE)
	if _texture != null and _size.x > 0.0 and _size.y > 0.0:
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				draw_texture(_texture, Vector2(ox * _size.x, oy * _size.y))
	_draw_lanterns()
	_draw_timed_spikes()
	for mote in _motes:
		var x := roundf(mote.x + sin(_time * 0.35 + mote.z) * 22.0)
		var y := roundf(mote.y + cos(_time * 0.27 + mote.z * 1.7) * 14.0)
		var pulse := 0.5 + 0.5 * sin(_time * 1.4 + mote.z * 3.1)
		var glow := Color(_accent.r, _accent.g, _accent.b, 0.08 + 0.14 * pulse)
		draw_rect(Rect2(Vector2(x, y) - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), glow)
		draw_rect(Rect2(Vector2(x, y) - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(1.0, 0.98, 0.82, 0.4 + 0.5 * pulse))


## Pixel lanterns hanging from the ceiling slabs: chain, iron cap, ribbed
## warm glass with a bright flickering core, bottom plate and tassel. The
## light passes read the same lantern positions for their pools and halos.
func _draw_lanterns() -> void:
	var iron := Color(0.07, 0.09, 0.13, 0.95)
	var cap := Color(0.17, 0.19, 0.24, 1.0)
	var glass := Color(_accent.r, _accent.g, _accent.b, 1.0)
	var edge := Color(0.42, 0.22, 0.08, 0.85)
	for lantern in _lanterns:
		var x := roundf(lantern.x)
		var y := roundf(lantern.y)
		var flicker := 0.88 + 0.12 * sin(_time * 7.3 + lantern.z * 9.0)
		draw_rect(Rect2(x - 1.0, y - 22.0, 2.0, 9.0), iron)
		draw_rect(Rect2(x - 7.0, y - 14.0, 14.0, 3.0), cap)
		draw_rect(Rect2(x - 4.0, y - 11.0, 8.0, 2.0), cap)
		draw_rect(Rect2(x - 6.0, y - 9.0, 12.0, 14.0), glass)
		draw_rect(Rect2(x - 6.0, y - 9.0, 2.0, 14.0), iron)
		draw_rect(Rect2(x + 4.0, y - 9.0, 2.0, 14.0), iron)
		draw_rect(Rect2(x - 4.0, y + 4.0, 8.0, 1.0), edge)
		draw_rect(Rect2(x - 2.0, y - 6.0, 4.0, 9.0), Color(1.0, 0.97, 0.78, 0.55 + 0.45 * flicker))
		draw_rect(Rect2(x - 5.0, y + 5.0, 10.0, 2.0), cap)
		draw_rect(Rect2(x - 4.0, y + 7.0, 8.0, 2.0), cap)
		draw_rect(Rect2(x - 1.0, y + 9.0, 2.0, 4.0), iron)


## Timed spikes on top of the baked floor: retracted slot, warning glow, or the
## extended spike tile.
func _draw_timed_spikes() -> void:
	if _timed.is_empty() or _size.x <= 0.0:
		return
	var ts := _tile_size
	for cell in _timed:
		var origin := Vector2(float(cell.x) * ts, float(cell.y) * ts)
		if _timed_extended:
			if _spike_texture != null:
				draw_texture_rect(_spike_texture, Rect2(origin, Vector2(ts, ts)), false, Color.WHITE)
		else:
			var slot := Rect2(origin + Vector2(5.0, ts - 9.0), Vector2(ts - 10.0, 5.0))
			draw_rect(slot, Color(0.05, 0.06, 0.12, 0.85))
			if _timed_warning:
				var blink := 0.5 + 0.5 * sin(_time * 22.0)
				draw_rect(Rect2(slot.position - Vector2(1.0, 1.0), slot.size + Vector2(2.0, 2.0)), Color(1.0, 0.42, 0.3, 0.35 + 0.55 * blink))


func _bake(grid: ArenaGrid, theme: TileTheme, tile_size: int) -> ImageTexture:
	if grid == null or theme == null or theme.atlas == null:
		return null
	var atlas_image := theme.atlas.get_image()
	if atlas_image == null:
		return null
	if atlas_image.is_compressed():
		atlas_image.decompress()
	atlas_image.convert(Image.FORMAT_RGBA8)
	var ts := maxi(tile_size, 1)
	var canvas := Image.create(grid.columns * ts, grid.rows * ts, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var name_seed := hash(theme.display_name)
	for row in grid.rows:
		for col in grid.columns:
			var index := _tile_index(grid, col, row)
			if index < 0:
				continue
			_blit_tile(canvas, atlas_image, index, col, row, ts)
			if index == 15:
				var decor := _decor_index(col, row, name_seed)
				if decor >= 0:
					_blit_tile(canvas, atlas_image, decor, col, row, ts)
	return ImageTexture.create_from_image(canvas)


## The atlas tile `index` as its own texture (used for the timed-spike overlay).
func _atlas_tile(theme: TileTheme, index: int, tile_size: int) -> ImageTexture:
	if theme == null or theme.atlas == null:
		return null
	var atlas_image := theme.atlas.get_image()
	if atlas_image == null:
		return null
	if atlas_image.is_compressed():
		atlas_image.decompress()
	atlas_image.convert(Image.FORMAT_RGBA8)
	var ts := maxi(tile_size, 1)
	var ax := (index % ATLAS_COLUMNS) * ts
	var ay := floori(float(index) / ATLAS_COLUMNS) * ts
	if ax < 0 or ay < 0 or ax + ts > atlas_image.get_width() or ay + ts > atlas_image.get_height():
		return null
	return ImageTexture.create_from_image(atlas_image.get_region(Rect2i(ax, ay, ts, ts)))


## Picks a carved decor tile for a fully surrounded stone tile, or -1.
## Deterministic for a theme name and cell, so every bake of an arena matches.
func _decor_index(col: int, row: int, name_seed: int) -> int:
	var hashed := absi((col * 73856093) ^ (row * 19349663) ^ name_seed)
	if hashed % DECOR_CHANCE != 0:
		return -1
	return DECOR_INDEX + (1 if floori(float(hashed) / DECOR_CHANCE) % 3 == 0 else 0)


func _blit_tile(canvas: Image, atlas_image: Image, index: int, col: int, row: int, ts: int) -> void:
	var ax := (index % ATLAS_COLUMNS) * ts
	var ay := floori(float(index) / ATLAS_COLUMNS) * ts
	if ax < 0 or ay < 0 or ax + ts > atlas_image.get_width() or ay + ts > atlas_image.get_height():
		return
	if col < 0 or row < 0 or (col + 1) * ts > canvas.get_width() or (row + 1) * ts > canvas.get_height():
		return
	canvas.blit_rect(atlas_image, Rect2i(ax, ay, ts, ts), Vector2i(col * ts, row * ts))


func _tile_index(grid: ArenaGrid, col: int, row: int) -> int:
	var kind := grid.raw_kind(col, row)
	if kind == TileKind.Kind.SOLID or kind == TileKind.Kind.TIMED_SPIKE:
		var mask := 0
		if grid.raw_is_solid(col, row - 1):
			mask += 1
		if grid.raw_is_solid(col + 1, row):
			mask += 2
		if grid.raw_is_solid(col, row + 1):
			mask += 4
		if grid.raw_is_solid(col - 1, row):
			mask += 8
		return mask
	if kind == TileKind.Kind.BOUNCY:
		return BOUNCY_INDEX
	if kind == TileKind.Kind.SPIKE:
		return SPIKE_INDEX
	return -1
