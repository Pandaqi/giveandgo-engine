class_name TeamshotDirector
extends Node
## Shared Teamshot mode: co-op score attack for 1-8 players on one team. One
## arena, one ball, one shared score and one shared life pool. Passing the ball
## to a teammate raises the pass chain; the next defeated monster cashes it in.
## Monsters spawn faster and tougher as the clock runs down. The round ends on
## time (rank S/A/B/C from the team score plus life bonus) or when the shared
## lives run out. The game supplies a TeamshotRuleset; pacing lives in
## TeamshotTune. Enters from the shared login screen via LobbySession.

enum State { WAITING, PLAYING, ROUND_OVER }

const MAIN_MENU_SCENE := "res://giveandgo-engine/modules/lobby/main-menu.tscn"
const MODE_LABEL := "Teamshot"
const DEFAULT_VIEW_ZOOM := 1.25
const DEFAULT_VIEW_CENTER := Vector2(512.0, 288.0)

## Optional overrides for tests: set before adding the node to the tree.
var custom_profile: TuningProfile
var custom_catalog: InputCatalog
var custom_ruleset: TeamshotRuleset
var custom_arenas: Array[ArenaSpec] = []
var custom_ball_specs: Array[BallSpec] = []
var custom_enemy_specs: Array[EnemySpec] = []
## Picks this arena index every round instead of a random one (-1 = random).
## The shared capture driver sets it through its `arena=N` key.
var forced_arena_index: int = -1

var profile: TuningProfile
var catalog: InputCatalog
var ruleset: TeamshotRuleset
var tune: TeamshotTune
var arenas: Array[ArenaSpec] = []
var ball_specs: Array[BallSpec] = []
var enemy_specs: Array[EnemySpec] = []
var stage: GameStage
var chrome: GameChrome
var hud: TeamshotHud
var results: ResultsPanel
var rules := TeamshotRules.new()
var picks := PlayerPicks.new()
var rng := RandomNumberGenerator.new()
## Teamshot of the week: fixed weekly seed plus the local weekly leaderboard.
var weekly_mode: bool = false
var weekly_label: String = ""
var weekly_hash: String = ""

var state: State = State.WAITING
var arena_index: int = -1
var time_left: float = 0.0
var round_won: bool = false
var rank: String = "C"
var final_score: int = 0
var final_bonus: int = 0
var results_lock_left: float = 0.0

var _keys := MenuKeys.new()
var _next_spawn_at: float = 0.0
## Balls whose `pass_made` signal is already connected this round.
var _hooked_balls: Dictionary = {}
var _safe_spots: Dictionary = {}
var _respawn_spots: Dictionary = {}
var _join_grace: Dictionary = {}

func _ready() -> void:
	TeamshotSetup.load_data(self)
	TeamshotSetup.build_tree(self)
	_start_from_session()

## Restores the seats and picks from the shared login screen and starts the
## round straight away; with nobody joined (direct launch) it waits for the
## first player and starts on the next tick.
func _start_from_session() -> void:
	LobbySession.apply_to(stage.input_hub, picks)
	for slot_value: int in stage.input_hub.assigned_slots():
		_apply_skin(int(slot_value), stage.players.get(int(slot_value)) as Player)
	if stage.input_hub.joined_count() > 0:
		start_round()
	else:
		_enter_waiting()

func _reset_round_state() -> void:
	rules.begin([], tune.shared_lives, ruleset.chain_rule if ruleset != null else &"pass")
	time_left = tune.round_time
	round_won = false
	rank = "C"
	final_score = 0
	final_bonus = 0
	results_lock_left = 0.0
	_next_spawn_at = tune.initial_spawn_delay
	_join_grace.clear()
	_hooked_balls.clear()
	_safe_spots.clear()
	_respawn_spots.clear()

func _next_arena() -> ArenaSpec:
	if arenas.is_empty():
		return null
	if forced_arena_index >= 0 and forced_arena_index < arenas.size():
		return arenas[forced_arena_index]
	if arenas.size() == 1:
		return arenas[0]
	var candidate := rng.randi_range(0, arenas.size() - 1)
	if candidate == arena_index:
		candidate = (candidate + 1) % arenas.size()
	return arenas[candidate]

func _show_arena(arena: ArenaSpec) -> void:
	arena_index = arenas.find(arena)
	stage.set_arena(arena if arena != null else ArenaSpec.new())

func _enter_waiting() -> void:
	state = State.WAITING
	stage.clear_pending()
	_reset_round_state()
	var arena := _next_arena()
	_show_arena(arena)
	stage.reset_balls_to_loadout(ball_specs)
	for slot_v: int in stage.input_hub.assigned_slots():
		var player := stage.players.get(int(slot_v)) as Player
		if player == null or not is_instance_valid(player):
			continue
		player.reset_for_round(arena.player_spawn_for(int(slot_v)) if arena != null else DEFAULT_VIEW_CENTER)
		player.frozen = true
	results.hide_panel()
	hud.close()
	chrome.set_pausable(false)
	_sync_rules()

