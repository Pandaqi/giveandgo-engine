class_name PlayerPortrait
extends RefCounted
## Character portraits for UI panels (HUD corners, login, results columns):
## the idle frame of a crew avatar, tinted like the in-game shader (neutral
## grey team-colour cloth takes the player colour; ink and own colours stay),
## with a soft drop shadow. Textures are cached per avatar row and colour.

const COMPACT_SHEET_PATH := "res://modules/players/art/players-compact.png"
const COMPACT_FRAME_PX := 44.0
const PORTRAIT_PX := COMPACT_FRAME_PX

static var _atlas_cache: Dictionary = {}


## Portrait texture for a crew avatar row (0..PlayerAnim.CHARACTER_COUNT - 1)
## in a player colour. Tinted at runtime with the same neutral-pixel rule as
## the player shader, so the portrait matches the in-game avatar exactly.
static func texture(character: int = 0, color: Color = Color.WHITE) -> Texture2D:
	var row := clampi(character, 0, PlayerAnim.CHARACTER_COUNT - 1)
	var key := "%d:%s" % [row, color.to_html(false)]
	if _atlas_cache.has(key):
		return _atlas_cache[key] as Texture2D
	var sheet := load(COMPACT_SHEET_PATH) as Texture2D if ResourceLoader.exists(COMPACT_SHEET_PATH) else null
	if sheet == null:
		_atlas_cache[key] = null
		return null
	var image := sheet.get_image()
	if image == null:
		_atlas_cache[key] = null
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var px := int(COMPACT_FRAME_PX)
	var frame := image.get_region(Rect2i(0, row * px, px, px))
	_tint_neutral(frame, color)
	var portrait := ImageTexture.create_from_image(frame)
	_atlas_cache[key] = portrait
	return portrait


## Multiplies neutral grey pixels (brightness above 0.24, saturation below
## 0.05) with `color`; ink and the avatar's own colours stay as painted.
static func _tint_neutral(frame: Image, color: Color) -> void:
	for y in frame.get_height():
		for x in frame.get_width():
			var c := frame.get_pixel(x, y)
			if c.a <= 0.35:
				continue
			var hi := maxf(c.r, maxf(c.g, c.b))
			var lo := minf(c.r, minf(c.g, c.b))
			if hi - lo < 0.05 and hi > 0.24:
				frame.set_pixel(x, y, Color(c.r * color.r, c.g * color.g, c.b * color.b, c.a))


## Portrait control of `icon_size` px: coloured avatar over a drop shadow.
## `dimmed` greys it (downed players on the HUD).
static func make_icon(character: int, color: Color, icon_size: Vector2, dimmed: bool = false) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = icon_size
	holder.size = icon_size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := texture(character, color)
	var shadow := TextureRect.new()
	shadow.texture = tex
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.size = icon_size
	shadow.position = Vector2(2.0, 2.0) * (icon_size.x / 36.0)
	shadow.modulate = Color(0.02, 0.03, 0.07, 0.75)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shadow)
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = icon_size
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.modulate = Color(0.35, 0.36, 0.42, 0.75) if dimmed else Color.WHITE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	return holder
