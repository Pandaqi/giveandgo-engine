extends SceneTree
## Dev capture driver: boots one mode, joins demo players, lets the simple bot
## play if asked, and saves stills (windowed run) or frames for a clip (when
## run with --write-movie). Use tools/dev/capture.sh for the easy command line.
##
## Keys (after `--` on the Godot command line):
##   scene=campaign|arcade|teamshot|lab|versus|login|menu, or a direct
##             res://modules/<mode>/<scene>.tscn path for any GameStage scene
##   start=1|0   bot=1|0   assist=1|0 (invulnerable only; default 0)
##   arena=N  (arcade / teamshot: force arena index N, e.g. 0 = Sunny Yard,
##             1 = Bumper Loft)
##   cheat=1|0 (bot teleports to the next route waypoint after 1.2 s stuck)
##   map=1|2 (campaign: stay on the world map instead of starting; 2 opens the
##             landmark's play settings panel)  tutorial=1|0 (force level 0 only)
##   level=0..4  mode=0..2  unlock=1|0  players=1|2
##   seconds=4.0  boot=0.6  stills=1.0,2.5  name=shot  out=<folder>  clip=1|0
##   aim=SECONDS (bot keeps the throw button held this long, to still the aim arc)
##   aimpose=1|0 (campaign: hold a ball and aim up-right with P1 for an aim still)
##   tour=1|0  (press through results: campaign goes to the next level,
##             arcade replays)  stop_on_win=1|0 (end after the win panel)
##   sweep=1|0 (verification only: defeat each monster 2.5 s after it jumps
##             out of its portal, to check every wave and the level chain)
##   tuning=1|bottom (open the live tuning panel; bottom scrolls to the UI
##             section with the colour pickers)
##   settings=1|0 (open the settings panel over the pause menu)
##   seed=N  (fixed RNG seed for repeatable recordings; 0 = random)

const BotPilot := preload("res://tools/dev/bot-pilot.gd")
const SCENES := {
	"campaign": "res://modules/campaign/campaign.tscn",
	"arcade": "res://modules/arcade/target-rush.tscn",
	"teamshot": "res://modules/lobby/teamshot/teamshot.tscn",
	"lab": "res://modules/lab/lab.tscn",
	"versus": "res://modules/lobby/versus/versus.tscn",
	"login": "res://modules/lobby/login.tscn",
	"menu": "res://modules/lobby/main-menu.tscn",
}
## Input schemes used for demo players, in join order (slots 0..3).
const DEMO_SCHEMES: Array[StringName] = [&"kb-left", &"kb-right", &"kb-mouse", &"gamepad"]

var _args: Dictionary = {}
var _over_since: float = 0.0
var _sweep_age: Dictionary = {}


func _initialize() -> void:
	for raw in OS.get_cmdline_user_args():
		var eq := raw.find("=")
		if eq < 0:
			_args[raw] = "1"
		else:
			_args[raw.substr(0, eq)] = raw.substr(eq + 1)
	_run.call_deferred()


func _arg(key: String, fallback: String) -> String:
	return str(_args.get(key, fallback))


