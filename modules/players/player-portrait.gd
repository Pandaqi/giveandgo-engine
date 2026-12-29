class_name PlayerPortrait
extends RefCounted
## Character portraits for UI panels (HUD corners, login, results columns):
## the idle frame of a character's row in the player sprite sheet, tinted in
## the player's colour, with a soft drop shadow. Textures are cached per row.
## Portraits default to the compact look, the default in-game avatar; pass
## PlayerTune.Look.CLASSIC for the classic archer sheet.

const COMPACT_SHEET_PATH := "res://modules/players/art/players-compact.png"
const CLASSIC_SHEET_PATH := "res://modules/players/art/players.png"
const COMPACT_FRAME_PX := 44.0
const CLASSIC_FRAME_PX := 48.0
const PORTRAIT_PX := COMPACT_FRAME_PX

static var _atlas_cache: Dictionary = {}


## Portrait texture for a character row (0..PlayerAnim.CHARACTER_COUNT - 1).
static func texture(character: int = 0, look: int = PlayerTune.Look.COMPACT) -> Texture2D:
	var row := clampi(character, 0, PlayerAnim.CHARACTER_COUNT - 1)
	var classic := look == PlayerTune.Look.CLASSIC
	var key := "%d:%d" % [1 if classic else 0, row]
	if _atlas_cache.has(key):
		return _atlas_cache[key] as Texture2D
	var path := CLASSIC_SHEET_PATH if classic else COMPACT_SHEET_PATH
	var px := CLASSIC_FRAME_PX if classic else COMPACT_FRAME_PX
	var sheet := load(path) as Texture2D if ResourceLoader.exists(path) else null
	if sheet == null:
		_atlas_cache[key] = null
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(0.0, float(row) * px, px, px)
	_atlas_cache[key] = atlas
	return atlas


## Portrait control of `icon_size` px: tinted skin over a drop shadow.
## `dimmed` greys it (downed players on the HUD).
static func make_icon(character: int, color: Color, icon_size: Vector2, dimmed: bool = false) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = icon_size
	holder.size = icon_size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := texture(character)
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
	icon.modulate = Color(0.35, 0.36, 0.42, 0.75) if dimmed else color
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	return holder
