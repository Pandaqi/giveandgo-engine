class_name UiKit
extends RefCounted
## Shared pixel-UI helpers: fonts, the project theme, nine-patch surfaces,
## swatch frames and labels. White detail pixels tint to any accent or player
## colour at runtime. UiKit.text_scale carries the Large text setting.

const FONT_BOLD := "res://giveandgo-engine/core/ui/fonts/PixeloidSansBold.ttf"
const FONT_BODY := "res://giveandgo-engine/core/ui/fonts/PixeloidSans.ttf"
const FONT_MONO := "res://giveandgo-engine/core/ui/fonts/PixeloidMono.ttf"
const ART_DIR := "res://giveandgo-engine/core/ui/art/"
const PANEL_PATH := ART_DIR + "panel.png"
const CARD_PATH := ART_DIR + "card.png"
const PLATE_PATH := ART_DIR + "plate.png"
const RIBBON_PATH := ART_DIR + "ribbon.png"
const BUBBLE_PATH := ART_DIR + "bubble.png"
const BUBBLE_TAIL_PATH := ART_DIR + "bubble_tail.png"
const ICON_DIR := ART_DIR + "icons/"
const BUTTON_DIR := ART_DIR + "buttons/"
const KEYCAP_PATH := ICON_DIR + "keycap.png"
const CHECK_ON_PATH := ICON_DIR + "check_on.png"
const CHECK_OFF_PATH := ICON_DIR + "check_off.png"
const SPIN_PATH := ICON_DIR + "spin_updown.png"
const ARROW_PATH := ICON_DIR + "icon_arrow.png"
const SPARK_PATH := ICON_DIR + "icon_spark.png"
const BUTTON_PATHS := {
	"normal": BUTTON_DIR + "button_normal.png",
	"hover": BUTTON_DIR + "button_hover.png",
	"pressed": BUTTON_DIR + "button_pressed.png",
	"focus": BUTTON_DIR + "button_hover.png",
	"disabled": BUTTON_DIR + "button_normal.png",
}
const GOLD_PATHS := {
	"normal": BUTTON_DIR + "button_gold_normal.png",
	"hover": BUTTON_DIR + "button_gold_hover.png",
	"pressed": BUTTON_DIR + "button_gold_pressed.png",
	"focus": BUTTON_DIR + "button_gold_hover.png",
	"disabled": BUTTON_DIR + "button_gold_normal.png",
}
const PANEL_MARGIN := 12
const CARD_MARGIN := 12
const PLATE_MARGIN := 12
const RIBBON_MARGIN_H := 12
const RIBBON_MARGIN_V := 6
const BUBBLE_MARGIN := 11
const BUTTON_MARGIN_H := 10
const BUTTON_MARGIN_V := 9
const BUTTON_PAD_H := 16
const BUTTON_PAD_V := 8
const KEYCAP_MARGIN := 8
const KEYCAP_PAD_H := 6
const KEYCAP_PAD_V := 3
## Dark ink for text on gold buttons and accent ribbons.
const INK := Color(0.07, 0.06, 0.13, 1.0)
const OUTLINE := Color(0.05, 0.05, 0.12, 0.95)
const MUTED := Color(1.0, 1.0, 1.0, 0.3)

static var _fonts: Dictionary = {}
static var _textures: Dictionary = {}
static var _tinted: Dictionary = {}
static var _boxes: Dictionary = {}
## Settings screen: large-text multiplier applied to every label and button.
static var text_scale: float = 1.0


## Font size after the large-text setting.
static func scaled(size: int) -> int:
	return clampi(roundi(size * text_scale), 8, 128)


## Loads a bundled pixel font once, without antialiasing or hinting.
static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind] as Font
	var path := FONT_BODY
	match kind:
		"bold":
			path = FONT_BOLD
		"mono":
			path = FONT_MONO
	var loaded: Font = null
	if ResourceLoader.exists(path):
		var file := load(path) as FontFile
		if file != null:
			var pixel := file.duplicate() as FontFile
			pixel.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			pixel.hinting = TextServer.HINTING_NONE
			pixel.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			pixel.force_autohinter = false
			loaded = pixel
	if loaded == null:
		loaded = ThemeDB.fallback_font
	_fonts[kind] = loaded
	return loaded


