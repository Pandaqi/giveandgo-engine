extends SceneTree
## Dev capture driver: boots one mode, joins demo players, lets the simple bot
## play if asked, and saves stills (windowed run) or frames for a clip (when
## run with --write-movie). Use tools/dev/capture.sh for the easy command line.
##
## Keys (after `--` on the Godot command line):
##   scene=teamshot|versus|login|menu (shared scenes), a key from the game's
##             res://tools/dev/capture-scenes.json, or a direct res:// path to
##             any GameStage scene
##   start=1|0   bot=1|0   assist=1|0 (invulnerable only; default 0)
##   cheat=1|0 (bot teleports to the next route waypoint after 1.2 s stuck)
##   arena=N  (modes with an arena list: pick arena index N of the loaded list;
##             modes with forced_arena_index play that index every round)
##   ruleset=res://...tres (teamshot: play this TeamshotRuleset instead of
##             the game's default)
##   kitchen=N (any mode with a start_kitchen_index property, e.g. Foodball:
##             open that kitchen index first)
##   clean=1|0 (hide the HUD, hints, pause chrome and results panel for a pure
##             arena still; scenes with set_capture_clean() hide their own chrome)
##   level=0..4  mode=0..2  players=1|2  (start arguments for game scenes)
##   seconds=4.0  boot=0.6  stills=1.0,2.5  name=shot  out=<folder>  clip=1|0
##   aim=SECONDS (bot keeps the throw button held this long, to still the aim arc)
##   aimpose=1|0 (hold a ball and aim up-right with P1 for an aim still)
##   tour=1|0  (press through round results)  stop_on_win=1|0 (end on the win panel)
##   sweep=1|0 (verification only: defeat each monster 2.5 s after it jumps
##             out of its portal, to check every wave and the level chain)
##   tuning=1|bottom (open the live tuning panel; bottom scrolls to the UI
##             section with the colour pickers)
##   settings=1|0 (open the settings panel over the pause menu)
##   seed=N  (fixed RNG seed for repeatable recordings; 0 = random)
##   hires=1|0 (stills only: run the window at 1920 x 1080 and save at that
##             size; the 1280 x 720 canvas scales up, default 0)
##   replay=record|<name|path>  record the scenario's PlayerIntent stream to
##             a .replay tape, or play a saved tape back instead of live input
##             (the bot is off during playback; recorded seats are restored).
##             Tapes go to replay_dir (default <out>/replays) as <name>.replay;
##             replay_name=<name> names the tape, loop=1 loops playback.
##   gif=1|0  webm=1|0  export the captured run to <name>.gif / <name>.webm
##             in replay_dir with ffmpeg (frames grabbed from the window)

const BotPilot := preload("res://giveandgo-engine/tools/dev/bot-pilot.gd")
const SCENES := {
	"teamshot": "res://giveandgo-engine/modules/lobby/teamshot/teamshot.tscn",
	"versus": "res://giveandgo-engine/modules/lobby/versus/versus.tscn",
	"login": "res://giveandgo-engine/modules/lobby/login.tscn",
	"menu": "res://giveandgo-engine/modules/lobby/main-menu.tscn",
}
## A game adds its scene keys in res://tools/dev/capture-scenes.json
## ({"campaign": "res://modules/campaign/campaign.tscn", ...}) and/or ships an
## optional helper res://tools/dev/capture-game.gd with the hooks scenes(),
## after_boot(scene_key, scene_root, args) -> bool do_start,
## advance_flow(scene_root, scene_key, state_name, delta, tour, stop_on_win,
## over_since) -> {"handled", "stop", "over_since"},
## summary(scene_root, scene_key) -> String and
## goals(scene_root, scene_key) -> Array[Vector2].
const GAME_SCENES_PATH := "res://tools/dev/capture-scenes.json"
const GAME_HELPER_PATH := "res://tools/dev/capture-game.gd"
## Input schemes used for demo players, in join order (slots 0..3).
const DEMO_SCHEMES: Array[StringName] = [&"kb-left", &"kb-right", &"kb-mouse", &"gamepad"]

