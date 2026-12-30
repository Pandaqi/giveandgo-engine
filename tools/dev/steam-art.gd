extends SceneTree
## Steam store art in the Pop Ticket look, drawn from the real game assets: the
## Go Crew in the in-game outline shader on a pop burst, with the game fonts.
## Renders hero key art, every Steam capsule, library logo, page background and
## client icons into `out=<folder>`; `variant=a|b|c` renders the A/B capsule set
## instead. Run it via `python tools/dev/marketing.py`. Branding args: title,
## tagline, short, players, sticker, footer (from the plan's store.branding).

const SHEET_PATH := "res://giveandgo-engine/modules/players/art/players-compact.png"
const BALL_PATH := "res://giveandgo-engine/modules/balls/art/ball.png"
const BURST_PATH := "res://giveandgo-engine/core/ui/art/burst.png"
const CHECKER_PATH := "res://giveandgo-engine/core/ui/art/checker_band.png"

const INK := Color(0.05, 0.05, 0.12, 1.0)
var BACKDROP := Color(0.04, 0.055, 0.13, 1.0)
var HALFTONE := Color(0.11, 0.14, 0.27, 0.75)
var YELLOW := Color(1.0, 0.82, 0.25, 1.0)
var PINK := Color(1.0, 0.36, 0.55, 1.0)
var CYAN := Color(0.32, 0.9, 0.95, 1.0)
var CREAM := Color(1.0, 0.95, 0.84, 1.0)
## Wizard in coral, Explorer in teal, Knight in amber, Dragon in violet: the
## team-cloth colours of the in-game shader (PlayerPicks.COLORS).
const CREW: Array[Dictionary] = [
	{"row": 0, "color": Color(1.0, 0.435, 0.38, 1.0), "frame": PlayerAnim.Frame.THROW},
	{"row": 1, "color": Color(0.133, 0.78, 0.72, 1.0), "frame": PlayerAnim.Frame.KICK},
	{"row": 2, "color": Color(1.0, 0.796, 0.278, 1.0), "frame": PlayerAnim.Frame.CHEER},
	{"row": 3, "color": Color(0.655, 0.545, 0.98, 1.0), "frame": PlayerAnim.Frame.CATCH},
]
## Variant c swaps the crew: Chef, Robot, Astronaut and Viking take the stage.
const ALT_CREW: Array[Dictionary] = [
	{"row": 6, "color": Color(1.0, 0.435, 0.38, 1.0), "frame": PlayerAnim.Frame.THROW},
	{"row": 7, "color": Color(0.133, 0.78, 0.72, 1.0), "frame": PlayerAnim.Frame.KICK},
	{"row": 8, "color": Color(1.0, 0.796, 0.278, 1.0), "frame": PlayerAnim.Frame.CHEER},
	{"row": 10, "color": Color(0.655, 0.545, 0.98, 1.0), "frame": PlayerAnim.Frame.CATCH},
]
const FEET_OFFSET := 14.0

class Layer extends Node2D:
	var painter: Callable

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)

var _args: Dictionary = {}
var _bold: Font
var _burst_tex: Texture2D
var _checker_tex: Texture2D
var _ball_tex: Texture2D
var _sheet_image: Image
var _frames: Dictionary = {}
var variant: String = "a"
var _variant_mode: bool = false
var _crew_swap: bool = false

func _initialize() -> void:
	for raw in OS.get_cmdline_user_args():
		var eq := raw.find("=")
		if eq >= 0:
			_args[raw.substr(0, eq)] = raw.substr(eq + 1)
	_run.call_deferred()