## Font kind for a pixel size: big text is bold, tiny text is mono.
static func font_kind_for_size(font_size: int) -> String:
	if font_size >= 22:
		return "bold"
	if font_size <= 12:
		return "mono"
	return "body"


## Assigns the shared project theme to a UI root control.
static func apply_theme(control: Control, ui: UiTune) -> void:
	if control == null:
		return
	control.theme = UiTheme.build(ui)


## Raw texture by res:// path (cached). Null when the file is missing.
static func texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path] as Texture2D
	var loaded := _load_texture(path)
	_textures[path] = loaded
	return loaded


## Copy of `path` with its pure-white (tintable) pixels multiplied by `tint`.
static func tinted_texture(path: String, tint: Color) -> Texture2D:
	var wanted := tint if tint.a > 0.0 else Color.WHITE
	var key := path + "|" + wanted.to_html()
	if _tinted.has(key):
		return _tinted[key] as Texture2D
	var base := texture(path)
	if base == null:
		return null
	if wanted == Color.WHITE:
		_tinted[key] = base
		return base
	var image := base.get_image()
	if image == null:
		return base
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.004 and absf(c.r - c.g) < 0.02 and absf(c.g - c.b) < 0.02 and c.r >= 0.45:
				image.set_pixel(x, y, Color(wanted.r * c.r, wanted.g * c.r, wanted.b * c.r, c.a))
	var out := ImageTexture.create_from_image(image)
	_tinted[key] = out
	return out


# --- Nine-patch surfaces -----------------------------------------------------

static func _surface(path: String, margin_h: float, margin_v: float, tint: Color, pad_h: float, pad_v: float, alpha: float = 1.0, cache_tag: String = "") -> StyleBox:
	var key := ""
	if not cache_tag.is_empty():
		key = "%s|%s|%.2f|%.2f|%s" % [cache_tag, tint.to_html(), pad_h, pad_v, str(alpha)]
		if _boxes.has(key):
			return _boxes[key] as StyleBox
	var tex := tinted_texture(path, tint)
	var box: StyleBox = null
	if tex != null:
		var patch := StyleBoxTexture.new()
		patch.texture = tex
		patch.texture_margin_left = margin_h
		patch.texture_margin_top = margin_v
		patch.texture_margin_right = margin_h
		patch.texture_margin_bottom = margin_v
		patch.content_margin_left = pad_h
		patch.content_margin_right = pad_h
		patch.content_margin_top = pad_v
		patch.content_margin_bottom = pad_v
		patch.modulate_color = Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0))
		box = patch
	else:
		box = _flat_panel(tint, pad_h, pad_v, alpha)
	if not key.is_empty():
		_boxes[key] = box
	return box


## Overlay panel (tuning panel, debug overlay): tinted rim and rivets.
static func panel_style(ui: UiTune, border_color: Color = Color(0.0, 0.0, 0.0, 0.0), background_alpha_scale: float = 1.0) -> StyleBox:
	var border := border_color if border_color.a > 0.0 else ui.panel_border
	var padding := float(ui.panel_padding)
	return _surface(PANEL_PATH, PANEL_MARGIN, PANEL_MARGIN, border, padding, padding * 0.75, background_alpha_scale, "panel")


## Open seat card: soft fill, tinted top bar and corner brackets, no full rim.
static func card_style(_ui: UiTune, tint: Color, alpha: float = 1.0, pad_h: float = 18.0, pad_v: float = 14.0) -> StyleBox:
	return _surface(CARD_PATH, CARD_MARGIN, CARD_MARGIN, tint, pad_h, pad_v, alpha, "card")


## Hanging name board for the world map landmarks.
static func plate_style(_ui: UiTune, tint: Color, alpha: float = 1.0, pad_h: float = 14.0, pad_v: float = 10.0) -> StyleBox:
	return _surface(PLATE_PATH, PLATE_MARGIN, PLATE_MARGIN, tint, pad_h, pad_v, alpha, "plate")


