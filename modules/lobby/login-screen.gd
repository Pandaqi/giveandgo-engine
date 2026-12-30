class_name LoginScreen
extends Node
## Shared login screen for every play mode: the main menu picks a mode, this
## scene lets up to max_players devices hot-join, pick a fighter + colour and
## ready up with JUMP (or start with ENTER). All ready hands the seats, picks
## and button setup to the chosen mode through LobbySession. ESC / Backspace
## returns to the main menu. There is no other login or lobby screen anywhere.

const MAIN_MENU_SCENE := "res://giveandgo-engine/modules/lobby/main-menu.tscn"
const UI_LAYER := 5
const MODES: Dictionary = {
	&"campaign": {
		"subtitle": "CAMPAIGN  ·  CO-OP BALL BOUNCING  ·  1–8 PLAYERS",
		"ready": "Everyone is ready — off to the campaign!",
		"scene": "res://giveandgo-engine/modules/campaign/campaign.tscn",
		"min_players": 1,
	},
	&"versus": {
		"subtitle": "VERSUS  ·  FREE-FOR-ALL DUEL  ·  2–8 PLAYERS",
		"ready": "Everyone is ready — FIGHT!",
		"scene": "res://giveandgo-engine/modules/lobby/versus/versus.tscn",
		"min_players": 2,
	},
	&"arcade": {
		"subtitle": "TARGET RUSH  ·  ARCADE SCORE ATTACK  ·  1–8 PLAYERS",
		"ready": "Everyone is ready — start the round!",
		"scene": "res://giveandgo-engine/modules/arcade/target-rush.tscn",
		"min_players": 1,
	},
	&"teamshot": {
		"subtitle": "TEAMSHOT  ·  CO-OP SCORE ATTACK  ·  1–8 PLAYERS",
		"ready": "Everyone is ready — Teamshot starts!",
		"scene": "res://giveandgo-engine/modules/lobby/teamshot/teamshot.tscn",
		"min_players": 1,
	},
}

## Optional overrides for tests: set before adding the node to the tree.
var custom_profile: TuningProfile
var custom_catalog: InputCatalog
var custom_mode: StringName = &""
## Tests turn this off so starting or backing out does not swap the scene.
var navigate_enabled: bool = true

var profile: TuningProfile
var catalog: InputCatalog
var hub: InputHub
var login: PlayerLogin
var join_grace_left: float = 0.0

var _mode: StringName = LobbySession.MODE_CAMPAIGN
var _keys := MenuKeys.new()
var _started: bool = false
var _dirty: bool = false


func _ready() -> void:
	_build()
	login.open(profile.ui, profile.player, hub, hub.assigned_slots())


func _build() -> void:
	profile = custom_profile if custom_profile != null else TuningStore.load_default()
	if profile == null:
		profile = TuningProfile.new()
	profile.ensure_valid()
	catalog = custom_catalog if custom_catalog != null else InputCatalog.load_default()
	_mode = custom_mode if custom_mode != &"" else LobbySession.chosen_mode()
	if _mode == &"" or not has_mode(_mode):
		_mode = default_mode()
	var config := config_for(_mode)
	hub = InputHub.new()
	hub.name = "InputHub"
	add_child(hub)
	hub.configure(catalog, profile.round_tune.max_players)
	hub.set_joining_enabled(true)
	hub.set_leaving_enabled(true)
	hub.player_joined.connect(_on_player_joined)
	hub.player_left.connect(_on_player_left)
	hub.player_moved.connect(_on_player_moved)
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "LoginLayer"
	ui_layer.layer = UI_LAYER
	add_child(ui_layer)
	var settings := GameSettings.load_settings()
	UiKit.text_scale = 1.25 if settings.large_text else 1.0
	PlayerPortrait.pattern_mode = settings.team_pattern
	hub.set_pad_swap(settings.pad_swap)
	login = PlayerLogin.new()
	login.name = "PlayerLogin"
	ui_layer.add_child(login)
	login.setup(profile.ui, profile.player)
	var mode_catalog := ModeCatalog.load_default()
	login.heading_text = mode_catalog.game_title
	if not mode_catalog.sticker_text.is_empty():
		login.sticker_text = mode_catalog.sticker_text
	login.subtitle_text = str(config.get("subtitle", ""))
	login.ready_text = str(config.get("ready", "Everyone is ready!"))
	login.min_players = int(config.get("min_players", 1))
	login.button_setup_changed.connect(func(value: int) -> void:
		hub.set_button_setup(value)
		refresh())