var _args: Dictionary = {}
var _scenes: Dictionary = {}
var _game: Variant = null
var _over_since: float = 0.0
var _sweep_age: Dictionary = {}
var _hires: bool = false
var _clean_root: Node = null
var _clean_native: bool = false


func _initialize() -> void:
	_load_game_hooks()
	for raw in OS.get_cmdline_user_args():
		var eq := raw.find("=")
		if eq < 0:
			_args[raw] = "1"
		else:
			_args[raw.substr(0, eq)] = raw.substr(eq + 1)
	_run.call_deferred()


func _load_game_hooks() -> void:
	_scenes = SCENES.duplicate()
	if FileAccess.file_exists(GAME_SCENES_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GAME_SCENES_PATH))
		if parsed is Dictionary:
			for key: Variant in parsed as Dictionary:
				_scenes[str(key)] = str((parsed as Dictionary)[key])
	if ResourceLoader.exists(GAME_HELPER_PATH):
		var script := load(GAME_HELPER_PATH) as GDScript
		if script != null:
			_game = script.new()
	if _game != null and _game.has_method("scenes"):
		var extra: Variant = _game.call("scenes")
		if extra is Dictionary:
			for key: Variant in extra as Dictionary:
				_scenes[str(key)] = str((extra as Dictionary)[key])


func _arg(key: String, fallback: String) -> String:
	return str(_args.get(key, fallback))


## Applies capture keys that a mode reads while it builds its tree: a Teamshot
## ruleset (`ruleset=res://...tres`) and a mode's first kitchen (`kitchen=N`
## for any director with a `start_kitchen_index` property, e.g. Foodball).
func _apply_pre_ready_args(node: Node) -> void:
	var ruleset_arg := _arg("ruleset", "")
	if not ruleset_arg.is_empty() and _has_property(node, "custom_ruleset"):
		if ResourceLoader.exists(ruleset_arg):
			node.set("custom_ruleset", load(ruleset_arg))
		else:
			printerr("capture: ruleset not found ", ruleset_arg)
	var kitchen_arg := _arg("kitchen", "")
	if not kitchen_arg.is_empty() and _has_property(node, "start_kitchen_index"):
		node.set("start_kitchen_index", maxi(int(kitchen_arg), 0))
	var arena_arg := _arg("arena", "")
	if not arena_arg.is_empty() and _has_property(node, "forced_arena_index"):
		node.set("forced_arena_index", maxi(int(arena_arg), 0))


func _has_property(node: Node, property_name: String) -> bool:
	for info: Dictionary in node.get_property_list():
		if str(info.get("name", "")) == property_name:
			return true
	return false


