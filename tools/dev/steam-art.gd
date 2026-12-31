extends SceneTree
const SHEET_PATH := "res://giveandgo-engine/modules/players/art/players-compact.png"
const BALL_PATH := "res://giveandgo-engine/modules/balls/art/ball.png"
const SEAL_PATH := "res://giveandgo-engine/core/ui/art/burst.png"
const LOOP_PATH := "res://giveandgo-engine/core/ui/art/icons/pass_loop.png"
const CHECKER_PATH := "res://giveandgo-engine/core/ui/art/checker_band.png"
const GRID := 2.0
const INK := Color(0.05, 0.05, 0.12, 1.0)
var BACKDROP := Color(0.04, 0.055, 0.13, 1.0)
var YELLOW := Color(1.0, 0.82, 0.25, 1.0)
var PINK := Color(1.0, 0.36, 0.55, 1.0)
var CYAN := Color(0.32, 0.9, 0.95, 1.0)
var CREAM := Color(1.0, 0.95, 0.84, 1.0)
const CREW: Array[Dictionary] = [
	{"row": 0, "color": Color(1.0, 0.435, 0.38, 1.0), "frame": PlayerAnim.Frame.THROW},
	{"row": 1, "color": Color(0.133, 0.78, 0.72, 1.0), "frame": PlayerAnim.Frame.KICK},
	{"row": 2, "color": Color(1.0, 0.796, 0.278, 1.0), "frame": PlayerAnim.Frame.CHEER},
	{"row": 3, "color": Color(0.655, 0.545, 0.98, 1.0), "frame": PlayerAnim.Frame.CATCH},
]
const ALT_CREW: Array[Dictionary] = [
	{"row": 6, "color": Color(1.0, 0.435, 0.38, 1.0), "frame": PlayerAnim.Frame.THROW},
	{"row": 7, "color": Color(0.133, 0.78, 0.72, 1.0), "frame": PlayerAnim.Frame.KICK},
	{"row": 8, "color": Color(1.0, 0.796, 0.278, 1.0), "frame": PlayerAnim.Frame.CHEER},
	{"row": 10, "color": Color(0.655, 0.545, 0.98, 1.0), "frame": PlayerAnim.Frame.CATCH},
]
const FEET_OFFSET := 14.0
const CREW_FRAME := 44.0
class Layer extends Node2D:
	var painter: Callable
	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)
var _args: Dictionary = {}
var _bold: Font
var _seal_tex: Texture2D
var _loop_tex: Texture2D
var _checker_tex: Texture2D
var _ball_tex: Texture2D
var _sheet_image: Image
var _shots: Array[Texture2D] = []
var _shot_names: Array[String] = []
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
	_seal_tex = load(SEAL_PATH) as Texture2D
	_loop_tex = load(LOOP_PATH) as Texture2D
	var sheet := load(SHEET_PATH) as Texture2D
	_sheet_image = sheet.get_image() if sheet != null else null
	if _sheet_image != null:
		if _sheet_image.is_compressed():
			_sheet_image.decompress()
		_sheet_image.convert(Image.FORMAT_RGBA8)
	_load_stills(str(_args.get("stills", "")))
	for spec in _specs():
		var image := await _render(spec)
		if image == null:
			continue
		image.convert(Image.FORMAT_RGBA8)
		image.save_png(out_dir.path_join(str(spec["file"])))
		print("steam-art: %s (%dx%d)" % [spec["file"], image.get_width(), image.get_height()])
	quit(0)
func _load_stills(raw: String) -> void:
	for part in raw.split(";", false):
		var dir := DirAccess.open(part)
		if dir == null:
			continue
		var names: Array[String] = []
		for name in dir.get_files():
			if name.to_lower().ends_with(".png"):
				names.append(name)
		names.sort()
		for name in names:
			if _shots.size() >= 6:
				return
			var image := Image.load_from_file(part.path_join(name))
			if image == null:
				continue
			image.convert(Image.FORMAT_RGBA8)
			_shots.append(ImageTexture.create_from_image(image))
			_shot_names.append(name.to_lower())
