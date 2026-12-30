class_name PixelOutline
extends RefCounted
## Shared pixel-perfect outline support for sprites and other CanvasItems.
## An outline is a hard-edged ring of whole texels around the opaque pixels of
## the texture (see core/fx/outline.gdshader), so nearest-neighbour scaled
## pixel art stays crisp and never gets a blurry glow. Materials are cached
## per (width, colour, halo) and can be shared by any number of nodes.
##
##   sprite.material = PixelOutline.material(2)
##   sprite.material = PixelOutline.material(1, PixelOutline.DEFAULT_COLOR)
##   sprite.material = PixelOutline.material(2, PixelOutline.DEFAULT_COLOR, 3, Color(1, 1, 1, 0.5))

const SHADER_PATH := "res://giveandgo-engine/core/fx/outline.gdshader"
## Near-black ink that reads on light and dark arena themes alike.
const DEFAULT_COLOR := Color(0.035, 0.03, 0.06, 1.0)
const WIDTH_DEFAULT := 2
const WIDTH_MAX := 4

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
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	var outline := ShaderMaterial.new()
	outline.shader = _shader
	outline.set_shader_parameter("outline_color", color)
	outline.set_shader_parameter("outline_px", solid_width)
	outline.set_shader_parameter("halo_color", halo_color)
	outline.set_shader_parameter("halo_px", outer)
	_cache[key] = outline
	return outline


## Gives a CanvasItem (a Sprite2D, TextureRect, ...) the shared outline.
static func apply(item: CanvasItem, width: int = WIDTH_DEFAULT, color: Color = DEFAULT_COLOR) -> ShaderMaterial:
	var outline := material(width, color)
	item.material = outline
	return outline