func _run() -> void:
	var scene_key := _arg("scene", "menu")
	var shot_name := _arg("name", scene_key)
	var out_dir := _arg("out", ProjectSettings.globalize_path("res://docs/media"))
	var seconds := maxf(float(_arg("seconds", "4.0")), 0.2)
	var boot := maxf(float(_arg("boot", "0.6")), 0.0)
	var do_start := _arg("start", "1") == "1"
	var use_bot := _arg("bot", "1") == "1"
	var assist := _arg("assist", "0") == "1"
	var tour := _arg("tour", "0") == "1"
	var stop_on_win := _arg("stop_on_win", "0") == "1"
	var players := clampi(int(_arg("players", "1")), 1, 4)
	var clip := _arg("clip", "0") == "1"
	_hires = _arg("hires", "0") == "1" and not clip
	var replay_arg := _arg("replay", "")
	var recording := replay_arg == "record"
	var want_gif := _arg("gif", "0") == "1"
	var want_webm := _arg("webm", "0") == "1"
	var replay_dir := _arg("replay_dir", out_dir.path_join("replays"))
	var replay_name := _arg("replay_name", shot_name)
	var loop_replay := _arg("loop", "0") == "1"
	var playback: Replay.Tape = null
	if not replay_arg.is_empty() and not recording:
		playback = Replay.Tape.load_file(Replay.resolve_path(replay_arg, replay_dir))
		if playback == null:
			printerr("capture: cannot load replay ", replay_arg)
			quit(1)
			return
	if recording and clip:
		printerr("capture: replay=record cannot be combined with clip=1")
		quit(1)
		return
	var stills: Array[float] = []
	for piece in _arg("stills", "1.0").split(",", false):
		if float(piece) > 0.0:
			stills.append(float(piece))
	if not clip:
		DirAccess.make_dir_recursive_absolute(out_dir)
	if _hires:
		# The canvas_items stretch scales the 1280 x 720 canvas up to the window.
		root.size = Vector2i(1920, 1080)
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	var scene_path := str(_scenes.get(scene_key, ""))
	if scene_key.begins_with("res://"):
		scene_path = scene_key
	if scene_path == "":
		printerr("capture: unknown scene ", scene_key)
		quit(1)
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		printerr("capture: cannot load ", scene_path)
		quit(1)
		return
	var scene_root := packed.instantiate()
	_apply_pre_ready_args(scene_root)
	root.add_child(scene_root)
	await process_frame
	await process_frame
	var stage: GameStage = scene_root.get("stage") as GameStage
	var recorder: Replay.Recorder = null
	var pilot: Replay.Pilot = null
	if stage != null:
		if playback != null:
			pilot = Replay.Pilot.new()
			pilot.name = "ReplayPilot"
			pilot.setup(playback, stage.input_hub, loop_replay)
			scene_root.add_child(pilot)
			pilot.start()
			print("capture: replay playback %s (%s)" % [replay_arg, playback.summary()])
		else:
			for index in mini(players, DEMO_SCHEMES.size()):
				stage.input_hub.debug_join(DEMO_SCHEMES[index], index)
			if recording:
				recorder = Replay.Recorder.new()
				recorder.name = "ReplayRecorder"
				scene_root.add_child(recorder)
				recorder.begin(stage.input_hub, {"scene": scene_key, "ruleset": _arg("ruleset", ""), "seed": int(_arg("seed", "0"))})
	elif scene_key == "login":
		# Shared login screen: join demo players on its own hub so the seat
		# cards show real avatars and colours.
		var hub_v: Variant = scene_root.get("hub")
		if hub_v != null and hub_v.has_method("debug_join"):
			for index in mini(players, DEMO_SCHEMES.size()):
				hub_v.call("debug_join", DEMO_SCHEMES[index], index)
			if scene_root.has_method("refresh"):
				scene_root.call("refresh")
	# Any other loaded scene is UI-only (recipe book, settings) and needs no stage.
	await _wait(boot)
	var level := int(_arg("level", "0"))
	var mode := int(_arg("mode", "0"))
	if _game != null and _game.has_method("after_boot"):
		do_start = bool(_game.call("after_boot", scene_key, scene_root, _args)) and do_start
	var seed_value := int(_arg("seed", "0"))
	if playback != null and seed_value == 0:
		seed_value = playback.seed_value
	if seed_value != 0:
		seed(seed_value)
		var prof: Variant = scene_root.get("profile")
		if prof != null:
			prof.round_tune.random_seed = seed_value
		var world: Variant = scene_root.get("world")
		if world != null and world.rng != null:
			world.rng.seed = seed_value
		Replay.apply_seed(stage, seed_value)
	if _arg("arena", "") != "":
		# A round avoids repeating the current arena; with the current index set
		# to the next one, the next pick always lands on the requested one.
		var arena_holder: Variant = null
		if scene_root.get("arenas") != null:
			arena_holder = scene_root
		elif scene_root.get("world") != null:
			arena_holder = scene_root.get("world")
		if arena_holder != null and arena_holder.get("arenas") != null and not arena_holder.arenas.is_empty():
			arena_holder.arena_index = (int(_arg("arena", "0")) + 1) % arena_holder.arenas.size()
	if do_start:
		if scene_root.has_method("start_level"):
			scene_root.call("start_level", level, mode)
		elif scene_root.has_method("start_round"):
			scene_root.call("start_round")
		elif scene_root.has_method("start_match"):
			scene_root.call("start_match")
	if _arg("aimpose", "0") == "1" and stage != null:
		_pose_aim(stage)
	var tuning_mode := _arg("tuning", "0")
	if tuning_mode != "0":
		var chrome: Variant = scene_root.get("chrome")
		if chrome != null:
			chrome.show_tuning_panel()
			if tuning_mode == "bottom":
				chrome.tuning.scroll_to_fraction.call_deferred(1.0)
	if _arg("settings", "0") == "1":
		var settings_chrome: Variant = scene_root.get("chrome")
		if settings_chrome != null:
			settings_chrome.open_settings()
	if use_bot and stage != null and pilot == null:
		var bot := BotPilot.new()
		bot.stage = stage
		bot.assist = assist
		bot.cheat = _arg("cheat", "0") == "1"
		var aim_hold := float(_arg("aim", "0"))
		if aim_hold > 0.0:
			bot.throw_hold_time = aim_hold
		bot.goal_provider = func() -> Array[Vector2]: return _goals(scene_key, scene_root)
		scene_root.add_child(bot)
	var sweep := _arg("sweep", "0") == "1"
	var elapsed := 0.0
	var next_still := 0
	var saved := 0
	var debug := _arg("debug", "0") == "1"
	var next_log := 0.0
	var exporting := (want_gif or want_webm) and not clip
	var frames_dir := ""
	var frame_count := 0
	if exporting:
		frames_dir = OS.get_temp_dir().path_join("gg-capture-frames-%d" % OS.get_process_id())
		ReplayExport.remove_dir(frames_dir)
		DirAccess.make_dir_recursive_absolute(frames_dir)
	_clean_root = scene_root if _arg("clean", "0") == "1" else null
	if _clean_root != null and _clean_root.has_method("set_capture_clean"):
		_clean_root.call("set_capture_clean", true)
		_clean_native = true
	while elapsed < seconds:
		await process_frame
		if _clean_root != null and not _clean_native:
			_hide_chrome(_clean_root)
		var delta := root.get_process_delta_time()
		elapsed += delta
		if exporting:
			var frame_image := root.get_texture().get_image()
			if frame_image != null:
				frame_image.save_png(frames_dir.path_join("frame%05d.png" % frame_count))
				frame_count += 1
		if pilot != null and not pilot.active and not loop_replay and not clip:
			break
		if sweep:
			_sweep(stage, delta)
		if debug and elapsed >= next_log:
			next_log += 3.0
			print("capture: t=%.0f %s | ball=%s | %s" % [elapsed, _summary(scene_root, scene_key), _ball_text(stage), _actor_text(stage)])
		if clip or stop_on_win:
			if _advance_flow(scene_root, scene_key, delta, tour, stop_on_win):
				if not clip:
					# Windowed run: keep one still of the final panel.
					_save_still(out_dir, shot_name, 0, 1)
					saved += 1
				break
		if clip:
			continue
		while next_still < stills.size() and elapsed >= stills[next_still]:
			_save_still(out_dir, shot_name, next_still, stills.size())
			saved += 1
			next_still += 1
	if exporting:
		if frame_count > 0:
			var measured_fps := clampf(float(frame_count) / maxf(elapsed, 0.001), 1.0, 120.0)
			var gif_path := replay_dir.path_join(shot_name + ".gif") if want_gif else ""
			var webm_path := replay_dir.path_join(shot_name + ".webm") if want_webm else ""
			var exported := ReplayExport.export(frames_dir, measured_fps, gif_path, webm_path)
			for key: String in ["gif", "webm"]:
				if not str(exported[key]).is_empty():
					print("capture: %s %s (%.1f fps, %d frames)" % [key, str(exported[key]), measured_fps, frame_count])
			for message: Variant in exported["errors"] as Array:
				printerr("capture: ", str(message))
		else:
			printerr("capture: no frames were grabbed for gif/webm export (needs a windowed run)")
		ReplayExport.remove_dir(frames_dir)
	if recorder != null:
		var recorded := recorder.finish()
		var tape_path := replay_dir.path_join(replay_name + ".replay")
		if recorded != null and recorded.save(tape_path):
			print("capture: replay %s (%s)" % [tape_path, recorded.summary()])
		else:
			printerr("capture: could not save replay ", tape_path)
	if not clip and saved == 0:
		_save_still(out_dir, shot_name, 0, 1)
		saved = 1
	print("capture: scene=%s name=%s seconds=%.1f clip=%s stills=%d end=%s" % [scene_key, shot_name, elapsed, str(clip), saved, _summary(scene_root, scene_key)])
	quit(0)