## Swallowtail accent ribbon for tags and subtitle chips (ink text on top).
static func ribbon_style(ui: UiTune, tint: Color = Color(0.0, 0.0, 0.0, 0.0), alpha: float = 1.0, pad_h: float = 16.0, pad_v: float = 6.0) -> StyleBox:
	var used := tint if tint.a > 0.0 else ui.accent
	return _surface(RIBBON_PATH, RIBBON_MARGIN_H, RIBBON_MARGIN_V, used, pad_h, pad_v, alpha, "ribbon")


## Speech bubble for the tutorial hint above a player's head.
static func bubble_style(_ui: UiTune, tint: Color, alpha: float = 1.0, pad_h: float = 14.0, pad_v: float = 10.0) -> StyleBox:
	return _surface(BUBBLE_PATH, BUBBLE_MARGIN, BUBBLE_MARGIN, tint, pad_h, pad_v, alpha, "bubble")


## Nine-patch box for a Button state: normal, hover, pressed, focus, disabled.
static func button_box(state: String, ui: UiTune, gold: bool = false) -> StyleBox:
	var key := "button:%s:%s:%d" % [state, str(gold), ui.body_size]
	if _boxes.has(key):
		return _boxes[key] as StyleBox
	var paths: Dictionary = GOLD_PATHS if gold else BUTTON_PATHS
	var tex := texture(str(paths.get(state, paths["normal"])))
	var box: StyleBox = null
	if tex == null:
		box = _flat_button(ui)
	else:
		var patch := StyleBoxTexture.new()
		patch.texture = tex
		patch.texture_margin_left = BUTTON_MARGIN_H
		patch.texture_margin_top = BUTTON_MARGIN_V
		patch.texture_margin_right = BUTTON_MARGIN_H
		patch.texture_margin_bottom = BUTTON_MARGIN_V
		patch.content_margin_left = BUTTON_PAD_H
		patch.content_margin_right = BUTTON_PAD_H
		patch.content_margin_top = BUTTON_PAD_V
		patch.content_margin_bottom = BUTTON_PAD_V
		if state == "disabled":
			patch.modulate_color = Color(1.0, 1.0, 1.0, 0.45)
		box = patch
	_boxes[key] = box
	return box


## Nine-patch box for text fields.
static func field_box(ui: UiTune, focused: bool) -> StyleBox:
	var tint := ui.accent if focused else Color(0.56, 0.63, 0.92, 0.75)
	return _surface(PANEL_PATH, PANEL_MARGIN, PANEL_MARGIN, tint, 8.0, 4.0, 1.0, "field:%s" % str(focused))


## Nine-patch keycap box used by KeyHint rows.
static func keycap_style(ui: UiTune) -> StyleBox:
	var key := "keycap:%d" % ui.small_size
	if _boxes.has(key):
		return _boxes[key] as StyleBox
	var tex := texture(KEYCAP_PATH)
	var box: StyleBox = null
	if tex == null:
		box = _flat_button(ui)
	else:
		var patch := StyleBoxTexture.new()
		patch.texture = tex
		patch.texture_margin_left = KEYCAP_MARGIN
		patch.texture_margin_top = KEYCAP_MARGIN
		patch.texture_margin_right = KEYCAP_MARGIN
		patch.texture_margin_bottom = KEYCAP_MARGIN
		patch.content_margin_left = KEYCAP_PAD_H
		patch.content_margin_right = KEYCAP_PAD_H
		patch.content_margin_top = KEYCAP_PAD_V
		patch.content_margin_bottom = KEYCAP_PAD_V + 2.0
		box = patch
	_boxes[key] = box
	return box


## Chunky pixel frame around a colour swatch button.
static func swatch_frame_style(ui: UiTune, hot: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.04, 0.1, 1.0)
	style.border_color = ui.accent if hot else Color(0.58, 0.65, 0.94, 0.62)
	style.set_border_width_all(2)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