func _apply_variant() -> void:
	if variant == "b":
		BACKDROP = Color(0.13, 0.055, 0.06, 1.0)
		YELLOW = Color(1.0, 0.74, 0.24, 1.0)
		PINK = Color(0.95, 0.33, 0.22, 1.0)
		CYAN = Color(0.35, 0.83, 0.6, 1.0)
		CREAM = Color(1.0, 0.94, 0.8, 1.0)
	elif variant == "c":
		BACKDROP = Color(0.03, 0.035, 0.08, 1.0)
		YELLOW = Color(0.42, 0.92, 0.95, 1.0)
		PINK = Color(0.62, 0.45, 1.0, 1.0)
		CYAN = Color(0.7, 0.95, 0.48, 1.0)
		CREAM = Color(0.92, 0.96, 1.0, 1.0)
		_crew_swap = true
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
	back.painter = _paint_art.bind(lay, false)
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.add_child(back)
	for member: Dictionary in lay["crew"]:
		var sprite := Sprite2D.new()
		sprite.texture = _frame_texture(int(member["row"]), int(member["frame"]))
		sprite.material = PlayerVisuals.crew_material()
		sprite.modulate = member["color"]
		sprite.flip_h = bool(member.get("flip", false))
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = member["pos"]
		sprite.scale = Vector2(member["scale"], member["scale"])
		sprite.z_index = 1
		art.add_child(sprite)
	for item: Dictionary in lay["balls"]:
		if _ball_tex == null:
			continue
		var sprite := Sprite2D.new()
		sprite.texture = _ball_tex
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = item["pos"]
		sprite.scale = Vector2(item["scale"], item["scale"])
		sprite.z_index = 2
		art.add_child(sprite)
	var front := Layer.new()
	front.painter = _paint_art.bind(lay, true)
	front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	front.z_index = 3
	art.add_child(front)
func _frame_texture(row: int, frame: int) -> Texture2D:
	var key := "%d:%d" % [row, frame]
	if _frames.has(key):
		return _frames[key] as Texture2D
	if _sheet_image == null:
		return null
	var px := int(CREW_FRAME)
	var created := ImageTexture.create_from_image(_sheet_image.get_region(Rect2i(frame * px, row * px, px, px)))
	_frames[key] = created
	return created
# --- Layouts ---------------------------------------------------------------
func _e(value: float) -> float: return round(value / GRID) * GRID
func _v(value: Vector2) -> Vector2: return Vector2(_e(value.x), _e(value.y))
func _blank(w: float, h: float) -> Dictionary:
	return {"w": w, "h": h, "bg": true, "bg_shot": -1, "scrims": [], "seals": [], "checkers": [],
		"crew": [], "balls": [], "loops": [], "ribbons": [], "texts": []}
func _layout(kind: String, w: float, h: float) -> Dictionary:
	match kind:
		"wide":
			return _wide(w, h)
		"small":
			return _small(w, h)
		"header":
			return _small(w, h)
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
func _shot_index() -> int:
	var base := 0
	for i in _shot_names.size():
		if _shot_names[i].contains("mosslight"):
			base = i
			break
	match variant:
		"b":
			return (base + 1) % _shots.size()
		"c":
			return (base + 2) % _shots.size()
	return base
func _frame_strips(lay: Dictionary, strip: float) -> void:
	var h := float(lay["h"])
	_checker(lay, 0.0, strip, YELLOW)
	_checker(lay, h - strip, strip, PINK)