func start_round() -> bool:
	if stage.input_hub.joined_count() <= 0:
		return false
	stage.clear_pending()
	_reset_round_state()
	var arena := _next_arena()
	_show_arena(arena)
	state = State.PLAYING
	for slot_v: int in stage.input_hub.assigned_slots():
		if not stage.players.has(int(slot_v)):
			stage.spawn_player(int(slot_v))
		_apply_skin(int(slot_v), stage.players.get(int(slot_v)) as Player)
	rules.begin(stage.input_hub.assigned_slots(), tune.shared_lives, ruleset.chain_rule if ruleset != null else &"pass")
	var spawns: Array[Vector2] = arena.player_spawns if arena != null else []
	stage.reset_players_for_run(spawns, 0.0)
	stage.reset_balls_to_loadout(ball_specs)
	results.hide_panel()
	hud.open()
	hud.set_view_center(arena.center_px() if arena != null else DEFAULT_VIEW_CENTER)
	hud.set_view_zoom(stage.camera.base_zoom.x if stage.camera != null else DEFAULT_VIEW_ZOOM)
	time_left = tune.round_time
	_update_hud()
	hud.show_banner("TEAMSHOT!", profile.ui.accent)
	chrome.set_pausable(true)
	stage.feedback.run_started()
	_sync_rules()
	return true


func _finish_round(won: bool) -> void:
	if state != State.PLAYING:
		return
	state = State.ROUND_OVER
	round_won = won
	rules.finish(tune.life_bonus)
	final_bonus = rules.final_bonus
	final_score = rules.total_score()
	rank = TeamshotRules.rank_for(final_score, tune.rank_s, tune.rank_a, tune.rank_b)
	var weekly_result := TeamshotWeekly.record_round(rules, ruleset, tune, weekly_label, weekly_hash, final_score, rank, stage.players.size()) if weekly_mode else {}
	stage.clear_pending()
	TeamshotFeedback.clear_field(stage)
	for slot_v: int in stage.players.keys():
		var player := stage.players[slot_v] as Player
		if player != null and is_instance_valid(player) and not player.is_downed():
			player.drop_held_ball()
			player.cheer()
	if won:
		stage.feedback.run_victory()
		var arena := _current_arena()
		var size := arena.size_px() if arena != null else Vector2(1280.0, 704.0)
		stage.feedback.arcade_confetti(stage.schedule, size * 0.5, size, rng)
	else:
		stage.feedback.run_game_over()
	hud.close()
	TeamshotWeekly.open_results_for(self, rank, final_score, final_bonus, weekly_result)
	results_lock_left = profile.feedback.results_lock_time
	stage.feedback.shake(0.32 if won else 0.12, true)
	chrome.set_pausable(true)
	_sync_rules()


func _on_results_action(id: StringName) -> void:
	if state != State.ROUND_OVER or results_lock_left > 0.0:
		return
	match id:
		&"again":
			start_round()
		&"menu":
			_go_to_main_menu()


func _sync_rules() -> void:
	if chrome != null:
		chrome.apply_match_rules(stage, state == State.PLAYING, -1.0)


func _on_settings_changed(_settings: GameSettings) -> void:
	_sync_rules()


# --- Tick ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	match state:
		State.WAITING:
			_tick_waiting()
		State.PLAYING:
			_tick_playing(delta)
		State.ROUND_OVER:
			_tick_round_over(delta)
	if chrome != null and stage != null and chrome.debug_visible():
		chrome.set_debug_lines(TeamshotSetup.debug_lines(self))


func _tick_waiting() -> void:
	if stage.input_hub.joined_count() > 0 and start_round():
		return
	if _keys.pressed_once(KEY_ESCAPE):
		_go_to_main_menu()


func _tick_playing(delta: float) -> void:
	for slot_v: int in _join_grace.keys():
		_join_grace[slot_v] = maxf(0.0, float(_join_grace.get(slot_v, 0.0)) - delta)
	rules.time += delta
	time_left = maxf(0.0, tune.round_time - rules.time)
	if time_left <= 0.0:
		_finish_round(rules.lives_left > 0)
		return
	_track_passes()
	_tick_spawns()
	_check_threats()
	if state != State.PLAYING:
		return
	_update_hud()