func _run() -> void:
	var scene_key := _arg("scene", "campaign")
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
	var stills: Array[float] = []
	for piece in _arg("stills", "1.0").split(",", false):
		if float(piece) > 0.0:
			stills.append(float(piece))
	if not clip:
		DirAccess.make_dir_recursive_absolute(out_dir)
	var scene_path := str(SCENES.get(scene_key, ""))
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
	root.add_child(scene_root)
	await process_frame
	await process_frame
	var stage: GameStage = scene_root.get("stage") as GameStage
	if stage != null:
		for index in mini(players, DEMO_SCHEMES.size()):
			stage.input_hub.debug_join(DEMO_SCHEMES[index], index)
	elif scene_key == "login":
		# Shared login screen: join demo players on its own hub so the seat
		# cards show real avatars and colours.
		var hub_v: Variant = scene_root.get("hub")
		if hub_v != null and hub_v.has_method("debug_join"):
			for index in mini(players, DEMO_SCHEMES.size()):
				hub_v.call("debug_join", DEMO_SCHEMES[index], index)
			if scene_root.has_method("refresh"):
				scene_root.call("refresh")
	elif scene_key != "menu":
		printerr("capture: scene has no stage")
		quit(1)
		return
	await _wait(boot)
	var level := int(_arg("level", "0"))
	var mode := int(_arg("mode", "0"))
	if scene_key == "campaign" and _arg("unlock", "0") == "1":
		var progress: Variant = scene_root.get("progress")
		var campaign: Variant = scene_root.get("campaign")
		if progress != null and campaign != null:
			for index in mini(level, campaign.levels.size()):
				progress.mark_completed(campaign.levels[index].id, &"easy")
	var map_mode := _arg("map", "0")
	if scene_key == "campaign" and map_mode != "0":
		do_start = false
		var lobby: Variant = scene_root.get("lobby")
		if lobby != null:
			lobby.pick_level(level, scene_root.get("run"), scene_root.get("campaign"), scene_root.get("progress"), scene_root.get("view"), scene_root.get("profile"))
			lobby.pick_mode(mode, scene_root.get("run"), scene_root.get("campaign"), scene_root.get("view"))
			if map_mode == "2":
				var world_map: Variant = scene_root.get("world_map")
				if world_map != null:
					world_map.call("_confirm")
	var seed_value := int(_arg("seed", "0"))
	if seed_value != 0:
		seed(seed_value)
		var prof: Variant = scene_root.get("profile")
		if prof != null:
			prof.round_tune.random_seed = seed_value
		var world: Variant = scene_root.get("world")
		if world != null and world.rng != null:
			world.rng.seed = seed_value
	if (scene_key == "arcade" or scene_key == "teamshot") and _arg("arena", "") != "":
		# A round avoids repeating the current arena; with the current index set
		# to the next one, the next pick always lands on the requested one.
		var arena_holder: Variant = scene_root.get("world") if scene_key == "arcade" else scene_root
		if arena_holder != null and arena_holder.get("arenas") != null and not arena_holder.arenas.is_empty():
			arena_holder.arena_index = (int(_arg("arena", "0")) + 1) % arena_holder.arenas.size()
	if do_start:
		match scene_key:
			"campaign":
				scene_root.call("start_level", level, mode)
			"arcade", "teamshot":
				scene_root.call("start_round")
			"versus":
				scene_root.call("start_match")
	if _arg("aimpose", "0") == "1" and scene_key == "campaign":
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
	if use_bot and stage != null:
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
	while elapsed < seconds:
		await process_frame
		var delta := root.get_process_delta_time()
		elapsed += delta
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
	if scene_key == "arcade" or scene_key == "teamshot":
		if state_name != "ROUND_OVER":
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
	if scene_key != "campaign" or state_name != "results":
		_over_since = 0.0
		return false
	var run: Variant = scene_root.get("run")
	var won := bool(run.results_won) if run != null else false
	if stop_on_win and won:
		_over_since += delta
		return _over_since >= 0.45
	if tour:
		_over_since += delta
		if stop_on_win and won:
			return _over_since >= 0.45
		var lock_left := float(run.results_lock_left) if run != null else 0.0
		if _over_since >= lock_left + 0.6:
			_over_since = 0.0
			scene_root.call("_continue_from_results")
		return false
	return false


func _summary(scene_root: Node, scene_key: String) -> String:
	if not scene_root.has_method("state_name"):
		return "scene=%s" % scene_key
	var state_name := str(scene_root.call("state_name"))
	if scene_key == "campaign":
		var run: Variant = scene_root.get("run")
		if run == null:
			return "state=%s" % state_name
		var stage: GameStage = scene_root.get("stage") as GameStage
		var alive := stage.active_enemy_count() if stage != null else 0
		var shots := stage.active_shot_count() if stage != null else 0
		return "state=%s level=%d wave=%d cleared=%d score=%d won=%s enemies=%d shots=%d pending=%d" % [state_name, int(run.selected_level), int(run.wave_index) + 1, int(run.waves_cleared), int(run.score), str(run.results_won), alive, shots, int(run.pending_spawns)]
	if scene_key == "arcade":
		return "state=%s targets=%d score=%d won=%s" % [state_name, int(scene_root.get("targets_hit")), int(scene_root.get("score")), str(scene_root.get("round_won"))]
	if scene_key == "teamshot":
		var rules: Variant = scene_root.get("rules")
		if rules == null:
			return "state=%s" % state_name
		return "state=%s score=%d chain=x%d lives=%d passes=%d rank=%s won=%s" % [state_name, int(rules.score), int(rules.multiplier(99)), int(rules.lives_left), int(rules.passes), str(scene_root.get("rank")), str(scene_root.get("round_won"))]
	return "state=%s" % state_name


func _wait(seconds: float) -> void:
	if seconds <= 0.0:
		return
	await create_timer(seconds).timeout


func _save_still(out_dir: String, shot_name: String, index: int, total: int) -> void:
	var image := root.get_texture().get_image()
	if image == null:
		printerr("capture: no viewport image")
		return
	if image.get_width() != 1280 or image.get_height() != 720:
		image.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	image.convert(Image.FORMAT_RGBA8)
	var path := out_dir.path_join(shot_name + ".png") if total == 1 else out_dir.path_join("%s-%d.png" % [shot_name, index + 1])
	image.save_png(path)
	print("capture: still ", path)


func _goals(scene_key: String, scene_root: Node) -> Array[Vector2]:
	var points: Array[Vector2] = []
	if scene_key == "arcade":
		var world: Variant = scene_root.get("world")
		if world != null:
			for target: Variant in world.get("targets"):
				if target != null and is_instance_valid(target) and bool(target.get("active")):
					points.append((target as Node2D).global_position)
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
