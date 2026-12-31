class_name PixelOutline
extends RefCounted
## Shared pixel-perfect outline support for sprites and other CanvasItems.
## An outline is a hard-edged ring of whole texels around the opaque pixels of
## the texture (see core/fx/outline.gdshader), so nearest-neighbour scaled
## pixel art stays crisp and never gets a blurry glow. Materials are cached
## per (width, colour, halo) and can be shared by any number of nodes.
##
## Important elements (players, customers and everything they throw) use a
## THICK ink rim (5 texels) plus a bright, fully opaque halo ring (3 texels)
## so they pop out of the arena at a glance:
##
##   sprite.material = PixelOutline.material(4)
##   sprite.material = PixelOutline.important_material(Color(1, 0.86, 0.48))
##   sprite.material = PixelOutline.material(3, PixelOutline.DEFAULT_COLOR, 3, Color(1, 1, 1, 0.5))
##
## Nodes that change shader parameters while playing (PlayerVisuals: team
## colour, halo, colour-blind pattern) take a fresh material with
## unique_material() instead of a cached one.

const SHADER_PATH := "res://giveandgo-engine/core/fx/outline.gdshader"
## Near-black ink that reads on light and dark arena themes alike.
const DEFAULT_COLOR := Color(0.035, 0.03, 0.06, 1.0)
## Everything interactive gets a thick ink rim; scenery stays thinner.
const WIDTH_DEFAULT := 4
const WIDTH_ACTOR := 5
const WIDTH_SCENERY := 3
const WIDTH_MAX := 5
## Bright halo ring outside the ink rim on actors and thrown items.
const HALO_PX := 3

static var _shader: Shader
static var _cache: Dictionary = {}


## Cached outline material: `width` texels of `color`, plus an optional halo of
## `halo_width` texels in `halo_color` outside the outline (0 = no halo).
static func material(width: int = WIDTH_DEFAULT, color: Color = DEFAULT_COLOR,
		halo_width: int = 0, halo_color: Color = Color(1.0, 1.0, 1.0, 0.0)) -> ShaderMaterial:
	var solid_width := clampi(width, 1, WIDTH_MAX)
	var outer := clampi(halo_width, 0, WIDTH_MAX)
	var key := "%d|%s|%d|%s" % [solid_width, color.to_html(), outer, halo_color.to_html()]
	var cached: Variant = _cache.get(key)
	if cached != null:
		return cached as ShaderMaterial
	var outline := unique_material(solid_width, color, outer, halo_color)
	_cache[key] = outline
	return outline


## Thick ink rim plus a bright coloured halo: the shared look of players,
## customers, monsters and the things they throw. `accent` is the halo colour.
static func important_material(accent: Color, width: int = WIDTH_ACTOR) -> ShaderMaterial:
	return material(width, DEFAULT_COLOR, HALO_PX, accent)


## Fresh, uncached outline material. Use it for nodes whose shader parameters
## change at runtime (halo colour, cloth tint, team pattern, flash).
static func unique_material(width: int = WIDTH_DEFAULT, color: Color = DEFAULT_COLOR,
		halo_width: int = 0, halo_color: Color = Color(1.0, 1.0, 1.0, 0.0)) -> ShaderMaterial:
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	var outline := ShaderMaterial.new()
	outline.shader = _shader
	outline.set_shader_parameter("outline_color", color)
	outline.set_shader_parameter("outline_px", clampi(width, 1, WIDTH_MAX))
	outline.set_shader_parameter("halo_color", halo_color)
	outline.set_shader_parameter("halo_px", clampi(halo_width, 0, WIDTH_MAX))
	return outline


## Gives a CanvasItem (a Sprite2D, TextureRect, ...) the shared outline.
static func apply(item: CanvasItem, width: int = WIDTH_DEFAULT, color: Color = DEFAULT_COLOR) -> ShaderMaterial:
	var outline := material(width, color)
	item.material = outline
	return outline
