class_name VersusDirector
extends Node
## Versus mode: local free-for-all duel for 2+ players on the Duel Court
## arena. Every player enters from the shared login screen (LobbySession);
## a fast ball hit or a spike costs one life, the last player standing wins.
## After the duel: REMATCH or back to the Main Menu. No enemies, no lobby.

enum State { WAITING, PLAYING, ROUND_OVER }

const MAIN_MENU_SCENE := "res://giveandgo-engine/modules/lobby/main-menu.tscn"
const LAB_SCENE_SETTING := "giveandgo/lab_scene"
const DUEL_ARENA_PATH := "res://giveandgo-engine/modules/lobby/versus/duel-court/arena.tres"
const BALL_SPEC_PATH := "res://giveandgo-engine/modules/balls/specs/match-ball.tres"
const UI_LAYER := 5
const SECONDARY_LABEL := "Physics Lab"
const DEFAULT_CENTER := Vector2(512.0, 288.0)
const MIN_PLAYERS := 2

## Optional overrides for tests: set before adding the node to the tree.
var custom_profile: TuningProfile
var custom_catalog: InputCatalog
var custom_arena: ArenaSpec
var custom_ball_spec: BallSpec

var profile: TuningProfile
var catalog: InputCatalog
var arena: ArenaSpec
var ball_spec: BallSpec
var stage: GameStage
var chrome: GameChrome
var hud: VersusHud
var results: ResultsPanel
var rules := VersusRules.new()
var picks := PlayerPicks.new()

var state: State = State.WAITING
var results_lock_left: float = 0.0
var winner_slot: int = -1

var _keys := MenuKeys.new()
var _hit_wait: Dictionary = {}


func _ready() -> void:
	_build()
	_restore_session()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


# --- Setup -----------------------------------------------------------------

func _build() -> void:
	profile = custom_profile if custom_profile != null else TuningStore.load_default()
	if profile == null:
		profile = TuningProfile.new()
	profile.ensure_valid()
	catalog = custom_catalog if custom_catalog != null else InputCatalog.load_default()
	arena = custom_arena
	if arena == null and ResourceLoader.exists(DUEL_ARENA_PATH):
		arena = load(DUEL_ARENA_PATH) as ArenaSpec
	if arena == null:
		arena = ArenaSpec.new()
	ball_spec = custom_ball_spec
	if ball_spec == null and ResourceLoader.exists(BALL_SPEC_PATH):
		ball_spec = load(BALL_SPEC_PATH) as BallSpec
	if ball_spec == null:
		ball_spec = BallSpec.new()

	stage = GameStage.new()
	stage.name = "Stage"
	add_child(stage)
	stage.setup(profile, catalog)
	stage.set_arena(arena)
	stage.player_joined.connect(_on_player_joined)
	stage.player_left.connect(_on_player_left)
	stage.player_moved.connect(_on_player_moved)

	chrome = GameChrome.new()
	chrome.name = "Chrome"
	add_child(chrome)
	chrome.setup(profile, catalog, SECONDARY_LABEL if not _lab_scene_path().is_empty() else "")
	chrome.pause_opened.connect(func() -> void: stage.feedback.pause_opened())
	chrome.restart_requested.connect(_on_restart_requested)
	chrome.secondary_requested.connect(_go_to_lab)
	chrome.title_requested.connect(_go_to_main_menu)
	chrome.quit_requested.connect(func() -> void: get_tree().quit())
	chrome.profile_replaced.connect(_on_profile_replaced)
	chrome.settings_changed.connect(func(_settings: GameSettings) -> void: _sync_rules())
	chrome.leave_requested.connect(_on_leave_requested)

	var ui_layer := CanvasLayer.new()
	ui_layer.name = "VersusLayer"
	ui_layer.layer = UI_LAYER
	add_child(ui_layer)
	hud = VersusHud.new()
	hud.name = "VersusHud"
	ui_layer.add_child(hud)
	hud.setup(profile.ui, picks)
	results = ResultsPanel.new()
	results.name = "VersusResults"
	ui_layer.add_child(results)
	results.setup(profile.ui)
	results.action_selected.connect(_on_results_action)