## Login config for a mode: the game's ModeCatalog entry wins, the built-in
## MODES table is the fallback (campaign, versus, arcade, teamshot).
## Mode the login screen opens with when no mode was chosen: the first entry of
## the game's mode catalog, or the reference game's Campaign when it is empty.
static func default_mode() -> StringName:
	var modes := ModeCatalog.load_default().mode_ids()
	if not modes.is_empty():
		return modes[0]
	return LobbySession.MODE_CAMPAIGN


static func config_for(mode_id: StringName) -> Dictionary:
	var mode_catalog := ModeCatalog.load_default()
	if not mode_catalog.modes.is_empty():
		var entry := ModeCatalog.find(mode_id)
		if entry != null and not entry.scene.is_empty():
			return entry.config()
		var ordered := mode_catalog.ordered_modes()
		return ordered[0].config() if not ordered.is_empty() else {}
	return MODES.get(mode_id, MODES[&"campaign"]) as Dictionary


static func has_mode(mode_id: StringName) -> bool:
	if not ModeCatalog.load_default().modes.is_empty():
		return ModeCatalog.find(mode_id) != null
	return MODES.has(mode_id)


func refresh() -> void:
	if login != null and hub != null:
		login.refresh(hub, hub.assigned_slots(), join_grace_left <= 0.0)


func _physics_process(delta: float) -> void:
	tick(delta)


## One tick of the login screen (public so tests can step it directly).
func tick(delta: float) -> void:
	if _started:
		return
	hub.poll()
	join_grace_left = maxf(0.0, join_grace_left - delta)
	if _keys.pressed_once(KEY_ESCAPE) or _keys.pressed_once(KEY_BACKSPACE):
		back_to_menu()
		return
	var can_ready := join_grace_left <= 0.0
	var result := login.poll(hub, can_ready, _keys)
	for slot_value: Variant in result.get("leave", []) as Array:
		hub.leave_slot(int(slot_value))
	if _dirty or bool(result.get("changed", false)):
		_dirty = false
		refresh()
	var count := hub.joined_count()
	if count >= login.min_players and (bool(result.get("start", false)) or hub.is_start_just_pressed()):
		start()


## Hands seats, picks and button setup to the chosen mode scene.
func start() -> bool:
	if _started or hub == null or hub.joined_count() < login.min_players:
		return false
	_started = true
	LobbySession.begin(_mode, hub, login.picks)
	_goto(str(config_for(_mode).get("scene", "")))
	return true


## ESC on the login screen: forget the chosen seats and go back to the menu.
func back_to_menu() -> void:
	if _started:
		return
	_started = true
	LobbySession.clear()
	_goto(MAIN_MENU_SCENE)


func mode() -> StringName:
	return _mode


func _goto(path: String) -> void:
	if navigate_enabled and not path.is_empty() and ResourceLoader.exists(path):
		PopStyle.change_scene(get_tree(), path)


func _on_player_joined(slot: int, _scheme: InputScheme) -> void:
	join_grace_left = profile.round_tune.join_start_grace
	login.handle_join(slot)
	_dirty = true


func _on_player_left(slot: int, _scheme: InputScheme) -> void:
	login.handle_leave(slot)
	_dirty = true


func _on_player_moved(from_slot: int, to_slot: int, _scheme: InputScheme) -> void:
	login.picks.move_slot(from_slot, to_slot)
	login.handle_leave(from_slot)
	_dirty = true