func _wide(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	var strip := 16.0 if h >= 600.0 else (10.0 if h >= 400.0 else 6.0)
	_frame_strips(lay, strip)
	var pad := maxf(_e(h * 0.06), 10.0)
	var title_size := int(clamp(round(h * 0.16), 24.0, 172.0))
	var short_size := int(clamp(round(h * 0.036), 12.0, 40.0))
	var players_size := int(clamp(round(h * 0.034), 10.0, 38.0))
	var title_base := _e(pad + title_size * 0.8)
	var short_base := _e(title_base + short_size * 1.7)
	_scrim(lay, Rect2(0.0, 0.0, w, _e(short_base + pad * 0.8)), Color(INK, 0.74))
	_scrim(lay, Rect2(0.0, _e(h - pad * 2.2), w, _e(pad * 2.2)), Color(INK, 0.6))
	_text(lay, str(_args.get("title", "GIVE & GO")), title_size, pad, title_base, YELLOW, title_size * 0.11, "left")
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), short_size, _e(pad + 2.0), short_base, CREAM, 2.0, "left")
	# Cooks inside the world, passing the ball between them.
	var scale := int(clamp(round(h / 250.0), 2.0, 6.0))
	var feet := _e(h * 0.88)
	var x1 := _e(w * (0.62 if w >= 700.0 else 0.64))
	var x2 := _e(w * 0.84)
	_crew(lay, 0, x1, feet, scale, false)
	_crew(lay, 1, x2, feet, scale, true)
	var mid := _e((x1 + x2) * 0.5)
	_ball(lay, mid, _e(feet - 34.0 * scale * 0.5 - 18.0), 2 if w >= 900.0 else 1)
	_loop(lay, mid, _e(feet - 18.0 * scale * 0.5 - 10.0), 2 if w >= 1200.0 else 1, Color(CYAN, 0.95))
	# Pass loop and star seal marks.
	var seal_scale := 3 if h >= 700.0 else 2
	_seal(lay, _e(w - pad * 2.2), _e(pad + 40.0 * seal_scale), seal_scale, Color(PINK, 0.95))
	var psize := players_size
	var pwidth := _bold.get_string_size(str(_args.get("players", "1–8 PLAYERS")), HORIZONTAL_ALIGNMENT_LEFT, -1, psize).x
	_ribbon(lay, str(_args.get("players", "1–8 PLAYERS")), _e(w - pad - pwidth * 0.5 - psize * 0.6), _e(pad + 40.0 * seal_scale + 24.0 + psize * 1.9), psize, PINK)
	# Sticker ribbon bottom-left and the small footer line.
	var sticker := str(_args.get("sticker", "ORDER UP!"))
	var sticker_size := int(clamp(round(h * 0.05), 12.0, 56.0))
	var swidth := _bold.get_string_size(sticker, HORIZONTAL_ALIGNMENT_LEFT, -1, sticker_size).x
	if not sticker.is_empty():
		_ribbon(lay, sticker, _e(pad + swidth * 0.5 + sticker_size * 0.6), _e(h - pad - sticker_size * 0.75), sticker_size, YELLOW)
	_text(lay, str(_args.get("footer", "")), int(clamp(round(h * 0.024), 10.0, 28.0)), _e(w - pad), _e(h - pad * 0.45), CREAM, 2.0, "right")
	return lay
func _small(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	_frame_strips(lay, 6.0 if h < 200.0 else 8.0)
	var pad := 12.0
	var title_size := int(clamp(round(h * 0.2), 24.0, 46.0))
	var short_size := int(clamp(round(h * 0.075), 10.0, 16.0))
	var title_base := _e(pad + title_size * 0.8)
	var short_base := _e(title_base + short_size * 1.6)
	_scrim(lay, Rect2(0.0, 0.0, w, _e(short_base + 10.0)), Color(INK, 0.72))
	_scrim(lay, Rect2(0.0, _e(h - 60.0), w, 60.0), Color(INK, 0.45))
	_text(lay, str(_args.get("title", "GIVE & GO")), title_size, pad, title_base, YELLOW, title_size * 0.1, "left")
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), short_size, _e(pad + 2.0), short_base, CREAM, 2.0, "left")
	var psize := 11 if h < 200.0 else 12
	var players := str(_args.get("players", "1–8 PLAYERS"))
	var pwidth := _bold.get_string_size(players, HORIZONTAL_ALIGNMENT_LEFT, -1, psize).x
	_ribbon(lay, players, _e(w - 10.0 - pwidth * 0.5 - psize * 0.55), _e(10.0 + psize * 0.8), psize, PINK)
	var feet := _e(h * 0.89)
	var x1 := _e(w * 0.66)
	var x2 := _e(w * 0.86)
	_crew(lay, 0, x1, feet, 2, false)
	_crew(lay, 1, x2, feet, 2, true)
	_ball(lay, _e((x1 + x2) * 0.5), _e(feet - 44.0), 1)
	if h >= 200.0:
		_seal(lay, _e(w - 22.0), _e(h - 24.0), 1, Color(YELLOW, 0.9))
	return lay