func _tick_round_over(delta: float) -> void:
	results_lock_left = maxf(0.0, results_lock_left - delta)
	if results_lock_left > 0.0:
		return
	var hub := stage.input_hub
	var step := _keys.axis_x(hub)
	if step != 0:
		results.move_selection(step)
	if hub.is_start_just_pressed() or _keys.any_play_pressed(hub):
		results.activate_selected()
		return
	if _keys.pressed_once(KEY_Q) or _keys.pressed_once(KEY_BACKSPACE) or _keys.pressed_once(KEY_ESCAPE):
		_go_to_main_menu()


# --- Passes, scoring and monster pacing ------------------------------------

## Connects each ball's clean-pass signal once. A pass is reported by the
## Ball only when it truly travelled from one teammate to another without
## coming to rest in between; a ball lying around is never a pass.
func _track_passes() -> void:
	for ball in stage.balls:
		if ball == null or not is_instance_valid(ball):
			continue
		var id := ball.get_instance_id()
		if _hooked_balls.has(id):
			continue
		_hooked_balls[id] = true
		if not ball.pass_made.is_connected(_on_ball_pass):
			ball.pass_made.connect(_on_ball_pass)


func _on_ball_pass(from_slot: int, to_slot: int, position: Vector2) -> void:
	if state != State.PLAYING:
		return
	if not rules.register_pass(from_slot, to_slot, tune.max_multiplier):
		return
	TeamshotFeedback.pass_feedback(stage, profile, picks, to_slot, position, rules.multiplier(tune.max_multiplier))


func _on_enemy_defeated(enemy: Enemy, slot: int, position: Vector2) -> void:
	if state != State.PLAYING:
		return
	var base := tune.base_score
	if enemy != null and enemy.spec != null and enemy.spec.score > 0:
		base = enemy.spec.score
	var result := rules.register_score(slot, base, tune.max_multiplier)
	TeamshotFeedback.defeat_feedback(stage, profile, hud, int(result.get("multiplier", 1)), int(result.get("points", 0)), position)
	_update_hud()


func _tick_spawns() -> void:
	if enemy_specs.is_empty() or rules.time < _next_spawn_at:
		return
	var progress := clampf(rules.time / maxf(tune.round_time, 1.0), 0.0, 1.0)
	_next_spawn_at = rules.time + maxf(lerpf(tune.spawn_interval_start, tune.spawn_interval_end, progress), 0.1)
	if stage.active_enemy_count() < tune.max_active_enemies:
		_spawn_enemy()


func _spawn_enemy() -> void:
	var arena := _current_arena()
	if arena == null or enemy_specs.is_empty() or stage.grid == null:
		return
	var spec := enemy_specs[rng.randi_range(0, enemy_specs.size() - 1)]
	var bonus := 0
	if tune.health_bonus_every > 0.0:
		bonus = mini(int(rules.time / tune.health_bonus_every), tune.max_health_bonus)
	var at := arena.enemy_spawn_for(rng.randi_range(0, maxi(arena.enemy_spawns.size(), 1) - 1))
	stage.spawn_enemy(spec, at, 1.0, 1.0, bonus)


# --- Shared lives and respawn ----------------------------------------------

func _check_threats() -> void:
	stage.resolve_stomps()
	if stage.grid == null:
		return
	TeamshotHazards.track_safe_spots(stage.grid, stage.players, _safe_spots)
	for slot: int in rules.order.duplicate():
		if state != State.PLAYING:
			return
		var player := stage.players.get(slot) as Player
		if player == null or not is_instance_valid(player) or not player.can_be_hurt():
			continue
		var hit := TeamshotHazards.find_hit(stage, player)
		if not hit.is_empty():
			_apply_threat_hit(slot, player, hit)


func _apply_threat_hit(slot: int, player: Player, hit: Dictionary) -> void:
	if player == null or not is_instance_valid(player):
		return
	var shot := hit.get("shot") as EnemyShot
	if shot != null:
		stage.remove_shot(shot)
	var source: Vector2 = hit.get("source", player.global_position)
	if player.try_absorb_hit():
		stage.feedback.player_hit(slot, player.global_position, true)
		player.start_invulnerability(profile.player.absorb_invulnerability_time)
		return
	rules.lose_life()
	stage.feedback.player_hit(slot, player.global_position, false)
	if rules.is_over():
		player.knockback_from(source)
		player.start_invulnerability(profile.player.hurt_invulnerability_time)
		player.set_downed()
		stage.feedback.player_downed(slot, player.global_position)
		_finish_round(false)
		return
	player.begin_respawn()
	var fallback := stage.arena_spec.player_spawn_for(slot) if stage.arena_spec != null else Vector2.INF
	_respawn_spots[player.get_instance_id()] = TeamshotHazards.respawn_position(player, player.global_position, fallback, stage.grid, _safe_spots)
	stage.schedule(profile.player.respawn_delay, _respawn_player.bind(player))
	_update_hud()


