extends SceneTree
## Steam key art and capsule renderer for the Give & Go series ("Pass Ticket").
## Every capsule is framed from a real in-arena capture: the actual arena
## world with the real cooks, customers and dishes inside it at matching
## scale (no pasted sprites on top). The layout adds the series marks: finish
## line bands (checker fading into dither), the ball seal, the twin-chevron
## pass mark, bold titles and ticket stickers. Three bold layouts exist:
##   a = Ticket Band   (shipped): still + ink title scrim + bottom finish band
##   b = Big Type      : huge centred title over a dimmed still + giant seal
##   c = Ticket Stub   : cream ticket strip on the left, still on the right

const BALL_PATH := "res://giveandgo-engine/modules/balls/art/ball.png"
const SEAL_PATH := "res://giveandgo-engine/core/ui/art/burst.png"
const MARK_PATH := "res://giveandgo-engine/core/ui/art/icons/pass_loop.png"
const BAND_PATH := "res://giveandgo-engine/core/ui/art/icons/finish_band.png"
const GRID := 2.0
const INK := Color(0.05, 0.05, 0.12, 1.0)
var BACKDROP := Color(0.04, 0.055, 0.13, 1.0)
var YELLOW := Color(1.0, 0.82, 0.25, 1.0)
var PINK := Color(1.0, 0.36, 0.55, 1.0)
var CYAN := Color(0.32, 0.9, 0.95, 1.0)
var CREAM := Color(1.0, 0.95, 0.84, 1.0)
class Layer extends Node2D:
	var painter: Callable
	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)
var _args: Dictionary = {}
var _bold: Font
var _seal_tex: Texture2D
var _mark_tex: Texture2D
var _band_tex: Texture2D
var _ball_tex: Texture2D
var _shots: Array[Texture2D] = []
var _shot_names: Array[String] = []
var variant: String = "a"
var _variant_mode: bool = false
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
	_ball_tex = load(BALL_PATH) as Texture2D
	_seal_tex = load(SEAL_PATH) as Texture2D
	_mark_tex = load(MARK_PATH) as Texture2D
	_band_tex = load(BAND_PATH) as Texture2D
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
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	var front := Layer.new()
	front.painter = _paint_art.bind(lay, true)
	front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	front.z_index = 3
	art.add_child(front)
# --- Layouts ---------------------------------------------------------------
func _e(value: float) -> float: return round(value / GRID) * GRID
func _v(value: Vector2) -> Vector2: return Vector2(_e(value.x), _e(value.y))
func _blank(w: float, h: float) -> Dictionary:
	return {"w": w, "h": h, "bg": true, "bg_shot": -1, "crop_y": 0.5, "scrims": [], "seals": [], "bands": [],
		"marks": [], "ribbons": [], "texts": [], "steps": []}
func _layout(kind: String, w: float, h: float) -> Dictionary:
	match kind:
		"wide":
			return _wide(w, h)
		"small", "header":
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
	if variant == "b":
		return (base + 1) % maxi(_shots.size(), 1)
	if variant == "c":
		return (base + 2) % maxi(_shots.size(), 1)
	return base
func _args_text(key: String, fallback: String) -> String:
	return str(_args.get(key, fallback))
## Stacked translucent ink scrims: a simple hard-edged gradient.
func _fade(lay: Dictionary, rect: Rect2, color: Color, layers: int = 4) -> void:
	for i in layers:
		var t := float(i) / float(layers)
		var hh := rect.size.y / float(layers)
		var c := color
		c.a = color.a * (0.25 + 0.75 * t)
		(lay["scrims"] as Array).append({"rect": Rect2(rect.position.x, rect.position.y + hh * i, rect.size.x, hh + 1.0), "color": c})
func _band(lay: Dictionary, y: float, height: float, color: Color, flipped: bool = false) -> void:
	(lay["bands"] as Array).append({"y": _e(y), "height": _e(height), "color": color, "flip": flipped})