func _vertical(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	_frame_strips(lay, 10.0)
	var title_size := int(minf(50.0, w * 0.13))
	var short_size := 15
	var pad_top := 26.0
	var title_base := _e(pad_top + title_size)
	var short_base := _e(title_base + short_size * 1.9)
	_scrim(lay, Rect2(0.0, 0.0, w, _e(short_base + 30.0)), Color(INK, 0.74))
	_scrim(lay, Rect2(0.0, _e(h - 150.0), w, 150.0), Color(INK, 0.45))
	_text(lay, str(_args.get("title", "GIVE & GO")), title_size, _e(w * 0.5), title_base, YELLOW, title_size * 0.1, "center")
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), short_size, _e(w * 0.5), short_base, CREAM, 2.0, "center")
	_ribbon(lay, str(_args.get("players", "1–8 PLAYERS")), _e(w * 0.5), _e(short_base + 30.0), 16, PINK)
	_seal(lay, _e(w - 42.0), _e(h - 44.0), 1, Color(PINK, 0.9))
	var feet := _e(h * 0.86)
	var x1 := _e(w * 0.3)
	var x2 := _e(w * 0.68)
	_crew(lay, 0, x1, feet, 3, false)
	_crew(lay, 1, x2, feet, 3, true)
	var mid := _e((x1 + x2) * 0.5)
	_ball(lay, mid, _e(feet - 66.0), 2)
	_loop(lay, mid, _e(feet - 34.0), 1, Color(CYAN, 0.95))
	return lay
func _library(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	_frame_strips(lay, 12.0)
	_scrim(lay, Rect2(0.0, 0.0, w, 220.0), Color(INK, 0.74))
	_scrim(lay, Rect2(0.0, _e(h - 280.0), w, 280.0), Color(INK, 0.55))
	_seal(lay, _e(w - 74.0), 64.0, 1, Color(PINK, 0.9))
	_text(lay, str(_args.get("title", "GIVE & GO")), 84, _e(w * 0.5), 112.0, YELLOW, 9.0, "center")
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), 22, _e(w * 0.5), 156.0, CREAM, 3.0, "center")
	_ribbon(lay, str(_args.get("players", "1–8 PLAYERS")), _e(w * 0.5), 192.0, 20, PINK)
	var feet := _e(h * 0.84)
	var x1 := _e(w * 0.25)
	var x2 := _e(w * 0.73)
	_crew(lay, 0, x1, feet, 4, false)
	_crew(lay, 1, x2, feet, 4, true)
	var mid := _e((x1 + x2) * 0.5)
	_ball(lay, mid, _e(feet - 96.0), 2)
	_loop(lay, mid, _e(feet - 52.0), 1, Color(CYAN, 0.95))
	_ribbon(lay, str(_args.get("sticker", "ORDER UP!")), _e(w * 0.5), _e(h - 78.0), 28, YELLOW)
	_text(lay, str(_args.get("footer", "")), 18, _e(w * 0.5), _e(h - 30.0), CREAM, 2.0, "center")
	return lay