func _restore_session() -> void:
	LobbySession.apply_to(stage.input_hub, picks)
	for slot_value: int in picks.characters.keys():
		_apply_skin(slot_value, stage.players.get(slot_value) as Player)
	if stage.input_hub.joined_count() < MIN_PLAYERS:
		_enter_waiting()
	else:
		start_match()


func _enter_waiting() -> void:
	state = State.WAITING
	hud.close()
	results.hide_panel()
	chrome.set_pausable(false)
	for slot in stage.input_hub.assigned_slots():
		var player := stage.players.get(int(slot)) as Player
		if player != null and is_instance_valid(player):
			player.frozen = true
	_sync_rules()


# --- Match flow ------------------------------------------------------------

## Starts (or restarts) the duel with everyone currently joined (2+ players).
func start_match() -> bool:
	var hub := stage.input_hub
	if hub == null or hub.joined_count() < MIN_PLAYERS:
		return false
	stage.clear_pending()
	results.hide_panel()
	_hit_wait.clear()
	results_lock_left = 0.0
	winner_slot = -1
	state = State.PLAYING
	rules.begin(hub.assigned_slots(), VersusRules.START_LIVES)
	for slot in hub.assigned_slots():
		if not stage.players.has(int(slot)):
			stage.spawn_player(int(slot))
		var player := stage.players.get(int(slot)) as Player
		if player == null or not is_instance_valid(player):
			continue
		_apply_skin(int(slot), player)
		var spawn := arena.player_spawn_for(int(slot)) if arena != null else DEFAULT_CENTER
		player.reset_for_round(spawn)
		player.start_invulnerability(VersusRules.RESPAWN_INVULNERABILITY)
	stage.reset_balls_for_players([ball_spec])
	hud.open()
	hud.update_board(rules)
	chrome.set_pausable(true)
	stage.feedback.run_started()
	stage.feedback.popup(_center(), "FIGHT!", profile.ui.accent)
	_sync_rules()
	return true


func _finish(winner: int) -> void:
	if state != State.PLAYING:
		return
	state = State.ROUND_OVER
	winner_slot = winner
	for slot_v: int in stage.players.keys():
		var player := stage.players[slot_v] as Player
		if player != null and is_instance_valid(player) and not player.is_downed():
			player.drop_held_ball()
			player.cheer()
	stage.feedback.run_victory()
	hud.update_board(rules)
	results_lock_left = profile.feedback.results_lock_time
	var lines := PackedStringArray()
	for slot in rules.order:
		lines.append("P%d   hits %d   lives left %d" % [slot + 1, rules.score_of(slot), maxi(rules.lives_of(slot), 0)])
	var actions: Array[Dictionary] = [
		{"id": &"again", "label": "REMATCH"},
		{"id": &"menu", "label": "MAIN MENU"},
	]
	var title := "P%d WINS!" % (winner + 1) if winner >= 0 else "DRAW!"
	var title_color := picks.color_of(winner) if winner >= 0 else profile.ui.accent
	results.open(true, title, "Versus  —  free-for-all duel", lines, "A: rematch   ·   Q: main menu",
		title_color, profile.ui.good, actions)
	_sync_rules()


func _on_results_action(id: StringName) -> void:
	if state != State.ROUND_OVER or results_lock_left > 0.0:
		return
	match id:
		&"again":
			start_match()
		&"menu":
			_go_to_main_menu()


# --- Duel tick -------------------------------------------------------------

func _tick_playing(delta: float) -> void:
	for key: Variant in _hit_wait.keys():
		var left := float(_hit_wait[key]) - delta
		if left <= 0.0:
			_hit_wait.erase(key)
		else:
			_hit_wait[key] = left
	_tick_spikes()
	if state != State.PLAYING:
		return
	_tick_ball_hits()


func _tick_spikes() -> void:
	var grid := stage.grid
	if grid == null:
		return
	var half_probe := Vector2(0.0, 4.0)
	for slot: int in rules.order.duplicate():
		if state != State.PLAYING:
			return
		if rules.is_eliminated(slot):
			continue
		var player := stage.players.get(slot) as Player
		if player == null or not is_instance_valid(player) or not player.can_be_hurt() or player.respawning:
			continue
		var half := player.half_extents()
		var touching := grid.overlaps_kind(player.global_position, half, TileKind.Kind.SPIKE) \
			or grid.overlaps_kind(player.global_position + half_probe, half, TileKind.Kind.SPIKE)
		if touching:
			_apply_hit({"ball": null, "slot": slot, "player": player, "key": ""}, -1)