func _run() -> void:
	var out_dir := str(_args.get("out", ""))
	if out_dir.is_empty():
		printerr("steam-art: pass out=<folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	_variant_mode = _args.has("variant")
	variant = str(_args.get("variant", "a"))
	_apply_variant()
	_bold = UiKit.font("bold")
	_checker_tex = load(CHECKER_PATH) as Texture2D
	_ball_tex = load(BALL_PATH) as Texture2D
	var sheet := load(SHEET_PATH) as Texture2D
	_sheet_image = sheet.get_image() if sheet != null else null
	if _sheet_image != null:
		if _sheet_image.is_compressed():
			_sheet_image.decompress()
		_sheet_image.convert(Image.FORMAT_RGBA8)
	_burst_tex = _clean_burst()
	for spec in _specs():
		var image := await _render(spec)
		if image == null:
			continue
		image.convert(Image.FORMAT_RGBA8)
		image.save_png(out_dir.path_join(str(spec["file"])))
		print("steam-art: %s (%dx%d)" % [spec["file"], image.get_width(), image.get_height()])
	quit(0)

## A/B capsule test palettes: a is the shipped look, b is a warm seasonal
## harvest palette, c is a cool midnight palette with the swapped crew.
func _apply_variant() -> void:
	if variant == "b":
		BACKDROP = Color(0.13, 0.055, 0.06, 1.0)
		HALFTONE = Color(0.27, 0.13, 0.11, 0.75)
		YELLOW = Color(1.0, 0.74, 0.24, 1.0)
		PINK = Color(0.95, 0.33, 0.22, 1.0)
		CYAN = Color(0.35, 0.83, 0.6, 1.0)
		CREAM = Color(1.0, 0.94, 0.8, 1.0)
	elif variant == "c":
		BACKDROP = Color(0.03, 0.035, 0.08, 1.0)
		HALFTONE = Color(0.1, 0.13, 0.26, 0.75)
		YELLOW = Color(0.42, 0.92, 0.95, 1.0)
		PINK = Color(0.62, 0.45, 1.0, 1.0)
		CYAN = Color(0.7, 0.95, 0.48, 1.0)
		CREAM = Color(0.92, 0.96, 1.0, 1.0)
		_crew_swap = true

## The shared pop burst has a baked ink shadow; keep only the bright star so
## the art can tint a clean silhouette in any colour.
func _clean_burst() -> Texture2D:
	var source := load(BURST_PATH) as Texture2D
	var image := source.get_image() if source != null else null
	if image == null:
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var clean := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			var bright := c.a > 0.1 and maxf(c.r, maxf(c.g, c.b)) > 0.45
			clean.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0) if bright else Color(1.0, 1.0, 1.0, 0.0))
	return ImageTexture.create_from_image(clean)

func _specs() -> Array[Dictionary]:
	if _variant_mode:
		return [{"file": "keyart-1920x1080.png", "kind": "wide", "w": 1920, "h": 1080}, {"file": "main-capsule-616x353.png", "kind": "wide", "w": 616, "h": 353}]
	var specs: Array[Dictionary] = [
		{"file": "keyart-1920x1080.png", "kind": "wide", "w": 1920, "h": 1080},
		{"file": "main-capsule-1232x706.png", "kind": "wide", "w": 1232, "h": 706},
		{"file": "small-capsule-462x174.png", "kind": "small", "w": 462, "h": 174},
		{"file": "header-capsule-460x215.png", "kind": "header", "w": 460, "h": 215},
		{"file": "vertical-capsule-374x448.png", "kind": "vertical", "w": 374, "h": 448},
		{"file": "library-capsule-600x900.png", "kind": "library", "w": 600, "h": 900},
		{"file": "library-hero-3840x1240.png", "kind": "library_hero", "w": 3840, "h": 1240},
		{"file": "library-logo-1280x720.png", "kind": "logo", "w": 1280, "h": 720},
		{"file": "page-background-1438x810.png", "kind": "page_bg", "w": 1438, "h": 810},
		{"file": "community-icon-184x184.png", "kind": "icon", "w": 184, "h": 184},
	]
	for icon_size: int in [256, 64, 48, 32, 16]:
		specs.append({"file": "client-icon-%d.png" % icon_size, "kind": "icon", "w": icon_size, "h": icon_size})
	return specs