## Track and grabber for pixel scrollbars (tuning panel list).
static func scroll_style(ui: UiTune, part: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 0
	style.corner_radius_top_right = 0
	style.corner_radius_bottom_left = 0
	style.corner_radius_bottom_right = 0
	style.set_border_width_all(1)
	if part == "scroll":
		style.bg_color = Color(0.035, 0.045, 0.11, 0.8)
		style.border_color = Color(0.2, 0.24, 0.44, 0.6)
		style.content_margin_left = 5.0
		style.content_margin_right = 5.0
		style.content_margin_top = 5.0
		style.content_margin_bottom = 5.0
	else:
		style.bg_color = ui.accent if part != "grabber" else Color(0.56, 0.64, 0.94, 1.0)
		style.border_color = Color(0.04, 0.05, 0.11, 0.9)
		style.content_margin_left = 4.0
		style.content_margin_right = 4.0
		style.content_margin_top = 4.0
		style.content_margin_bottom = 4.0
	return style


# --- Labels and buttons ------------------------------------------------------

static func label(text: String, font_size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	var used := scaled(font_size)
	node.text = text
	node.add_theme_font_override("font", font(font_kind_for_size(used)))
	node.add_theme_font_size_override("font_size", used)
	node.add_theme_color_override("font_color", color)
	node.horizontal_alignment = alignment
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Label that always uses a specific font kind ("bold", "body", "mono").
static func label_as(text: String, kind: String, font_size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := label(text, font_size, color, alignment)
	node.add_theme_font_override("font", font(kind))
	return node


static func add_outline(label_node: Label, size: int, color: Color = OUTLINE) -> void:
	label_node.add_theme_constant_override("outline_size", size)
	label_node.add_theme_color_override("font_outline_color", color)


static func add_shadow(label_node: Label, offset: Vector2 = Vector2(2.0, 3.0), color: Color = Color(0.0, 0.0, 0.0, 0.55)) -> void:
	label_node.add_theme_color_override("font_shadow_color", color)
	label_node.add_theme_constant_override("shadow_offset_x", int(round(offset.x)))
	label_node.add_theme_constant_override("shadow_offset_y", int(round(offset.y)))
	label_node.add_theme_constant_override("shadow_outline_size", 0)


## Big heading that sits straight on the screen: bold, outlined and shadowed.
static func heading(text: String, size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, outline: int = 6) -> Label:
	var node := label_as(text, "bold", size, color, alignment)
	add_outline(node, outline)
	add_shadow(node, Vector2(maxf(2.0, size * 0.055), maxf(3.0, size * 0.08)))
	return node


## Small mono caption with outline and shadow, readable on any backdrop.
static func caption(text: String, size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := label_as(text, "mono", size, color, alignment)
	add_outline(node, 4)
	add_shadow(node, Vector2(1.5, 2.0))
	return node


## Pixel-flat background and fill for a ProgressBar, so it never falls back
## to Godot's default theme.
static func style_bar(bar: ProgressBar, fill: Color) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.06, 0.14, 0.88)
	back.border_color = Color(0.4, 0.47, 0.76, 0.85)
	back.set_border_width_all(2)
	var front := StyleBoxFlat.new()
	front.bg_color = fill
	front.border_color = fill.lightened(0.35)
	front.border_width_top = 1
	front.border_width_left = 1
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", front)


static func style_button(button: Button, ui: UiTune, gold: bool = false) -> void:
	button.add_theme_font_override("font", font("bold"))
	button.add_theme_font_size_override("font_size", scaled(ui.body_size))
	var main := INK if gold else ui.text
	var hot := INK if gold else ui.accent
	button.add_theme_color_override("font_color", main)
	button.add_theme_color_override("font_hover_color", hot)
	button.add_theme_color_override("font_pressed_color", hot)
	button.add_theme_color_override("font_focus_color", hot)
	button.add_theme_color_override("font_disabled_color", ui.text_dim)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, button_box(state, ui, gold))
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Borderless text menu entry (pause menu, world map links): no box at all,
## accent colour and a soft outline/shadow keep it readable straight on screen.
static func style_menu_button(button: Button, ui: UiTune, font_size: int = -1) -> void:
	button.add_theme_font_override("font", font("bold"))
	button.add_theme_font_size_override("font_size", scaled(font_size if font_size > 0 else ui.body_size))
	button.add_theme_color_override("font_color", ui.text)
	button.add_theme_color_override("font_hover_color", ui.accent)
	button.add_theme_color_override("font_pressed_color", ui.accent)
	button.add_theme_color_override("font_focus_color", ui.accent)
	button.add_theme_color_override("font_disabled_color", ui.text_dim)
	button.add_theme_color_override("font_outline_color", OUTLINE)
	button.add_theme_constant_override("outline_size", 5)
	button.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	button.add_theme_constant_override("shadow_offset_x", 2)
	button.add_theme_constant_override("shadow_offset_y", 2)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_check(check: CheckBox, ui: UiTune) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		check.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	check.add_theme_font_override("font", font("body"))
	check.add_theme_font_size_override("font_size", scaled(ui.small_size))
	check.add_theme_color_override("font_color", ui.text)
	check.add_theme_color_override("font_hover_color", ui.accent)
	check.add_theme_color_override("font_pressed_color", ui.accent)
	check.add_theme_color_override("font_focus_color", ui.accent)
	var on := texture(CHECK_ON_PATH)
	var off := texture(CHECK_OFF_PATH)
	if on != null and off != null:
		check.add_theme_icon_override("checked", on)
		check.add_theme_icon_override("unchecked", off)
		check.add_theme_icon_override("checked_disabled", on)
		check.add_theme_icon_override("unchecked_disabled", off)
	check.add_theme_constant_override("h_separation", 8)
	check.focus_mode = Control.FOCUS_NONE


## Turns a ColorPickerButton into a bare swatch: the pixel frame around it is
## drawn by a swatch_frame_style panel, so the swatch keeps its crisp rim.
static func style_swatch_picker(picker: ColorPickerButton, _ui: UiTune) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		picker.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	picker.focus_mode = Control.FOCUS_NONE
	picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_option(option: OptionButton, ui: UiTune) -> void:
	option.add_theme_font_override("font", font("body"))
	option.add_theme_font_size_override("font_size", scaled(ui.small_size))
	option.add_theme_color_override("font_color", ui.text)
	option.add_theme_color_override("font_hover_color", ui.accent)
	option.add_theme_color_override("font_pressed_color", ui.accent)
	option.add_theme_color_override("font_focus_color", ui.accent)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		option.add_theme_stylebox_override(state, button_box(state, ui))
	option.focus_mode = Control.FOCUS_NONE


static func style_line_edit(edit: LineEdit, ui: UiTune) -> void:
	edit.add_theme_font_override("font", font("body"))
	edit.add_theme_font_size_override("font_size", scaled(ui.small_size))
	edit.add_theme_color_override("font_color", ui.text)
	edit.add_theme_color_override("font_placeholder_color", ui.text_dim)
	edit.add_theme_color_override("caret_color", ui.accent)
	edit.add_theme_stylebox_override("normal", field_box(ui, false))
	edit.add_theme_stylebox_override("focus", field_box(ui, true))


static func format_number(value: int) -> String:
	var digits := str(absi(value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	result = digits + result
	return ("-" if value < 0 else "") + result


static func clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func _load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func _flat_panel(tint: Color, pad_h: float, pad_v: float, alpha_scale: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.15, clampf(0.92 * alpha_scale, 0.0, 1.0))
	style.border_color = tint
	style.set_border_width_all(2)
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	return style


static func _flat_button(ui: UiTune) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.1)
	style.border_color = ui.panel_border
	style.set_border_width_all(2)
	style.content_margin_left = float(BUTTON_PAD_H)
	style.content_margin_right = float(BUTTON_PAD_H)
	style.content_margin_top = float(BUTTON_PAD_V)
	style.content_margin_bottom = float(BUTTON_PAD_V)
	return style
