class_name MygameDirector
extends Node
## Thin mode skeleton for a new Give & Go game. It shows the director pattern
## on the shared framework: build the stage and chrome, restore the seats from
## the shared login screen, play on the authored arena and finish on a results
## panel. Replace the 60 second "kick the ball for points" loop with your own
## rules; the plumbing stays.

enum State { WAITING, PLAYING, ROUND_OVER }

const MAIN_MENU_SCENE := "res://giveandgo-engine/modules/lobby/main-menu.tscn"
const ARENA_PATH := "res://modules/mygame/data/arena.tres"
const BALL_PATH := "res://giveandgo-engine/modules/balls/specs/match-ball.tres"
const ROUND_TIME := 60.0
const KICK_POINTS := 10

var profile: TuningProfile
var catalog: InputCatalog
var stage: GameStage
var chrome: GameChrome
var results: ResultsPanel
var picks := PlayerPicks.new()
var state: State = State.WAITING
var time_left: float = ROUND_TIME
var score: int = 0
var results_lock_left: float = 0.0


func _ready() -> void:
	profile = TuningStore.load_default()
	profile.ensure_valid()
	catalog = InputCatalog.load_default()
	stage = GameStage.new()
	stage.name = "Stage"
	add_child(stage)
	stage.setup(profile, catalog)
	stage.player_joined.connect(_on_player_joined)
	chrome = GameChrome.new()
	chrome.name = "Chrome"
	add_child(chrome)
	chrome.setup(profile, catalog, "")
	chrome.restart_requested.connect(start_round)
	chrome.title_requested.connect(_go_to_menu)
	chrome.quit_requested.connect(func() -> void: get_tree().quit())
	chrome.profile_replaced.connect(_on_profile_replaced)
	chrome.settings_changed.connect(func(_settings: GameSettings) -> void: _sync_rules())
	var layer := CanvasLayer.new()
	layer.name = "GameLayer"
	layer.layer = 5
	add_child(layer)
	results = ResultsPanel.new()
	results.name = "Results"
	layer.add_child(results)
	results.setup(profile.ui)
	results.action_selected.connect(_on_results_action)
	LobbySession.apply_to(stage.input_hub, picks)
	if stage.input_hub.joined_count() > 0:
		start_round()
	else:
		_show_arena()
		chrome.set_pausable(false)
		_sync_rules()


## Loads the authored arena and puts the shared ball into play.
func _show_arena() -> void:
	var arena: ArenaSpec = null
	if ResourceLoader.exists(ARENA_PATH):
		arena = load(ARENA_PATH) as ArenaSpec
	if arena == null:
		push_error("mygame: arena missing at %s (run tools/author-resources.gd)" % ARENA_PATH)
		return
	stage.set_arena(arena)
	var loadout: Array[BallSpec] = []
	if ResourceLoader.exists(BALL_PATH):
		var ball := load(BALL_PATH) as BallSpec
		if ball != null:
			loadout.append(ball)
	stage.reset_balls_to_loadout(loadout)


func start_round() -> bool:
	if stage.input_hub.joined_count() <= 0:
		return false
	_show_arena()
	state = State.PLAYING
	time_left = ROUND_TIME
	score = 0
	results_lock_left = 0.0
	results.hide_panel()
	var arena := stage.arena_spec
	var spawns: Array[Vector2] = arena.player_spawns if arena != null else []
	stage.reset_players_for_run(spawns, 0.0)
	chrome.set_pausable(true)
	_sync_rules()
	return true


func _physics_process(delta: float) -> void:
	match state:
		State.WAITING:
			if stage.input_hub.joined_count() > 0:
				start_round()
			elif Input.is_key_pressed(KEY_ESCAPE):
				_go_to_menu()
		State.PLAYING:
			time_left = maxf(0.0, time_left - delta)
			if time_left <= 0.0:
				_finish_round()
		State.ROUND_OVER:
			results_lock_left = maxf(0.0, results_lock_left - delta)
			if results_lock_left <= 0.0 and stage.input_hub.is_start_just_pressed():
				results.activate_selected()


func _on_player_joined(slot: int, _scheme: InputScheme) -> void:
	var player := stage.players.get(slot) as Player
	if player == null or not is_instance_valid(player):
		return
	if not picks.has_slot(slot):
		picks.reset_slot(slot)
	player.apply_skin(picks.character_index_of(slot), picks.color_of(slot))
	player.kicked_ball.connect(_on_kicked_ball)


func _on_kicked_ball(_slot: int, _position: Vector2) -> void:
	if state == State.PLAYING:
		score += KICK_POINTS


func _finish_round() -> void:
	state = State.ROUND_OVER
	stage.clear_pending()
	chrome.set_pausable(true)
	var actions: Array[Dictionary] = [
		{"id": &"again", "label": "PLAY AGAIN"},
		{"id": &"menu", "label": "MAIN MENU"},
	]
	results.open(true, "TIME'S UP!", "MYGAME", PackedStringArray(["Score  %d" % score]),
		"Q: main menu", profile.ui.accent, profile.ui.good, actions, [], &"again")
	results_lock_left = profile.feedback.results_lock_time
	_sync_rules()


func _on_results_action(id: StringName) -> void:
	if state != State.ROUND_OVER or results_lock_left > 0.0:
		return
	if id == &"again":
		start_round()
	elif id == &"menu":
		_go_to_menu()


func _on_profile_replaced(new_profile: TuningProfile) -> void:
	profile = new_profile
	profile.ensure_valid()
	stage.apply_profile(profile)
	chrome.apply_ui(profile.ui)
	results.apply_ui(profile.ui)
	_sync_rules()


func _sync_rules() -> void:
	if chrome != null and stage != null:
		chrome.apply_match_rules(stage, state == State.PLAYING, -1.0)


func _go_to_menu() -> void:
	LobbySession.clear()
	get_tree().paused = false
	if ResourceLoader.exists(MAIN_MENU_SCENE):
		PopStyle.change_scene(get_tree(), MAIN_MENU_SCENE)