func _render(spec: Dictionary) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(int(spec["w"]), int(spec["h"]))
	vp.transparent_bg = str(spec["kind"]) == "logo"
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.disable_3d = true
	vp.gui_disable_input = true
	root.add_child(vp)
	_build(vp, _layout(str(spec["kind"]), float(spec["w"]), float(spec["h"])))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	return image

func _build(vp: SubViewport, lay: Dictionary) -> void:
	var art := Node2D.new()
	vp.add_child(art)
	var back := Layer.new()
	back.painter = _paint.bind(lay, false)
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.add_child(back)
	for member: Dictionary in lay["crew"]:
		var sprite := Sprite2D.new()
		sprite.texture = _frame_texture(int(member["row"]), int(member["frame"]))
		var mat := PixelOutline.unique_material(PixelOutline.WIDTH_DEFAULT, PixelOutline.DEFAULT_COLOR,
			3, Color(1.0, 1.0, 1.0, 0.52))
		mat.set_shader_parameter("tint_cloth", true)
		sprite.material = mat
		sprite.modulate = member["color"]
		sprite.flip_h = bool(member["flip"])
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = member["pos"]
		sprite.scale = Vector2(member["scale"], member["scale"])
		sprite.z_index = 1
		art.add_child(sprite)
	var ball: Variant = lay["ball"]
	if ball != null and _ball_tex != null:
		var sprite := Sprite2D.new()
		sprite.texture = _ball_tex
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = ball["pos"]
		sprite.rotation = ball["rot"]
		sprite.scale = Vector2(ball["scale"], ball["scale"])
		sprite.z_index = 2
		art.add_child(sprite)
	var front := Layer.new()
	front.painter = _paint.bind(lay, true)
	front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	front.z_index = 3
	art.add_child(front)

func _frame_texture(row: int, frame: int) -> Texture2D:
	var key := "%d:%d" % [row, frame]
	if _frames.has(key):
		return _frames[key] as Texture2D
	if _sheet_image == null:
		return null
	var px := int(PlayerVisuals.COMPACT_FRAME_SIZE)
	var created := ImageTexture.create_from_image(_sheet_image.get_region(Rect2i(frame * px, row * px, px, px)))
	_frames[key] = created
	return created

# --- Layouts ---------------------------------------------------------------

func _blank(w: float, h: float) -> Dictionary:
	return {"w": w, "h": h, "bg": true, "halftone": true, "step": 40.0, "dots": HALFTONE,
		"bursts": [], "checkers": [], "stars": [], "crew": [], "ball": null, "ribbons": [], "texts": []}

func _layout(kind: String, w: float, h: float) -> Dictionary:
	match kind:
		"wide":
			return _wide(w, h)
		"small":
			return _small(w, h)
		"header":
			return _header(w, h)
		"vertical":
			return _vertical(w, h)
		"library":
			return _library(w, h)
		"library_hero":
			return _library_hero(w, h)
		"logo":
			return _logo(w, h)
		"page_bg":
			return _page_bg(w, h)
	return _icon(w, h)