func _wide(w: float, h: float) -> Dictionary:
	if variant == "b":
		return _wide_bigtype(w, h)
	if variant == "c":
		return _wide_stub(w, h)
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 1.0
	var band := 28.0 if h >= 600.0 else 16.0
	_band(lay, 0.0, band, YELLOW)
	_band(lay, h - band, band, PINK, true)
	var pad := _e(maxf(h * 0.045, 12.0))
	# Only a low title ticket: the arena floor and its cooks stay above it.
	var scrim_top := _e(h * 0.23)
	_fade(lay, Rect2(0.0, h - scrim_top, w, scrim_top), Color(INK, 0.93), 5)
	var title_size := int(clamp(round(h * 0.14), 26.0, 170.0))
	var title_base := _e(h - pad - title_size * 0.10)
	_text(lay, _args_text("title", "GIVE & GO"), title_size, pad, title_base, YELLOW, title_size * 0.12, "left")
	var short_size := int(clamp(round(h * 0.038), 12.0, 42.0))
	var short_base := _e(title_base - title_size * 0.80)
	_text(lay, _args_text("short", "CO-OP PARTY BRAWLER"), short_size, _e(pad + 2.0), short_base, CREAM, 3.0, "left")
	var sticker := _args_text("sticker", "ORDER UP!")
	if not sticker.is_empty():
		var sticker_size := int(clamp(round(h * 0.052), 12.0, 58.0))
		var sw := _bold.get_string_size(sticker, HORIZONTAL_ALIGNMENT_LEFT, -1, sticker_size).x
		_ribbon(lay, sticker, _e(w - pad - sw * 0.5 - sticker_size * 0.7), _e(h - pad - sticker_size * 0.5), sticker_size, PINK)
	# Marks climb the open top-right corner so the real arena stays visible.
	var seal := 3 if h >= 700.0 else 2
	_seal(lay, _e(w - pad - 22.0 * seal), _e(pad + 22.0 * seal + band), seal, Color(CREAM, 0.92))
	var mark := 2 if h >= 700.0 else (1 if h < 400.0 else 2)
	_mark(lay, _e(w - pad - 80.0 * mark), _e(pad + 22.0 * seal * 2.0 + 56.0 * mark + band), mark, Color(CYAN, 0.92))
	var psize := int(clamp(round(h * 0.032), 10.0, 36.0))
	var players := _args_text("players", "1-8 PLAYERS")
	_ribbon(lay, players, _e(w - pad - _bold.get_string_size(players, HORIZONTAL_ALIGNMENT_LEFT, -1, psize).x * 0.5 - psize * 0.7), _e(pad + 22.0 * seal * 2.0 + 56.0 * mark * 2.0 + band + 22.0), psize, YELLOW)
	return lay