## Brings a respawning teammate back with a blast that clears monsters around
## the respawn point. Bound to the Player node so seat changes keep working.
func _respawn_player(player: Player) -> void:
	if state != State.PLAYING or player == null or not is_instance_valid(player) or not player.respawning:
		return
	var slot := player.slot
	var fallback := stage.arena_spec.player_spawn_for(slot) if stage.arena_spec != null else Vector2(512.0, 288.0)
	var id := player.get_instance_id()
	var position: Vector2 = _respawn_spots.get(id, fallback)
	_respawn_spots.erase(id)
	var radius := profile.player.respawn_blast_radius
	player.revive_at(position, profile.player.respawn_invulnerability_time)
	stage.blast_enemies(position, radius)
	stage.feedback.player_respawned(slot, position, radius)


# --- Seats -----------------------------------------------------------------

func _on_leave_requested(slot: int) -> void:
	if slot < 0:
		_go_to_main_menu()
		return
	if stage != null and stage.input_hub != null:
		stage.input_hub.leave_slot(slot)


func _on_player_joined(slot: int, _scheme: InputScheme) -> void:
	_join_grace[slot] = profile.round_tune.join_press_grace + profile.round_tune.join_press_grace_bonus
	var player := stage.players.get(slot) as Player
	_apply_skin(slot, player)
	if player != null and is_instance_valid(player):
		player.caught_ball.connect(_on_player_caught)
	if state == State.PLAYING and player != null and is_instance_valid(player):
		rules.add_slot(slot)
		var arena := _current_arena()
		player.reset_for_round(arena.player_spawn_for(slot) if arena != null else DEFAULT_VIEW_CENTER)
		player.start_invulnerability(profile.player.respawn_invulnerability_time)
	elif state == State.WAITING and player != null and is_instance_valid(player):
		player.frozen = true
	_sync_rules()


## Clean catch of a ball by a teammate (boomerang-chain rulesets cash the chain).
func _on_player_caught(slot: int, position: Vector2) -> void:
	TeamshotSetup.on_catch(self, slot, position)


func _on_player_left(slot: int, _scheme: InputScheme) -> void:
	_join_grace.erase(slot)
	rules.remove_slot(slot)
	_sync_rules()
	if state == State.PLAYING and stage.input_hub.joined_count() <= 0:
		_finish_round(false)


func _on_player_moved(from_slot: int, to_slot: int, _scheme: InputScheme) -> void:
	if _join_grace.has(from_slot):
		_join_grace[to_slot] = _join_grace[from_slot]
		_join_grace.erase(from_slot)
	rules.move_slot(from_slot, to_slot)
	picks.move_slot(from_slot, to_slot)
	_apply_skin(to_slot, stage.players.get(to_slot) as Player)
	if state == State.PLAYING:
		_update_hud()


func _apply_skin(slot: int, player: Player) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not picks.has_slot(slot):
		picks.reset_slot(slot)
	player.apply_skin(picks.character_index_of(slot), picks.color_of(slot))


func _on_pause_opened() -> void:
	stage.feedback.pause_opened()


func _on_restart_requested() -> void:
	start_round()


func _on_quit_requested() -> void:
	get_tree().quit()


func _go_to_main_menu() -> void:
	_go_to_scene(MAIN_MENU_SCENE)


func _go_to_scene(path: String) -> void:
	get_tree().paused = false
	if ResourceLoader.exists(path):
		PopStyle.change_scene(get_tree(), path)


func _on_profile_replaced(new_profile: TuningProfile) -> void:
	profile = new_profile
	profile.ensure_valid()
	tune = TeamshotSetup.find_tune(profile)
	stage.apply_profile(profile)
	chrome.apply_ui(profile.ui)
	hud.apply_ui(profile.ui, profile.feedback)
	results.apply_ui(profile.ui)
	if state == State.PLAYING:
		time_left = maxf(0.0, tune.round_time - rules.time)
		_update_hud()


# --- Helpers ---------------------------------------------------------------

func state_name() -> String:
	return str(State.keys()[state])


func _current_arena() -> ArenaSpec:
	return arenas[arena_index] if arena_index >= 0 and arena_index < arenas.size() else null


func _update_hud() -> void:
	if hud == null or state != State.PLAYING:
		return
	var members: Array[Dictionary] = []
	for slot in rules.order:
		var color := picks.color_of(slot) if picks.has_slot(slot) else profile.player.color_for_slot(slot)
		var character := picks.character_index_of(slot) if picks.has_slot(slot) else slot
		members.append({
			"slot": slot, "color": color, "character": character,
			"points": rules.contribution_of(slot), "passes": rules.passes_of(slot),
		})
	hud.update_stats(rules.score, time_left, tune.round_time, rules.lives_left, tune.shared_lives,
		rules.multiplier(tune.max_multiplier), rules.passes, members)
	TeamshotWeekly.update_hud(self)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