func _library_hero(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	_frame_strips(lay, 24.0)
	_seal(lay, 1920.0, 620.0, 4, Color(YELLOW, 0.2))
	_loop(lay, 1330.0, 600.0, 2, Color(CYAN, 0.5))
	_loop(lay, 2462.0, 600.0, 2, Color(PINK, 0.5))
	var feet := _e(h * 0.84)
	var x1 := 600.0
	var x2 := 900.0
	_crew(lay, 0, x1, feet, 5, false)
	_crew(lay, 1, x2, feet, 5, true)
	var mid := _e((x1 + x2) * 0.5)
	_ball(lay, mid, _e(feet - 84.0), 2)
	_loop(lay, mid, _e(feet - 44.0), 2, Color(CYAN, 0.9))
	return lay
func _logo(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg"] = false
	lay["bg_shot"] = -1
	_seal(lay, 640.0, 320.0, 4, YELLOW)
	_seal(lay, 640.0, 320.0, 2, Color(PINK, 0.96))
	_text(lay, str(_args.get("title", "GIVE & GO")), 150, 640.0, 400.0, YELLOW, 18.0, "center")
	_text(lay, str(_args.get("short", "CO-OP PARTY BRAWLER")), 42, 640.0, 470.0, CREAM, 8.0, "center")
	_loop(lay, 616.0, 560.0, 1, CYAN)
	return lay
func _page_bg(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	_scrim(lay, Rect2(0.0, 0.0, w, h), Color(INK, 0.55))
	_frame_strips(lay, 12.0)
	_seal(lay, 200.0, 690.0, 3, Color(YELLOW, 0.14))
	_seal(lay, 1160.0, 610.0, 2, Color(PINK, 0.16))
	_loop(lay, 1230.0, 108.0, 2, Color(CYAN, 0.3))
	return lay
func _icon(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = -1
	lay["w"] = w
	lay["h"] = h
	if w >= 128.0:
		_seal(lay, w * 0.5, h * 0.5, 4 if w >= 256.0 else 2, YELLOW)
		_ball(lay, w * 0.5, h * 0.5, 2 if w >= 256.0 else 1)
	elif w >= 64.0:
		_seal(lay, w * 0.5, h * 0.5, 1, YELLOW)
		_ball(lay, w * 0.5, h * 0.5, 1)
	else:
		lay["bg"] = false
		lay["icon_ball"] = {"size": w, "w": w, "h": h}
	return lay
# --- Layout helpers --------------------------------------------------------
func _seal(lay: Dictionary, x: float, y: float, scale: int, color: Color) -> void: (lay["seals"] as Array).append({"pos": _v(Vector2(x, y)), "scale": scale, "color": color})
func _loop(lay: Dictionary, x: float, y: float, scale: int, color: Color) -> void: (lay["loops"] as Array).append({"pos": _v(Vector2(x, y)), "scale": scale, "color": color})
func _ball(lay: Dictionary, x: float, y: float, scale: int) -> void: (lay["balls"] as Array).append({"pos": _v(Vector2(x, y)), "scale": scale})
func _checker(lay: Dictionary, y: float, height: float, color: Color) -> void: (lay["checkers"] as Array).append({"y": _e(y), "height": _e(height), "color": color})
func _scrim(lay: Dictionary, rect: Rect2, color: Color) -> void: (lay["scrims"] as Array).append({"rect": Rect2(_v(rect.position), _v(rect.size)), "color": color})
func _crew(lay: Dictionary, index: int, x: float, feet_y: float, scale: int, flip: bool) -> void:
	var source: Dictionary = ALT_CREW[index] if _crew_swap else CREW[index]
	(lay["crew"] as Array).append({"row": int(source["row"]), "color": source["color"],
		"frame": int(source["frame"]), "pos": _v(Vector2(x, feet_y - FEET_OFFSET * scale)), "scale": scale, "flip": flip})
func _text(lay: Dictionary, text: String, size: int, x: float, baseline: float, color: Color, outline_px: float, align: String) -> void:
	if text.is_empty():
		return
	var width := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.3
	var pos_x := x if align == "left" else (x - width if align == "right" else x - width * 0.5)
	(lay["texts"] as Array).append({"text": text, "size": size, "pos": _v(Vector2(pos_x, baseline)), "width": width,
		"color": color, "outline": int(maxf(2.0, round(outline_px))), "shadow": int(maxf(2.0, round(size * 0.05))),
		"align": HORIZONTAL_ALIGNMENT_LEFT if align != "center" else HORIZONTAL_ALIGNMENT_CENTER})
func _ribbon(lay: Dictionary, text: String, cx: float, cy: float, size: int, color: Color) -> void:
	if text.is_empty() or size < 8:
		return
	var width := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Vector2(_e(width + size * 1.15), _e(size * 1.55))
	(lay["ribbons"] as Array).append({"text": text, "size": size, "pos": _v(Vector2(cx, cy)), "color": color, "box": box})
# --- Painting --------------------------------------------------------------
func _paint_art(canvas: CanvasItem, lay: Dictionary, front: bool) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not front:
		_paint_back(canvas, lay)
	else:
		if lay.has("icon_ball"):
			_paint_icon_ball(canvas, lay["icon_ball"])
		for ribbon: Dictionary in lay["ribbons"]:
			_ribbon_draw(canvas, ribbon)
		for text: Dictionary in lay["texts"]:
			_text_draw(canvas, text)
func _paint_back(canvas: CanvasItem, lay: Dictionary) -> void:
	var w := float(lay["w"])
	var h := float(lay["h"])
	if bool(lay["bg"]) and int(lay["bg_shot"]) < 0:
		canvas.draw_rect(Rect2(0.0, 0.0, w, h), BACKDROP, true)
	if int(lay["bg_shot"]) >= 0 and not _shots.is_empty():
		_bg_shot_draw(canvas, lay, _shots[int(lay["bg_shot"]) % _shots.size()])
	for scrim: Dictionary in lay["scrims"]:
		canvas.draw_rect(scrim["rect"] as Rect2, scrim["color"] as Color, true)
	for seal: Dictionary in lay["seals"]:
		if _seal_tex == null:
			continue
		var size := _seal_tex.get_width() * float(seal["scale"])
		var rect := Rect2((seal["pos"] as Vector2) - Vector2(size, size) * 0.5, Vector2(size, size))
		canvas.draw_texture_rect(_seal_tex, rect, false, seal["color"] as Color)
	for strip: Dictionary in lay["checkers"]:
		_checker_strip(canvas, w, strip)
	for item: Dictionary in lay["loops"]:
		if _loop_tex == null:
			continue
		var loop_size := _loop_tex.get_width() * float(item["scale"])
		var rect := Rect2((item["pos"] as Vector2) - Vector2(loop_size, loop_size) * 0.5, Vector2(loop_size, loop_size))
		canvas.draw_texture_rect(_loop_tex, rect, false, item["color"] as Color)
func _bg_shot_draw(canvas: CanvasItem, lay: Dictionary, tex: Texture2D) -> void:
	var w := float(lay["w"])
	var h := float(lay["h"])
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var scale := maxi(1, maxi(int(ceil(w / tw)), int(ceil(h / th))))
	var draw_w := tw * scale
	var draw_h := th * scale
	var off_x := _e((draw_w - w) * 0.5)
	var off_y := _e((draw_h - h) * 0.5)
	canvas.draw_texture_rect(tex, Rect2(-off_x, -off_y, draw_w, draw_h), false)
func _checker_strip(canvas: CanvasItem, w: float, strip: Dictionary) -> void:
	if _checker_tex == null:
		return
	var cell := 8.0 if float(strip["height"]) >= 16.0 else 4.0
	var height := float(strip["height"])
	var y := float(strip["y"])
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(cell, cell))
	canvas.draw_texture_rect(_checker_tex, Rect2(0.0, y / cell, w / cell, height / cell), true, strip["color"] as Color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
func _paint_icon_ball(canvas: CanvasItem, spec: Dictionary) -> void:
	if _ball_tex == null:
		return
	var size := float(spec["size"])
	var src := floorf(minf(float(_ball_tex.get_height()), size * 0.5))
	src = maxf(2.0, round(src / 2.0) * 2.0)
	var origin := Vector2(round((_ball_tex.get_width() - src) * 0.5 / 2.0) * 2.0, round((_ball_tex.get_height() - src) * 0.5 / 2.0) * 2.0)
	canvas.draw_texture_rect_region(_ball_tex, Rect2(0.0, 0.0, size, size), Rect2(origin, Vector2(src, src)))
func _ribbon_draw(canvas: CanvasItem, ribbon: Dictionary) -> void:
	var box: Vector2 = ribbon["box"]
	var font_size: int = ribbon["size"]
	var center: Vector2 = ribbon["pos"]
	var rect := Rect2(center - box * 0.5, box)
	canvas.draw_rect(Rect2(rect.position + Vector2(4.0, 4.0), box), Color(0.0, 0.0, 0.0, 0.4), true)
	canvas.draw_rect(rect.grow(4.0), INK, true)
	canvas.draw_rect(rect, ribbon["color"], true)
	var width := _bold.get_string_size(ribbon["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string(_bold, Vector2(rect.position.x + round((box.x - width) * 0.5), center.y + font_size * 0.34), ribbon["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
func _text_draw(canvas: CanvasItem, text: Dictionary) -> void:
	var pos: Vector2 = text["pos"]
	var width: float = text["width"]
	var size: int = text["size"]
	var shadow: float = text["shadow"]
	var align: int = int(text["align"])
	canvas.draw_string(_bold, pos + Vector2(shadow, shadow), text["text"], align, width, size, Color(0.0, 0.0, 0.0, 0.5))
	if int(text["outline"]) > 0:
		canvas.draw_string_outline(_bold, pos, text["text"], align, width, size, int(text["outline"]), INK)
	canvas.draw_string(_bold, pos, text["text"], align, width, size, text["color"])