func _wide_bigtype(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 0.85
	var band := 32.0 if h >= 600.0 else 16.0
	_band(lay, 0.0, band, YELLOW)
	_band(lay, h - band, band, PINK, true)
	_scrim(lay, Rect2(0.0, 0.0, w, h), Color(INK, 0.34))
	var title_size := int(clamp(round(h * 0.23), 30.0, 230.0))
	var title := _args_text("title", "GIVE & GO")
	var tw := _bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var seal := 4 if h >= 700.0 else 2
	_seal(lay, _e(w * 0.5), _e(h * 0.48), seal, Color(PINK, 0.55))
	_text(lay, title, title_size, _e(w * 0.5 - tw * 0.5), _e(h * 0.53 + title_size * 0.3), YELLOW, title_size * 0.13, "left")
	var short_size := int(clamp(round(h * 0.045), 12.0, 46.0))
	var short_text := _args_text("short", "CO-OP PARTY BRAWLER")
	var sw := _bold.get_string_size(short_text, HORIZONTAL_ALIGNMENT_LEFT, -1, short_size).x
	_ribbon(lay, short_text, _e(w * 0.5), _e(h * 0.65), short_size, CREAM)
	_text(lay, _args_text("sticker", "ORDER UP!"), int(clamp(round(h * 0.06), 14.0, 64.0)), _e(w * 0.5 + sw * 0.18), _e(h * 0.14), CYAN, 4.0, "center")
	var psize := int(clamp(round(h * 0.036), 10.0, 40.0))
	_ribbon(lay, _args_text("players", "1-8 PLAYERS"), _e(w * 0.5), _e(h - band - 30.0 - psize * 1.4), psize, PINK)
	return lay
func _wide_stub(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 0.85
	var strip_w := _e(minf(w * 0.36, 640.0))
	var band := 24.0 if h >= 600.0 else 14.0
	_scrim(lay, Rect2(0.0, 0.0, strip_w, h), CREAM)
	_scrim(lay, Rect2(strip_w - 8.0, 0.0, 8.0, h), INK)
	for y in range(int(_e(16.0)), int(h) - 6, 12):
		_scrim(lay, Rect2(0.0, float(y), strip_w - 8.0, 4.0), Color(INK, 0.06))
	_finish_fill(lay, 0.0, strip_w - 8.0, band, YELLOW)
	_finish_fill(lay, h - band, strip_w - 8.0, band, PINK, true)
	var title := _args_text("title", "GIVE & GO")
	var title_size := int(clamp(round(strip_w * 0.22), 22.0, 150.0))
	var title_w := _bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	if title_w > strip_w - 28.0:
		title_size = maxi(18, int(floor(float(title_size) * (strip_w - 28.0) / title_w)))
	_text(lay, title, title_size, _e(strip_w * 0.5), _e(h * 0.44), INK, 0.0, "center")
	var short_size := int(clamp(round(strip_w * 0.052), 10.0, 36.0))
	_text(lay, _args_text("short", "CO-OP PARTY BRAWLER"), short_size, _e(strip_w * 0.5), _e(h * 0.5), PINK, 1.0, "center")
	_mark(lay, _e(strip_w * 0.5), _e(h * 0.66), 3 if h >= 700.0 else 2, PINK)
	var sticker := _args_text("sticker", "ORDER UP!")
	if not sticker.is_empty():
		var ssize := int(clamp(round(strip_w * 0.062), 10.0, 40.0))
		_ribbon(lay, sticker, _e(strip_w * 0.5), _e(h * 0.8), ssize, PINK)
	var psize := int(clamp(round(strip_w * 0.044), 10.0, 30.0))
	_text(lay, _args_text("players", "1-8 PLAYERS"), psize, _e(strip_w * 0.5), _e(h * 0.88), INK, 0.0, "center")
	return lay
func _small(w: float, h: float) -> Dictionary:
	if variant == "c" and w >= 420.0:
		return _wide_stub(w, h)
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 0.85
	var band := 12.0 if h >= 200.0 else 8.0
	_band(lay, 0.0, band, YELLOW)
	_band(lay, h - band, band, PINK, true)
	var title_size := int(clamp(round(h * 0.21), 20.0, 48.0))
	var title := _args_text("title", "GIVE & GO")
	var tw := _bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var title_x := _e(w * 0.5 - tw * 0.5) if variant == "b" else 10.0
	var title_base := _e(band + 8.0 + title_size * 0.82) if variant != "b" else _e(h * 0.55)
	_fade(lay, Rect2(0.0, 0.0, w if variant == "b" else w * 0.62, h * (0.9 if variant == "b" else 0.72)), Color(INK, 0.78), 3)
	_text(lay, title, title_size, title_x, title_base, YELLOW, title_size * 0.11, "left")
	var short_size := int(clamp(round(h * 0.072), 9.0, 18.0))
	_text(lay, _args_text("short", "CO-OP PARTY BRAWLER"), short_size, title_x + 2.0, _e(title_base + short_size * 1.5), CREAM, 2.0, "left")
	var psize := 11 if h < 200.0 else 12
	var players := _args_text("players", "1-8 PLAYERS")
	var pwidth := _bold.get_string_size(players, HORIZONTAL_ALIGNMENT_LEFT, -1, psize).x
	_ribbon(lay, players, _e(w - 10.0 - pwidth * 0.5 - psize * 0.55), _e(band + 6.0 + psize * 0.8), psize, PINK)
	if h >= 200.0:
		_mark(lay, _e(w - 26.0), _e(h - band - 22.0), 1, Color(CYAN, 0.95))
	return lay
func _vertical(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 1.0
	_band(lay, 0.0, 16.0, YELLOW)
	_band(lay, h - 16.0, 16.0, PINK, true)
	_fade(lay, Rect2(0.0, 0.0, w, h * 0.44), Color(INK, 0.88), 4)
	_fade(lay, Rect2(0.0, h * 0.84, w, h * 0.16), Color(INK, 0.85), 4)
	var title_size := int(minf(56.0, w * 0.15))
	_text(lay, _args_text("title", "GIVE & GO"), title_size, _e(w * 0.5), _e(46.0 + title_size), YELLOW, title_size * 0.11, "center")
	var short_size := 14
	_text(lay, _args_text("short", "CO-OP PARTY BRAWLER"), short_size, _e(w * 0.5), _e(58.0 + title_size + short_size * 1.6), CREAM, 2.0, "center")
	_ribbon(lay, _args_text("players", "1-8 PLAYERS"), _e(w * 0.5), _e(106.0 + title_size), 15, PINK)
	_mark(lay, _e(w * 0.5), _e(h - 112.0), 2, Color(CYAN, 0.95))
	var sticker := _args_text("sticker", "ORDER UP!")
	if not sticker.is_empty():
		_ribbon(lay, sticker, _e(w * 0.5), _e(h - 54.0), 20, YELLOW)
	return lay
func _library(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 1.0
	_band(lay, 0.0, 18.0, YELLOW)
	_band(lay, h - 18.0, 18.0, PINK, true)
	_fade(lay, Rect2(0.0, 0.0, w, 300.0), Color(INK, 0.92), 5)
	_fade(lay, Rect2(0.0, h - 240.0, w, 240.0), Color(INK, 0.9), 5)
	_seal(lay, _e(w * 0.84), 292.0, 2, Color(PINK, 0.9))
	_text(lay, _args_text("title", "GIVE & GO"), 86, _e(w * 0.5), 150.0, YELLOW, 10.0, "center")
	_text(lay, _args_text("short", "CO-OP PARTY BRAWLER"), 21, _e(w * 0.5), 198.0, CREAM, 3.0, "center")
	_ribbon(lay, _args_text("players", "1-8 PLAYERS"), _e(w * 0.5), 240.0, 20, PINK)
	_mark(lay, _e(w * 0.5), _e(h - 196.0), 2, Color(CYAN, 0.92))
	_ribbon(lay, _args_text("sticker", "ORDER UP!"), _e(w * 0.5), _e(h - 108.0), 30, YELLOW)
	return lay
func _library_hero(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 0.75
	_band(lay, 0.0, 36.0, YELLOW)
	_band(lay, h - 36.0, 36.0, PINK, true)
	_fade(lay, Rect2(0.0, 0.0, 1400.0, h), Color(INK, 0.9), 5)
	_seal(lay, 760.0, 640.0, 5, Color(YELLOW, 0.2))
	_mark(lay, 2360.0, 600.0, 4, Color(CYAN, 0.42))
	_mark(lay, 2760.0, 600.0, 4, Color(PINK, 0.42))
	_text(lay, _args_text("title", "GIVE & GO"), 220, 150.0, 600.0, YELLOW, 26.0, "left")
	_text(lay, _args_text("short", "CO-OP PARTY BRAWLER"), 54, 158.0, 700.0, CREAM, 7.0, "left")
	_ribbon(lay, _args_text("players", "1-8 PLAYERS"), 420.0, 800.0, 42, PINK)
	return lay
func _logo(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg"] = false
	_seal(lay, 640.0, 300.0, 4, YELLOW)
	_seal(lay, 640.0, 300.0, 2, Color(PINK, 0.96))
	_text(lay, _args_text("title", "GIVE & GO"), 150, 640.0, 380.0, YELLOW, 18.0, "center")
	_text(lay, _args_text("short", "CO-OP PARTY BRAWLER"), 42, 640.0, 452.0, CREAM, 8.0, "center")
	_mark(lay, 616.0, 560.0, 2, Color(CYAN, 0.95))
	return lay
func _page_bg(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["bg_shot"] = _shot_index()
	lay["crop_y"] = 0.85
	_scrim(lay, Rect2(0.0, 0.0, w, h), Color(INK, 0.55))
	_band(lay, 0.0, 16.0, YELLOW)
	_band(lay, h - 16.0, 16.0, PINK, true)
	_seal(lay, 210.0, h - 180.0, 3, Color(YELLOW, 0.16))
	_mark(lay, 1230.0, 130.0, 2, Color(CYAN, 0.3))
	return lay
func _icon(w: float, h: float) -> Dictionary:
	var lay := _blank(w, h)
	lay["w"] = w
	lay["h"] = h
	if w >= 128.0:
		lay["bg"] = false
		_seal(lay, w * 0.5, h * 0.5, 4 if w >= 256.0 else 2, Color(YELLOW, 0.0))
		lay["icon"] = {"size": w * 0.72, "w": w, "h": h}
	elif w >= 64.0:
		lay["icon"] = {"size": w * 0.8, "w": w, "h": h}
	else:
		lay["bg"] = false
		lay["icon"] = {"size": w, "w": w, "h": h}
	return lay
# --- Layout helpers --------------------------------------------------------
func _seal(lay: Dictionary, x: float, y: float, scale: int, color: Color) -> void: (lay["seals"] as Array).append({"pos": _v(Vector2(x, y)), "scale": scale, "color": color})
func _mark(lay: Dictionary, x: float, y: float, scale: int, color: Color) -> void: (lay["marks"] as Array).append({"pos": _v(Vector2(x, y)), "scale": scale, "color": color})
func _scrim(lay: Dictionary, rect: Rect2, color: Color) -> void: (lay["scrims"] as Array).append({"rect": Rect2(_v(rect.position), _v(rect.size)), "color": color})
func _finish_fill(lay: Dictionary, y: float, width: float, height: float, color: Color, flipped: bool = false) -> void:
	# Finish bands inside the cream ticket stub are drawn as ink edge lines over checks.
	(lay["bands"] as Array).append({"y": _e(y), "height": _e(height), "color": color, "flip": flipped, "width": _e(width)})
func _text(lay: Dictionary, text: String, size: int, x: float, baseline: float, color: Color, outline_px: float, align: String) -> void:
	if text.is_empty():
		return
	var width := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.3
	var pos_x := x if align == "left" else (x - width if align == "right" else x - width * 0.5)
	(lay["texts"] as Array).append({"text": text, "size": size, "pos": _v(Vector2(pos_x, baseline)), "width": width,
		"color": color, "outline": int(maxf(0.0, round(outline_px))), "shadow": int(maxf(0.0, round(size * 0.05))),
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
		if lay.has("icon"):
			_paint_icon_ball(canvas, lay["icon"])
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
		if _seal_tex == null or (seal["color"] as Color).a <= 0.0:
			continue
		var size := _seal_tex.get_width() * float(seal["scale"])
		var rect := Rect2((seal["pos"] as Vector2) - Vector2(size, size) * 0.5, Vector2(size, size))
		canvas.draw_texture_rect(_seal_tex, rect, false, seal["color"] as Color)
	for band: Dictionary in lay["bands"]:
		_finish_band(canvas, float(band.get("width", w)), band)
	for item: Dictionary in lay["marks"]:
		if _mark_tex == null:
			continue
		var mark_size := _mark_tex.get_width() * float(item["scale"])
		var rect := Rect2((item["pos"] as Vector2) - Vector2(mark_size, mark_size) * 0.5, Vector2(mark_size, mark_size))
		canvas.draw_texture_rect(_mark_tex, rect, false, item["color"] as Color)
func _bg_shot_draw(canvas: CanvasItem, lay: Dictionary, tex: Texture2D) -> void:
	var w := float(lay["w"])
	var h := float(lay["h"])
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	# Integer zoom so arena pixels stay crisp; tiny capsules crop the real
	# world at 1x instead of shrinking the cooks into specks.
	var scale := maxi(1, int(ceil(maxf(w / tw, h / th))))
	var draw_w := tw * float(scale)
	var draw_h := th * float(scale)
	var off_x := _e((draw_w - w) * 0.5)
	var off_y := _e((draw_h - h) * float(lay.get("crop_y", 0.5)))
	canvas.draw_texture_rect(tex, Rect2(-off_x, -off_y, draw_w, draw_h), false)
func _finish_band(canvas: CanvasItem, full_w: float, band: Dictionary) -> void:
	if _band_tex == null:
		return
	var w := float(band.get("width", full_w))
	var height := float(band["height"])
	var y := float(band["y"])
	if bool(band["flip"]):
		canvas.draw_set_transform(Vector2(0.0, y + height), 0.0, Vector2(w / 1280.0, -height / 24.0))
		canvas.draw_texture_rect(_band_tex, Rect2(0.0, 0.0, 1280.0, 24.0), false, band["color"] as Color)
	else:
		canvas.draw_set_transform(Vector2(0.0, y), 0.0, Vector2(w / 1280.0, height / 24.0))
		canvas.draw_texture_rect(_band_tex, Rect2(0.0, 0.0, 1280.0, 24.0), false, band["color"] as Color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
func _paint_icon_ball(canvas: CanvasItem, spec: Dictionary) -> void:
	if _ball_tex == null:
		return
	var size := float(spec["size"])
	var x := (float(spec["w"]) - size) * 0.5
	var y := (float(spec["h"]) - size) * 0.5
	var src := floorf(minf(float(_ball_tex.get_height()), size * 0.5))
	src = maxf(2.0, round(src / 2.0) * 2.0)
	var origin := Vector2(round((_ball_tex.get_width() - src) * 0.5 / 2.0) * 2.0, round((_ball_tex.get_height() - src) * 0.5 / 2.0) * 2.0)
	canvas.draw_texture_rect_region(_ball_tex, Rect2(round(x), round(y), size, size), Rect2(origin, Vector2(src, src)))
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
	if shadow > 0.0:
		canvas.draw_string(_bold, pos + Vector2(shadow, shadow), text["text"], align, width, size, Color(0.0, 0.0, 0.0, 0.5))
	if int(text["outline"]) > 0:
		canvas.draw_string_outline(_bold, pos, text["text"], align, width, size, int(text["outline"]), INK)
	canvas.draw_string(_bold, pos, text["text"], align, width, size, text["color"])
