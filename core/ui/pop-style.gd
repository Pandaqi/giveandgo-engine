class_name PopStyle
extends RefCounted
## Signature "Pop Ticket" motif for every game in the series: an ink-dark
## field, a rotating twelve-point pop burst behind titles, two-row checker
## strips along screen and panel edges, slanted sticker tags and short fades
## between scenes. The same checker tops the bouncy pads inside the arenas.
## Every helper is safe when the texture is missing (it simply skips), and
## off-screen logic never depends on the animation state.

const INK := Color(0.05, 0.05, 0.12, 1.0)
const POP_YELLOW := Color(1.0, 0.82, 0.25, 1.0)
const POP_PINK := Color(1.0, 0.36, 0.55, 1.0)
const POP_CYAN := Color(0.32, 0.9, 0.95, 1.0)
const CREAM := Color(1.0, 0.95, 0.84, 1.0)
const BACKDROP := Color(0.04, 0.055, 0.13, 1.0)
const HALFTONE := Color(0.11, 0.14, 0.27, 0.55)
const BURST_PATH := "res://giveandgo-engine/core/ui/art/burst.png"
const CHECKER_PATH := "res://giveandgo-engine/core/ui/art/checker_band.png"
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


## Big slowly spinning pop burst; put it behind a title and tint it with the
## screen accent. Returns the node (or null when the burst art is missing).
static func add_burst(parent: Control, center: Vector2, diameter: float, color: Color, spin_speed: float = BURST_SPIN) -> TextureRect:
	var tex := texture(BURST_PATH)
	if parent == null or tex == null:
		return null
	var node := TextureRect.new()
	node.name = "PopBurst"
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
	if spin_speed > 0.0 and parent.is_inside_tree():
		var tween := node.create_tween().set_loops()
		tween.tween_property(node, "rotation", TAU, TAU / spin_speed).from(0.0)
	return node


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


## Short ink fade with a checker sweep between screens. Fire and forget; the
## layer lives on the tree root so it survives the scene swap. The next scene
## is loaded on a worker thread while the ink cover fades in, so the loading
## screen keeps moving smoothly instead of stalling on disk I/O.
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
	var band := TextureRect.new()
	band.texture = texture(CHECKER_PATH)
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_TILE
	band.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	band.modulate = Color(POP_YELLOW, 0.0)
	band.position = Vector2(0.0, 348.0)
	band.size = Vector2(1280.0, 24.0)
	layer.add_child(band)
	var tween := layer.create_tween()
	tween.set_parallel(true)
	tween.tween_property(cover, "modulate:a", 1.0, 0.16)
	tween.tween_property(band, "modulate:a", 1.0, 0.16)
	tween.tween_property(band, "scale:x", 1.0, 0.16).from(0.0)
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
	out.tween_property(band, "modulate:a", 0.0, 0.2)
	await out.finished
	layer.queue_free()
	_changing = false


static func is_changing() -> bool:
	return _changing