## Poses P1 in aim mode with a held ball (still shots of the aim arrow).
func _pose_aim(stage: GameStage) -> void:
	var player := stage.players.get(0) as Player
	if player == null or not is_instance_valid(player) or stage.balls.is_empty():
		return
	var ball: Ball = stage.balls[0]
	if ball == null or not is_instance_valid(ball):
		return
	player.take_ball(ball)
	var pose := PlayerIntent.new()
	pose.slot = 0
	pose.throw_held = true
	pose.dash_is_throw = true
	pose.dash_held = true
	pose.move_x = 1.0
	pose.move_y = -1.0
	stage.input_hub.debug_set_intent_override(0, pose, true)


## Verification helper: defeats every monster once it has been out of its
## portal for 2.5 s, so a tour can cover every wave without a skilled player.
func _sweep(stage: GameStage, delta: float) -> void:
	if stage == null:
		return
	for enemy in stage.enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.active:
			continue
		var id := enemy.get_instance_id()
		var age := float(_sweep_age.get(id, 0.0)) + delta
		_sweep_age[id] = age
		if age >= 2.5:
			enemy.force_defeat(0)


## Drives the flow past results screens when `tour` or `stop_on_win` is on.
## Returns true when the recording should stop (win panel shown, tour done).
func _advance_flow(scene_root: Node, scene_key: String, delta: float, tour: bool, stop_on_win: bool) -> bool:
	if not scene_root.has_method("state_name"):
		return false
	var state_name := str(scene_root.call("state_name"))
	if _game != null and _game.has_method("advance_flow"):
		var answer: Variant = _game.call("advance_flow", scene_root, scene_key, state_name, delta, tour, stop_on_win, _over_since)
		if answer is Dictionary and bool((answer as Dictionary).get("handled", false)):
			_over_since = float((answer as Dictionary).get("over_since", _over_since))
			return bool((answer as Dictionary).get("stop", false))
	# Generic round modes: a director with start_round() that reports
	# state_name() == "ROUND_OVER" and exposes round_won.
	if not scene_root.has_method("start_round") or state_name != "ROUND_OVER":
		_over_since = 0.0
		return false
	if stop_on_win and bool(scene_root.get("round_won")):
		_over_since += delta
		return _over_since >= 0.45
	if tour and _over_since >= 0.2:
		scene_root.call("start_round")
		_over_since = 0.0
		return false
	_over_since += delta
	return _over_since >= 0.45


