class_name PopStyle
extends RefCounted
## Shared "Pass Ticket" visual language for every Give & Go game:
##  - finish-line bands: the simple two-row checker between ink rules, framing
##    the top and bottom of menus, HUDs, panels and the loading screen (the
##    in-arena bouncy pads use the same plain checker top);
##  - the ball seal (burst.png) behind titles, a bold bottle-cap badge;
##  - the twin-chevron pass mark (pass_loop.png): two bold chevrons pointing
##    forward (>>) with a pinstripe groove, diamond notch and speed dots, the
##    Give & Go emblem;
##  - slanted ticket stickers and a short ink-fade loading screen with finish
##    bands, the pass mark and a tiling dither field.
## Every helper is safe when a texture is missing (it simply skips), and
## off-screen logic never depends on the animation state.

const INK := Color(0.05, 0.05, 0.12, 1.0)
const POP_YELLOW := Color(1.0, 0.82, 0.25, 1.0)
const POP_PINK := Color(1.0, 0.36, 0.55, 1.0)
const POP_CYAN := Color(0.32, 0.9, 0.95, 1.0)
const CREAM := Color(1.0, 0.95, 0.84, 1.0)
const BACKDROP := Color(0.04, 0.055, 0.13, 1.0)
const HALFTONE := Color(0.11, 0.14, 0.27, 0.55)
const BURST_PATH := "res://giveandgo-engine/core/ui/art/burst.png"
const PASS_LOOP_PATH := "res://giveandgo-engine/core/ui/art/icons/pass_loop.png"
const CHECKER_PATH := "res://giveandgo-engine/core/ui/art/checker_band.png"
const FINISH_BAND_PATH := "res://giveandgo-engine/core/ui/art/icons/finish_band.png"
const FINISH_BAND_SIZE := Vector2(1280.0, 24.0)
const BURST_SPIN := 0.35

static var _textures: Dictionary = {}
static var _changing: bool = false


static func texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path] as Texture2D
	if not ResourceLoader.exists(path):
		_textures[path] = null
		return null
	var loaded := load(path) as Texture2D
	_textures[path] = loaded
	return loaded


## Same soft pixel grid every menu shares as its base layer.
static func add_halftone(parent: Control, color: Color = HALFTONE, area: Vector2 = Vector2(1280.0, 720.0), step: float = 40.0) -> void:
	if parent == null:
		return
	for row in int(area.y / step):
		for col in int(area.x / step):
			if (row + col) % 2 == 0:
				var dot := ColorRect.new()
				dot.color = color
				dot.position = Vector2(col * step + 6.0, row * step + 8.0)
				dot.size = Vector2(4.0, 4.0)
				dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				parent.add_child(dot)


## The Give & Go pass mark: two decorated chevrons pointing forward (>>), with
## pinstripe grooves and speed dots. Static on the pixel grid; mirror with
## `flip_h`. Returns the node (or null when the art is missing).
static func add_pass_loop(parent: Control, center: Vector2, size: float, color: Color, flip_h: bool = false) -> TextureRect:
	var tex := texture(PASS_LOOP_PATH)
	if parent == null or tex == null:
		return null
	var node := TextureRect.new()
	node.name = "PassMark"
	node.texture = tex
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.size = Vector2(size, size)
	node.position = center - Vector2(size, size) * 0.5
	node.modulate = color
	node.flip_h = flip_h
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## The ball seal badge behind a title, tinted with the screen accent. Kept
## static on the pixel grid: pixel art is never rotated. `spin_speed` is
## accepted for old callers but no longer used. Returns the node (or null).
static func add_burst(parent: Control, center: Vector2, diameter: float, color: Color, _spin_speed: float = BURST_SPIN) -> TextureRect:
	var tex := texture(BURST_PATH)
	if parent == null or tex == null:
		return null
	var node := TextureRect.new()
	node.name = "BallSeal"
	node.texture = tex
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.size = Vector2(diameter, diameter)
	node.position = center - Vector2(diameter, diameter) * 0.5
	node.pivot_offset = Vector2(diameter, diameter) * 0.5
	node.modulate = color
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## One finish-line band: two plain checker rows between ink rules (the simple
## look the series keeps). Stretches across `width` at `top_left`; set
## `flipped` for the bottom edge so the checks mirror inward.
static func add_finish_band(parent: Control, top_left: Vector2, width: float, color: Color, height: float = 24.0, flipped: bool = false) -> TextureRect:
	var tex := texture(FINISH_BAND_PATH)
	if parent == null or tex == null:
		return null
	var node := TextureRect.new()
	node.name = "FinishBand"
	node.texture = tex
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.size = Vector2(width, height)
	node.custom_minimum_size = Vector2(width, height)
	node.position = top_left
	node.modulate = color
	node.flip_v = flipped
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## Top and bottom finish-line bands of a whole screen or panel.
static func add_finish_edges(parent: Control, area_size: Vector2, top_color: Color, bottom_color: Color, band: float = 24.0) -> void:
	add_finish_band(parent, Vector2.ZERO, area_size.x, top_color, band, false)
	add_finish_band(parent, Vector2(0.0, area_size.y - band), area_size.x, bottom_color, band, true)