## Key art 1920 x 1080 and the main capsule share one layout (u = h / 1080).
func _wide(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	var u := h / 1080.0
	var cx := w * 0.5
	lay["step"] = 46.0 * u
	_burst(lay, cx, 660 * u, 980 * u, YELLOW, 15.0)
	_burst(lay, cx, 660 * u, 660 * u, Color(PINK, 0.94), -12.0)
	_burst(lay, 170 * u, 900 * u, 300 * u, Color(CYAN, 0.35), 30.0)
	_burst(lay, w - 160 * u, 880 * u, 290 * u, Color(PINK, 0.32), 8.0)
	_checker(lay, Vector2(0, 0), Vector2(w, 24 * u), YELLOW, 3.0 * u)
	_checker(lay, Vector2(0, h - 24 * u), Vector2(w, 24 * u), PINK, 3.0 * u)
	_crew_group(lay, [cx - 540 * u, cx - 170 * u, cx + 170 * u, cx + 540 * u],
		[958 * u, 962 * u, 948 * u, 958 * u], 11.5 * u, [false, false, true, true])
	_ball(lay, cx - 2 * u, 860 * u, 2.6 * u, -0.25)
	_ribbon(lay, "GIVE & GO", 180 * u, 86 * u, int(46 * u), CYAN, -4.0)
	_ribbon(lay, str(_args.get("players", "1–8 PLAYERS")), w - 200 * u, 82 * u, int(40 * u), PINK, 4.0)
	_text(lay, str(_args.get("title", "GIVE & GO")), int(228 * u), cx, 332 * u, YELLOW, 22.0 * u)
	_text(lay, str(_args.get("tagline", "LOCAL CO-OP PARTY BRAWLER  ·  5 MODES")), int(52 * u), cx, 425 * u, CREAM, 9.0 * u)
	_ribbon(lay, str(_args.get("sticker", "GRAB  ·  PASS  ·  POP!")), cx, h - 66 * u, int(56 * u), YELLOW, -1.5)
	_stars(lay, 16, 7, 60 * u, 110 * u, w - 60 * u, h - 80 * u, 26.0 * u)
	return lay

func _small(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["step"] = 22.0
	_burst(lay, 231, 83, 250, YELLOW, 15.0)
	_burst(lay, 231, 83, 160, Color(PINK, 0.95), -12.0)
	_burst(lay, 40, 150, 90, Color(CYAN, 0.35), 20.0)
	_burst(lay, 424, 28, 90, Color(PINK, 0.32), 10.0)
	_checker(lay, Vector2(0, 0), Vector2(w, 8), YELLOW, 1.0)
	_checker(lay, Vector2(0, h - 8), Vector2(w, 8), PINK, 1.0)
	_text(lay, str(_args.get("title", "GIVE & GO")), 62, 231, 96, YELLOW, 9.0)
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), 20, 231, 132, CREAM, 4.0)
	_stars(lay, 5, 5, 16, 30, 446, 146, 9.0)
	return lay

func _header(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["step"] = 24.0
	_burst(lay, 230, 106, 260, YELLOW, 15.0)
	_burst(lay, 230, 106, 164, Color(PINK, 0.95), -12.0)
	_burst(lay, 42, 158, 96, Color(CYAN, 0.35), 22.0)
	_burst(lay, 420, 34, 96, Color(PINK, 0.32), 10.0)
	_checker(lay, Vector2(0, 0), Vector2(w, 8), YELLOW, 1.0)
	_checker(lay, Vector2(0, h - 8), Vector2(w, 8), PINK, 1.0)
	_crew_group(lay, [124.0, 206.0, 288.0, 370.0], [204.0, 197.0, 204.0, 197.0], 2.0, [false, false, true, true])
	_text(lay, str(_args.get("title", "GIVE & GO")), 54, 230, 62, YELLOW, 8.0)
	_ribbon(lay, str(_args.get("players", "1–8 PLAYERS")), 230, 86, 18, CREAM, -1.5)
	_stars(lay, 6, 3, 14, 26, 446, 190, 8.0)
	return lay

func _vertical(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["step"] = 26.0
	_burst(lay, 187, 290, 470, YELLOW, 15.0)
	_burst(lay, 187, 290, 300, Color(PINK, 0.94), -12.0)
	_burst(lay, 30, 400, 110, Color(CYAN, 0.35), 25.0)
	_burst(lay, 350, 150, 100, Color(PINK, 0.32), 8.0)
	_checker(lay, Vector2(0, 0), Vector2(w, 10), YELLOW, 1.25)
	_checker(lay, Vector2(0, h - 10), Vector2(w, 10), PINK, 1.25)
	_ribbon(lay, "GIVE & GO", 74, 40, 20, CYAN, -4.0)
	_text(lay, str(_args.get("title", "GIVE & GO")), 52, 187, 104, YELLOW, 8.0)
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), 18, 187, 134, CREAM, 4.0)
	_crew(lay, 0, 105, 258, 3.5, false)
	_crew(lay, 1, 272, 262, 3.5, false)
	_crew(lay, 2, 105, 380, 3.5, true)
	_crew(lay, 3, 272, 382, 3.5, true)
	_ball(lay, 187, 322, 1.15, -0.2)
	_ribbon(lay, str(_args.get("sticker", "GRAB · PASS · POP!")), 187, 414, 25, YELLOW, -1.5)
	_stars(lay, 8, 9, 14, 50, 360, 400, 10.0)
	return lay

