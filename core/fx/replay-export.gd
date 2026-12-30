class_name ReplayExport
extends RefCounted
## Turns a folder of captured PNG frames (frame00000.png, frame00001.png, ...)
## into a GIF and/or WebM clip with ffmpeg. Used by tools/dev/capture.gd's
## gif=1 / webm=1 keys; every command is run directly (no shell), so it works
## from Git Bash and plain Windows terminals alike.

const GIF_WIDTH := 640
const GIF_FPS := 15
const GIF_COLORS := 128
const WEBM_CRF := 30
const FRAME_PATTERN := "frame%05d.png"


## Path of the ffmpeg executable: looked up on PATH (or the bare name when
## PATH lookup is left to the OS). Empty when no working ffmpeg is found.
static func ffmpeg_path() -> String:
	var separator := ";" if OS.get_name() == "Windows" else ":"
	var names: Array[String] = []
	if OS.get_name() == "Windows":
		names.append("ffmpeg.exe")
	names.append("ffmpeg")
	for folder: String in OS.get_environment("PATH").split(separator, false):
		for name: String in names:
			var full := folder.path_join(name).strip_edges()
			if full.is_empty() or not FileAccess.file_exists(full):
				continue
			var probe: Array = []
			if OS.execute(full, ["-version"], probe, true) == 0:
				return full
	var output: Array = []
	if OS.execute("ffmpeg", ["-version"], output, true) == 0:
		return "ffmpeg"
	return ""


## Renders the frames in `frames_dir` at `fps` into gif_path and/or webm_path.
## Returns {"gif": path or "", "webm": path or "", "errors": [messages]}.
static func export(frames_dir: String, fps: float, gif_path: String = "", webm_path: String = "") -> Dictionary:
	var result := {"gif": "", "webm": "", "errors": []}
	if gif_path.is_empty() and webm_path.is_empty():
		return result
	if not DirAccess.dir_exists_absolute(frames_dir):
		result["errors"].append("frame folder not found: %s" % frames_dir)
		return result
	var exe := ffmpeg_path()
	if exe.is_empty():
		result["errors"].append("ffmpeg not found on PATH")
		return result
	var rate := clampf(fps, 1.0, 120.0)
	var pattern := frames_dir.path_join(FRAME_PATTERN)
	if not gif_path.is_empty():
		_ensure_parent(gif_path)
		var filter := "fps=%d,scale=%d:-1:flags=neighbor,split[s0][s1];[s0]palettegen=max_colors=%d:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" % [GIF_FPS, GIF_WIDTH, GIF_COLORS]
		var args: Array[String] = ["-y", "-loglevel", "error", "-framerate", "%.3f" % rate, "-i", pattern, "-vf", filter, "-loop", "0", gif_path]
		var output: Array = []
		var code := OS.execute(exe, args, output, true)
		if code == 0:
			result["gif"] = gif_path
		else:
			result["errors"].append("gif export failed (%d): %s" % [code, "".join(output).strip_edges()])
	if not webm_path.is_empty():
		_ensure_parent(webm_path)
		var args: Array[String] = ["-y", "-loglevel", "error", "-framerate", "%.3f" % rate, "-i", pattern, "-c:v", "libvpx-vp9", "-b:v", "0", "-crf", str(WEBM_CRF), "-pix_fmt", "yuv420p", "-row-mt", "1", "-an", webm_path]
		var output: Array = []
		var code := OS.execute(exe, args, output, true)
		if code == 0:
			result["webm"] = webm_path
		else:
			result["errors"].append("webm export failed (%d): %s" % [code, "".join(output).strip_edges()])
	return result


## Removes a folder of temporary frames (files first, then the folder).
static func remove_dir(path: String) -> void:
	if path.is_empty() or not DirAccess.dir_exists_absolute(path):
		return
	var dir := DirAccess.open(path)
	if dir != null:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while not entry.is_empty():
			if not dir.current_is_dir():
				dir.remove(entry)
			entry = dir.get_next()
		dir.list_dir_end()
	DirAccess.remove_absolute(path)


static func _ensure_parent(file_path: String) -> void:
	var folder := file_path.get_base_dir()
	if not folder.is_empty() and not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