## Tileable two-row checker band, the motif's edge stripe. Works both on a
## free Control (position + width) and inside a BoxContainer (width becomes
## the minimum size; the caller can add SHRINK_CENTER).
static func add_checker_strip(parent: Control, top_left: Vector2, width: float, color: Color, height: float = 8.0) -> TextureRect:
	var tex := texture(CHECKER_PATH)
	if parent == null or tex == null:
		return null
	var node := TextureRect.new()
	node.name = "PopChecker"
	node.texture = tex
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_TILE
	node.size = Vector2(width, height)
	node.custom_minimum_size = Vector2(width, height)
	node.position = top_left
	node.modulate = color
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## Slanted ribbon sticker with a short shout; one sticker per screen.
static func add_sticker(parent: Control, ui: UiTune, text: String, top_left: Vector2, color: Color, rotation_deg: float = -4.0) -> PanelContainer:
	if parent == null or ui == null:
		return null
	var tag := PanelContainer.new()
	tag.name = "PopSticker"
	tag.add_theme_stylebox_override("panel", UiKit.ribbon_style(ui, color, 1.0))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = top_left
	tag.rotation = deg_to_rad(rotation_deg)
	tag.pivot_offset = Vector2(64.0, 14.0)
	tag.add_child(UiKit.label_as(text, "bold", ui.small_size, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER))
	parent.add_child(tag)
	return tag


## Light fade-in for a screen section; used on menus and panels on entry.
static func pop_in(node: CanvasItem, delay: float = 0.0) -> void:
	if node == null or not node.is_inside_tree():
		return
	node.modulate.a = 0.0
	var tween := node.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(node, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Loading screen between scenes: ink cover, finish-line bands sweeping in at
## top and bottom, the twin-chevron pass mark and a short LOADING label. Fire
## and forget; the layer lives on the tree root so it survives the scene swap.
## The next scene loads on a worker thread while the cover is fully opaque.
static func change_scene(tree: SceneTree, path: String) -> void:
	if tree == null or path.is_empty() or not ResourceLoader.exists(path) or _changing:
		return
	_changing = true
	var threaded := ResourceLoader.load_threaded_request(path, "PackedScene", true)
	var layer := CanvasLayer.new()
	layer.name = "PopTransition"
	layer.layer = 200
	tree.root.add_child(layer)
	var cover := ColorRect.new()
	cover.color = INK
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.modulate.a = 0.0
	layer.add_child(cover)
	var top_band := TextureRect.new()
	top_band.texture = texture(FINISH_BAND_PATH)
	top_band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_band.stretch_mode = TextureRect.STRETCH_SCALE
	top_band.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_band.modulate = Color(POP_YELLOW, 0.0)
	top_band.position = Vector2(0.0, 0.0)
	top_band.size = Vector2(1280.0, 32.0)
	top_band.pivot_offset = Vector2(640.0, 16.0)
	layer.add_child(top_band)
	var bottom_band := TextureRect.new()
	bottom_band.texture = texture(FINISH_BAND_PATH)
	bottom_band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bottom_band.stretch_mode = TextureRect.STRETCH_SCALE
	bottom_band.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bottom_band.modulate = Color(POP_PINK, 0.0)
	bottom_band.position = Vector2(0.0, 688.0)
	bottom_band.size = Vector2(1280.0, 32.0)
	bottom_band.flip_v = true
	bottom_band.pivot_offset = Vector2(640.0, 16.0)
	layer.add_child(bottom_band)
	var mark := TextureRect.new()
	mark.texture = texture(PASS_LOOP_PATH)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.modulate = Color(POP_CYAN, 0.0)
	mark.size = Vector2(160.0, 160.0)
	mark.position = Vector2(560.0, 244.0)
	mark.pivot_offset = Vector2(80.0, 80.0)
	layer.add_child(mark)
	var caption := Label.new()
	caption.text = "LOADING"
	caption.modulate = Color(CREAM, 0.0)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 28)
	caption.position = Vector2(0.0, 430.0)
	caption.size = Vector2(1280.0, 40.0)
	layer.add_child(caption)
	var tween := layer.create_tween()
	tween.set_parallel(true)
	tween.tween_property(cover, "modulate:a", 1.0, 0.16)
	tween.tween_property(top_band, "modulate:a", 1.0, 0.16)
	tween.tween_property(bottom_band, "modulate:a", 1.0, 0.16)
	tween.tween_property(top_band, "scale:x", 1.0, 0.22).from(0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(bottom_band, "scale:x", 1.0, 0.22).from(0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(mark, "modulate:a", 1.0, 0.2)
	tween.tween_property(mark, "scale", Vector2.ONE, 0.24).from(Vector2(0.6, 0.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(caption, "modulate:a", 1.0, 0.2)
	await tween.finished
	var packed: PackedScene = null
	if threaded == OK:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(path) as PackedScene
	if packed != null:
		tree.change_scene_to_packed(packed)
	else:
		tree.change_scene_to_file(path)
	# Keep the cover fully opaque for a few frames so the new scene's first
	# frame (shader compilation, layout) happens behind the ink, not on screen.
	for _frame in 3:
		await tree.process_frame
	var out := layer.create_tween()
	out.set_parallel(true)
	out.tween_property(cover, "modulate:a", 0.0, 0.2)
	out.tween_property(top_band, "modulate:a", 0.0, 0.2)
	out.tween_property(bottom_band, "modulate:a", 0.0, 0.2)
	out.tween_property(mark, "modulate:a", 0.0, 0.2)
	out.tween_property(caption, "modulate:a", 0.0, 0.2)
	await out.finished
	layer.queue_free()
	_changing = false


static func is_changing() -> bool:
	return _changing