func _library(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["step"] = 34.0
	_burst(lay, 300, 520, 690, YELLOW, 15.0)
	_burst(lay, 300, 520, 440, Color(PINK, 0.94), -12.0)
	_burst(lay, 60, 760, 180, Color(CYAN, 0.35), 25.0)
	_burst(lay, 552, 250, 170, Color(PINK, 0.32), 8.0)
	_checker(lay, Vector2(0, 0), Vector2(w, 18), YELLOW, 2.25)
	_checker(lay, Vector2(0, h - 18), Vector2(w, 18), PINK, 2.25)
	_ribbon(lay, "GIVE & GO", 104, 58, 27, CYAN, -4.0)
	_ribbon(lay, str(_args.get("players", "1–8 PLAYERS")), 506, 58, 22, PINK, 4.0)
	_text(lay, str(_args.get("title", "GIVE & GO")), 86, 300, 164, YELLOW, 13.0)
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), 24, 300, 202, CREAM, 6.0)
	_crew(lay, 0, 170, 446, 5.2, false)
	_crew(lay, 1, 430, 456, 5.2, false)
	_crew(lay, 2, 170, 696, 5.2, true)
	_crew(lay, 3, 430, 704, 5.2, true)
	_ball(lay, 300, 590, 2.1, -0.25)
	_ribbon(lay, str(_args.get("sticker", "GRAB  ·  PASS  ·  POP!")), 300, 764, 38, YELLOW, -1.5)
	_text(lay, str(_args.get("footer", "5 MODES  ·  ONE SCREEN")), 26, 300, 834, CREAM, 6.0)
	_stars(lay, 14, 13, 24, 70, 576, 840, 16.0)
	return lay

## Library hero: Steam overlays the library logo in the centre, so this is
## pure key art with the crew flanking an open burst and no text.
func _library_hero(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["step"] = 56.0
	_burst(lay, 1920, 660, 1200, YELLOW, 15.0)
	_burst(lay, 1920, 660, 780, Color(PINK, 0.94), -12.0)
	_burst(lay, 1075, 880, 430, Color(CYAN, 0.35), 26.0)
	_burst(lay, 2765, 880, 430, Color(PINK, 0.35), 8.0)
	_burst(lay, 560, 310, 320, Color(CYAN, 0.42), 30.0)
	_burst(lay, 3280, 900, 340, Color(PINK, 0.40), 8.0)
	_burst(lay, 960, 1050, 240, Color(YELLOW, 0.35), 18.0)
	_burst(lay, 2880, 250, 250, Color(YELLOW, 0.38), -8.0)
	_checker(lay, Vector2(0, 0), Vector2(w, 26), YELLOW, 3.25)
	_checker(lay, Vector2(0, h - 26), Vector2(w, 26), PINK, 3.25)
	_crew_group(lay, [900.0, 1250.0, 2590.0, 2940.0], [1084.0, 1092.0, 1072.0, 1088.0], 15.0, [false, false, true, true])
	_ball(lay, 1560, 910, 4.0, -0.25)
	_stars(lay, 30, 21, 120.0, 110.0, 3720.0, 1140.0, 40.0)
	return lay

func _logo(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg"] = false
	lay["halftone"] = false
	_burst(lay, 640, 372, 620, YELLOW, 15.0)
	_burst(lay, 640, 372, 400, Color(PINK, 0.94), -12.0)
	_text(lay, str(_args.get("title", "GIVE & GO")), 168, 640, 408, YELLOW, 18.0)
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), 40, 640, 472, CREAM, 8.0)
	return lay