func _tick_ball_hits() -> void:
	for ball: Ball in stage.balls.duplicate():
		if state != State.PLAYING:
			return
		var spot := _first_ball_hit(ball)
		if spot.is_empty():
			continue
		var hit_ball := spot.get("ball") as Ball
		var attacker := hit_ball.last_touch_slot if hit_ball != null else -1
		_apply_hit(spot, attacker)


func _first_ball_hit(ball: Ball) -> Dictionary:
	if ball == null or not is_instance_valid(ball) or not ball.is_free():
		return {}
	if ball.velocity.length() < VersusRules.HIT_SPEED:
		return {}
	for slot in rules.order:
		if rules.is_eliminated(slot):
			continue
		var player := stage.players.get(slot) as Player
		if player == null or not is_instance_valid(player) or not player.can_be_hurt() or player.respawning:
			continue
		if ball.throw_slot == slot and ball.bounce_count == 0:
			continue
		var key := "%d:%d" % [ball.get_instance_id(), slot]
		if float(_hit_wait.get(key, 0.0)) > 0.0:
			continue
		var player_half := player.half_extents()
		var delta := stage.grid.nearest_delta(ball.global_position, player.global_position)
		var reach := ball.radius()
		if absf(delta.x) < player_half.x + reach and absf(delta.y) < player_half.y + reach:
			return {"ball": ball, "slot": slot, "player": player, "key": key}
	return {}


func _apply_hit(hit: Dictionary, attacker: int) -> void:
	var slot := int(hit.get("slot", -1))
	var player := hit.get("player") as Player
	var ball := hit.get("ball") as Ball
	if player == null or not is_instance_valid(player):
		return
	var result := rules.register_hit(slot, attacker)
	if bool(result.get("ignored", true)):
		return
	var key := str(hit.get("key", ""))
	if not key.is_empty():
		_hit_wait[key] = VersusRules.HIT_COOLDOWN
	if ball != null and ball.velocity.length() > 0.01:
		# Knock the ball through the victim so it never sticks on the body.
		ball.velocity = ball.velocity.normalized() * maxf(ball.velocity.length() * 0.65, 240.0)
	var color := picks.color_of(slot)
	stage.feedback.player_hit(slot, player.global_position, false)
	stage.feedback.shake(profile.feedback.shake_from_target, true)
	stage.hit_stop.trigger(profile.feedback.target_hitstop)
	stage.audio.play(Sfx.TARGET, profile.feedback.sfx_target_db, stage.feedback.jitter())
	stage.feedback.burst(Fx.Kind.STAR, player.global_position, color, profile.feedback.target_star_count,
		profile.feedback.target_star_speed, profile.feedback.target_star_life, profile.feedback.target_star_gravity)
	var scored := int(result.get("scored", -1))
	if scored >= 0:
		stage.feedback.popup(player.global_position + Vector2(0.0, -44.0), "+1 P%d" % (scored + 1), picks.color_of(scored))
	if bool(result.get("eliminated", false)):
		player.set_downed()
		stage.feedback.player_downed(slot, player.global_position)
	else:
		player.begin_respawn()
		stage.schedule(VersusRules.RESPAWN_DELAY, _respawn_player.bind(slot, player))
	hud.update_board(rules)
	var finished := int(result.get("winner", -1))
	if finished >= 0:
		_finish(finished)


func _respawn_player(slot: int, player: Player) -> void:
	if state != State.PLAYING or player == null or not is_instance_valid(player) or not player.respawning:
		return
	var spawn := arena.player_spawn_for(slot) if arena != null else DEFAULT_CENTER
	player.revive_at(spawn, VersusRules.RESPAWN_INVULNERABILITY)
	stage.feedback.player_respawned(slot, spawn, 0.0)