func _summary(scene_root: Node, scene_key: String) -> String:
	if _game != null and _game.has_method("summary"):
		var custom := str(_game.call("summary", scene_root, scene_key))
		if not custom.is_empty():
			return custom
	if not scene_root.has_method("state_name"):
		return "scene=%s" % scene_key
	var state_name := str(scene_root.call("state_name"))
	var rules: Variant = scene_root.get("rules")
	if rules != null and rules.get("score") != null and rules.has_method("multiplier") and rules.get("lives_left") != null and rules.get("passes") != null:
		return "state=%s score=%d chain=x%d lives=%d passes=%d won=%s" % [state_name, int(rules.score), int(rules.multiplier(99)), int(rules.lives_left), int(rules.passes), str(scene_root.get("round_won"))]
	if rules != null and rules.get("score") != null and rules.get("lives_left") != null:
		return "state=%s score=%d lives=%d" % [state_name, int(rules.score), int(rules.lives_left)]
	return "state=%s" % state_name


func _wait(seconds: float) -> void:
	if seconds <= 0.0:
		return
	await create_timer(seconds).timeout


func _hide_chrome(scene_root: Node) -> void:
	for prop: String in ["hud", "hints", "chrome", "results"]:
		var v: Variant = scene_root.get(prop)
		if v is CanvasItem: (v as CanvasItem).visible = false
		elif v is CanvasLayer: (v as CanvasLayer).visible = false


