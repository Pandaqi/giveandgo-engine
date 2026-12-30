class_name PlayerPortrait
extends RefCounted
## Character portraits for UI panels (HUD corners, login, results columns):
## one frame of a crew avatar, tinted like the in-game shader (neutral grey
## team-colour cloth takes the player colour, plus the optional colour-blind
## pattern; ink and own colours stay), with a soft drop shadow. Textures are
## cached per avatar row, colour, frame and pattern.

const COMPACT_SHEET_PATH := "res://giveandgo-engine/modules/players/art/players-compact.png"
const COSTUME_DIR := "res://giveandgo-engine/modules/players/art/costumes/"
const COMPACT_FRAME_PX := 44.0

static var _atlas_cache: Dictionary = {}
## Default colour-blind pattern for UI portraits (0 none, 1 stripes, 2 chevrons);
## screens set this from GameSettings.team_pattern.
static var pattern_mode: int = 0


## Portrait texture for a crew avatar row (0..PlayerAnim.CHARACTER_COUNT - 1)
## in a player colour and animation frame (0 idle, 15 win, 16 lose, 17 wave).
## `pattern` < 0 uses pattern_mode; `costume` is a costume sheet name or path.
static func texture(character: int = 0, color: Color = Color.WHITE, frame: int = 0, pattern: int = -1, costume: StringName = &"") -> Texture2D:
	var row := clampi(character, 0, PlayerAnim.CHARACTER_COUNT - 1)
	var column := clampi(frame, 0, PlayerAnim.FRAME_COUNT - 1)
	var used_pattern := pattern_mode if pattern < 0 else pattern
	used_pattern = clampi(used_pattern, 0, 2)
	var sheet_path := COMPACT_SHEET_PATH
	if not costume.is_empty():
		var text := str(costume)
		sheet_path = text if text.begins_with("res://") else COSTUME_DIR + text + ".png"
	var key := "%s:%d:%s:%d:%d" % [sheet_path, row, color.to_html(false), column, used_pattern]
	if _atlas_cache.has(key):
		return _atlas_cache[key] as Texture2D
	var sheet := load(sheet_path) as Texture2D if ResourceLoader.exists(sheet_path) else null
	if sheet == null and sheet_path != COMPACT_SHEET_PATH:
		sheet = load(COMPACT_SHEET_PATH) as Texture2D if ResourceLoader.exists(COMPACT_SHEET_PATH) else null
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
	var piece := image.get_region(Rect2i(column * px, row * px, px, px))
	_tint_neutral(piece, color, used_pattern)
	var portrait := ImageTexture.create_from_image(piece)
	_atlas_cache[key] = portrait
	return portrait


## Multiplies neutral grey pixels (brightness above 0.24, saturation below
## 0.05) with `color` and the pattern darkening; ink and own colours stay.
static func _tint_neutral(piece: Image, color: Color, pattern: int = 0) -> void:
	for y in piece.get_height():
		for x in piece.get_width():
			var c := piece.get_pixel(x, y)
			if c.a <= 0.35:
				continue
			var hi := maxf(c.r, maxf(c.g, c.b))
			var lo := minf(c.r, minf(c.g, c.b))
			if hi - lo < 0.05 and hi > 0.24:
				var factor := 1.0
				if pattern == 1 and floori(y / 3.0) % 2 == 1:
					factor = 0.55
				elif pattern == 2 and floori((x + absi((y % 16) - 8)) / 3.0) % 2 == 1:
					factor = 0.55
				piece.set_pixel(x, y, Color(c.r * color.r * factor, c.g * color.g * factor, c.b * color.b * factor, c.a))


## Portrait control of `icon_size` px: coloured avatar over a drop shadow.
## `dimmed` greys it (downed players on the HUD).
static func make_icon(character: int, color: Color, icon_size: Vector2, dimmed: bool = false, frame: int = 0, costume: StringName = &"") -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = icon_size
	holder.size = icon_size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := texture(character, color, frame, -1, costume)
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