func _tick_round_over(delta: float) -> void:
	results_lock_left = maxf(0.0, results_lock_left - delta)
	if results_lock_left > 0.0:
		return
	var hub := stage.input_hub
	var step := _keys.axis_x(hub)
	if step != 0:
		results.move_selection(step)
	if (hub != null and (hub.is_start_just_pressed() or _keys.any_play_pressed(hub))) or _keys.pressed_once(KEY_ENTER):
		if results.visible:
			results.activate_selected()
		return
	if _keys.pressed_once(KEY_Q) or _keys.pressed_once(KEY_BACKSPACE) or _keys.pressed_once(KEY_ESCAPE):
		_go_to_main_menu()


# --- Signals and helpers ---------------------------------------------------

func _on_player_joined(slot: int, _scheme: InputScheme) -> void:
	var player := stage.players.get(slot) as Player
	if player != null and is_instance_valid(player):
		_apply_skin(slot, player)
	if state == State.PLAYING:
		rules.add_slot(slot)
		if player != null and is_instance_valid(player):
			player.start_invulnerability(VersusRules.RESPAWN_INVULNERABILITY)
		stage.ensure_ball_per_player([ball_spec])
		hud.update_board(rules)
	elif state == State.WAITING:
		if player != null and is_instance_valid(player):
			player.frozen = true
	_sync_rules()


func _on_player_left(slot: int, _scheme: InputScheme) -> void:
	rules.remove_slot(slot)
	if state == State.PLAYING:
		hud.update_board(rules)
		var alive := rules.alive_slots()
		if rules.player_count() > 0 and alive.size() <= 1:
			_finish(alive[0] if alive.size() == 1 else -1)
	_sync_rules()


func _on_player_moved(from_slot: int, to_slot: int, _scheme: InputScheme) -> void:
	rules.move_slot(from_slot, to_slot)
	picks.move_slot(from_slot, to_slot)
	if state == State.PLAYING:
		_apply_skin(to_slot, stage.players.get(to_slot) as Player)
		hud.update_board(rules)


func _apply_skin(slot: int, player: Player) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not picks.has_slot(slot):
		picks.reset_slot(slot)
	player.apply_skin(picks.character_index_of(slot), picks.color_of(slot))


func _on_leave_requested(slot: int) -> void:
	if stage.input_hub != null:
		stage.input_hub.leave_slot(slot)


func _on_restart_requested() -> void:
	start_match()


func _sync_rules() -> void:
	if chrome != null:
		chrome.apply_match_rules(stage, state == State.PLAYING, -1.0)


func _on_profile_replaced(new_profile: TuningProfile) -> void:
	profile = new_profile
	profile.ensure_valid()
	stage.apply_profile(profile)
	chrome.apply_ui(profile.ui)
	hud.setup(profile.ui, picks)
	results.apply_ui(profile.ui)
	if state == State.PLAYING:
		hud.update_board(rules)


## Optional sandbox scene the pause menu links to (project setting).
func _lab_scene_path() -> String:
	return str(ProjectSettings.get_setting(LAB_SCENE_SETTING, ""))


func _go_to_lab() -> void:
	var lab_scene := _lab_scene_path()
	_go_to_scene(lab_scene if not lab_scene.is_empty() else MAIN_MENU_SCENE)


func _go_to_main_menu() -> void:
	_go_to_scene(MAIN_MENU_SCENE)


func _go_to_scene(path: String) -> void:
	get_tree().paused = false
	if ResourceLoader.exists(path):
		PopStyle.change_scene(get_tree(), path)


func _center() -> Vector2:
	return arena.center_px() if arena != null else DEFAULT_CENTER


func state_name() -> String:
	return str(State.keys()[state])


func _physics_process(delta: float) -> void:
	match state:
		State.WAITING:
			if stage.input_hub.joined_count() >= MIN_PLAYERS:
				start_match()
		State.PLAYING:
			_tick_playing(delta)
		State.ROUND_OVER:
			_tick_round_over(delta)
	_update_debug()


func _update_debug() -> void:
	if chrome == null or stage == null or not chrome.debug_visible():
		return
	var lines := PackedStringArray()
	var parts: Array[String] = []
	for slot in rules.order:
		parts.append("P%d:%d(%d)" % [slot + 1, rules.lives_of(slot), rules.score_of(slot)])
	lines.append("VERSUS %s  %s" % [state_name(), "  ".join(parts)])
	if stage.has_arena():
		lines.append_array(stage.debug_lines())
	chrome.set_debug_lines(lines)