func _save_still(out_dir: String, shot_name: String, index: int, total: int) -> void:
	var image := root.get_texture().get_image()
	if image == null:
		printerr("capture: no viewport image")
		return
	var want := Vector2i(1920, 1080) if _hires else Vector2i(1280, 720)
	if image.get_width() != want.x or image.get_height() != want.y:
		image.resize(want.x, want.y, Image.INTERPOLATE_NEAREST)
	image.convert(Image.FORMAT_RGBA8)
	var path := out_dir.path_join(shot_name + ".png") if total == 1 else out_dir.path_join("%s-%d.png" % [shot_name, index + 1])
	image.save_png(path)
	print("capture: still ", path)


func _goals(scene_key: String, scene_root: Node) -> Array[Vector2]:
	if _game != null and _game.has_method("goals"):
		var custom: Variant = _game.call("goals", scene_root, scene_key)
		if custom is Array and not (custom as Array).is_empty():
			var mapped: Array[Vector2] = []
			for point: Variant in custom as Array:
				mapped.append(point as Vector2)
			return mapped
	var points: Array[Vector2] = []
	var world: Variant = scene_root.get("world")
	if world != null and world.get("targets") != null:
		for target: Variant in world.get("targets"):
			if target != null and is_instance_valid(target) and bool(target.get("active")):
				points.append((target as Node2D).global_position)
		if not points.is_empty():
			return points
	var stage := scene_root.get("stage") as GameStage
	if stage != null:
		for enemy in stage.enemies:
			if enemy != null and is_instance_valid(enemy) and enemy.active:
				points.append(enemy.global_position)
	return points


func _ball_text(stage: GameStage) -> String:
	if stage == null:
		return "-"
	var parts: Array[String] = []
	for ball in stage.balls:
		if ball != null and is_instance_valid(ball):
			parts.append("%s(%.0f,%.0f)%s" % ["H" if not ball.is_free() else "F", ball.global_position.x, ball.global_position.y, ("v%.0f" % ball.velocity.length()) if ball.is_free() else ""])
	return " ".join(parts)


func _actor_text(stage: GameStage) -> String:
	if stage == null:
		return "-"
	var parts: Array[String] = []
	for slot: int in stage.players.keys():
		var player := stage.players[slot] as Player
		if player != null and is_instance_valid(player):
			var cell_below := Vector2i(int(floor(player.global_position.x / 32.0)), int(floor((player.global_position.y + 18.0) / 32.0)))
			parts.append("P%d(%.0f,%.0f)%s%s%s[vel %.0f,%.0f above=%s]" % [slot + 1, player.global_position.x, player.global_position.y, "" if player.can_be_hurt() else "*", "R" if player.respawning else "", "H" if player.is_holding() else "", player.velocity.x, player.velocity.y, str(stage.grid.is_solid(cell_below.x, cell_below.y))])
	for enemy in stage.enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.active:
			parts.append("E(%.0f,%.0f)%dh" % [enemy.global_position.x, enemy.global_position.y, enemy.health])
	return " ".join(parts)