func _page_bg(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["dots"] = Color(0.11, 0.14, 0.27, 0.5)
	_burst(lay, 150, 720, 420, Color(PINK, 0.16), 15.0)
	_burst(lay, 1300, 110, 380, Color(CYAN, 0.13), -10.0)
	_burst(lay, 720, 420, 640, Color(YELLOW, 0.07), 8.0)
	_burst(lay, 1240, 760, 220, Color(YELLOW, 0.10), 20.0)
	_checker(lay, Vector2(0, 0), Vector2(w, 14), YELLOW, 1.75)
	_checker(lay, Vector2(0, h - 14), Vector2(w, 14), PINK, 1.75)
	_stars(lay, 10, 31, 60, 60, 1380, 750, 14.0)
	return lay

func _icon(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	var s := w / 256.0
	lay["halftone"] = false
	_burst(lay, 128 * s, 128 * s, 252 * s, YELLOW, 12.0)
	_burst(lay, 128 * s, 128 * s, 190 * s, Color(PINK, 0.96), -16.0)
	_ball(lay, 128 * s, 136 * s, 5.2 * s, -0.22)
	return lay

# --- Layout helpers --------------------------------------------------------

func _burst(lay: Dictionary, x: float, y: float, d: float, color: Color, rot_deg: float) -> void:
	(lay["bursts"] as Array).append({"pos": Vector2(x, y), "d": d, "color": color, "rot": deg_to_rad(rot_deg)})

func _checker(lay: Dictionary, pos: Vector2, size: Vector2, color: Color, cell: float) -> void:
	(lay["checkers"] as Array).append({"pos": pos, "size": size, "color": color, "cell": cell})

func _stars(lay: Dictionary, count: int, seed_value: int, x0: float, y0: float, x1: float, y1: float, base: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var colors: Array[Color] = [YELLOW, PINK, CYAN, CREAM]
	for index in count:
		var pos := Vector2(rng.randf_range(x0, x1), rng.randf_range(y0, y1))
		(lay["stars"] as Array).append({
			"pos": pos, "size": base * rng.randf_range(0.6, 1.3),
			"color": colors[rng.randi_range(0, colors.size() - 1)],
			"rot": rng.randf_range(0.0, 1.2), "front": index % 3 == 0,
		})

func _crew(lay: Dictionary, index: int, x: float, feet_y: float, scale: float, flip: bool) -> void:
	var source: Dictionary = ALT_CREW[index] if _crew_swap else CREW[index]
	(lay["crew"] as Array).append({
		"row": int(source["row"]), "color": source["color"], "frame": int(source["frame"]),
		"pos": Vector2(x, feet_y - FEET_OFFSET * scale), "scale": scale, "flip": flip,
	})

func _crew_group(lay: Dictionary, xs: Array, feet_ys: Array, scale: float, flips: Array) -> void:
	for index in 4:
		_crew(lay, index, float(xs[index]), float(feet_ys[index]), scale, bool(flips[index]))

func _ball(lay: Dictionary, x: float, y: float, scale: float, rot: float) -> void:
	lay["ball"] = {"pos": Vector2(x, y), "scale": scale, "rot": rot}

func _text(lay: Dictionary, text: String, size: int, cx: float, baseline: float, color: Color, outline: float) -> void:
	var width := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.3
	(lay["texts"] as Array).append({
		"text": text, "size": size, "pos": Vector2(cx - width * 0.5, baseline), "width": width,
		"color": color, "outline": int(round(outline)), "shadow": maxf(2.0, size * 0.05),
	})

func _ribbon(lay: Dictionary, text: String, cx: float, cy: float, size: int, color: Color, angle_deg: float) -> void:
	var width := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	(lay["ribbons"] as Array).append({
		"text": text, "size": size, "pos": Vector2(cx, cy), "color": color,
		"angle": deg_to_rad(angle_deg), "box": Vector2(width + size * 1.15, size * 1.55),
	})

# --- Painting --------------------------------------------------------------

func _paint(canvas: CanvasItem, lay: Dictionary, front: bool) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not front:
		if bool(lay["bg"]):
			canvas.draw_rect(Rect2(0.0, 0.0, float(lay["w"]), float(lay["h"])), BACKDROP, true)
		if bool(lay["halftone"]):
			_halftone(canvas, float(lay["w"]), float(lay["h"]), float(lay["step"]), lay["dots"])
		for burst: Dictionary in lay["bursts"]:
			if _burst_tex != null:
				var d: float = burst["d"]
				canvas.draw_set_transform(burst["pos"], burst["rot"], Vector2.ONE)
				canvas.draw_texture_rect(_burst_tex, Rect2(-d * 0.5, -d * 0.5, d, d), false, burst["color"])
		for strip: Dictionary in lay["checkers"]:
			_checker_strip(canvas, strip)
	for star: Dictionary in lay["stars"]:
		if bool(star["front"]) == front:
			canvas.draw_set_transform(star["pos"], star["rot"], Vector2.ONE)
			var size: float = star["size"]
			canvas.draw_rect(Rect2(-size * 0.5, -size * 0.5, size, size), star["color"], true)
	if front:
		for ribbon: Dictionary in lay["ribbons"]:
			_ribbon_draw(canvas, ribbon)
		for text: Dictionary in lay["texts"]:
			_text_draw(canvas, text)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _halftone(canvas: CanvasItem, w: float, h: float, step: float, color: Color) -> void:
	var dot := maxf(step * 0.1, 2.0)
	for row in int(h / step):
		for col in int(w / step):
			if (row + col) % 2 == 0:
				canvas.draw_rect(Rect2(col * step + step * 0.12, row * step + step * 0.2, dot, dot), color, true)

func _checker_strip(canvas: CanvasItem, strip: Dictionary) -> void:
	if _checker_tex == null:
		return
	var cell: float = strip["cell"]
	var size: Vector2 = strip["size"]
	canvas.draw_set_transform(strip["pos"], 0.0, Vector2(cell, cell))
	canvas.draw_texture_rect(_checker_tex, Rect2(0.0, 0.0, size.x / cell, size.y / cell), true, strip["color"])

func _ribbon_draw(canvas: CanvasItem, ribbon: Dictionary) -> void:
	canvas.draw_set_transform(ribbon["pos"], ribbon["angle"], Vector2.ONE)
	var box: Vector2 = ribbon["box"]
	var font_size: int = ribbon["size"]
	var rect := Rect2(-box.x * 0.5, -box.y * 0.5, box.x, box.y)
	canvas.draw_rect(Rect2(rect.position + Vector2(4.0, 5.0), box), Color(0.0, 0.0, 0.0, 0.4), true)
	canvas.draw_rect(rect.grow(4.0), INK, true)
	canvas.draw_rect(rect, ribbon["color"], true)
	var width := _bold.get_string_size(ribbon["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string(_bold, Vector2(-width * 0.5, font_size * 0.34), ribbon["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)

func _text_draw(canvas: CanvasItem, text: Dictionary) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pos: Vector2 = text["pos"]
	var width: float = text["width"]
	var size: int = text["size"]
	var shadow: float = text["shadow"]
	canvas.draw_string(_bold, pos + Vector2(shadow, shadow), text["text"], HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0.0, 0.0, 0.0, 0.5))
	if int(text["outline"]) > 0:
		canvas.draw_string_outline(_bold, pos, text["text"], HORIZONTAL_ALIGNMENT_CENTER, width, size, int(text["outline"]), INK)
	canvas.draw_string(_bold, pos, text["text"], HORIZONTAL_ALIGNMENT_CENTER, width, size, text["color"])
