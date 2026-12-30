class_name LobbySession
extends RefCounted
## Hand-off between the main menu, the shared login screen and a mode scene.
## The main menu picks a mode, the login screen lets every player pick a
## fighter + colour and ready up, then stores the seats, picks and button
## setup here. The chosen mode scene restores them into its own stage without
## showing another login or lobby screen.
## Pure static data: no nodes, so tests and the capture driver can preset a
## session directly.

const MODE_CAMPAIGN := &"campaign"
const MODE_VERSUS := &"versus"
const MODE_ARCADE := &"arcade"
const MODE_TEAMSHOT := &"teamshot"

static var _chosen_mode: StringName = MODE_CAMPAIGN
static var _has_session: bool = false
static var _mode: StringName = MODE_CAMPAIGN
static var _schemes: Array[Dictionary] = []
static var _picks: Dictionary = {}
static var _button_setup: int = 2
static var _max_players: int = 4
static var _ruleset_path: String = ""
static var _weekly: bool = false


## Main menu: remembers which mode the login screen is preparing for, plus
## the mode's Teamshot ruleset path and weekly flag from the game's catalog.
static func choose_mode(mode_id: StringName) -> void:
	_chosen_mode = mode_id
	var entry := ModeCatalog.find(mode_id)
	_ruleset_path = entry.ruleset_path if entry != null else ""
	_weekly = entry.weekly if entry != null else false


static func chosen_mode() -> StringName:
	return _chosen_mode


## Teamshot ruleset path picked by the chosen mode entry (empty = default).
static func ruleset_path() -> String:
	return _ruleset_path


## True when the chosen mode is the seeded Teamshot of the week.
static func is_weekly() -> bool:
	return _weekly


## Test/capture hook: presets the ruleset path and weekly flag directly.
static func set_rule_selection(path: String, weekly: bool = false) -> void:
	_ruleset_path = path
	_weekly = weekly


## Login screen finished: snapshot every claimed seat and pick for the mode.
static func begin(mode_id: StringName, hub: InputHub, picks: PlayerPicks) -> void:
	_mode = mode_id
	choose_mode(mode_id)
	_button_setup = hub.button_setup() if hub != null else 2
	_max_players = hub.max_players() if hub != null else 4
	_schemes = hub.export_schemes() if hub != null else []
	_picks = picks.snapshot() if picks != null else {}
	# Only seats that actually joined keep their pick.
	var joined: Dictionary = {}
	for entry in _schemes:
		var slot := int(entry.get("slot", -1))
		if _picks.has(slot):
			joined[slot] = _picks[slot]
	_picks = joined
	_has_session = true


static func has_session() -> bool:
	return _has_session


static func mode() -> StringName:
	return _mode


static func scheme_count() -> int:
	return _schemes.size()


## Restores the saved seats, button setup and picks into a freshly set up
## InputHub and PlayerPicks table, then consumes the hand-off so a stale
## session can never leak into a later direct launch. Returns true when a
## session was applied.
static func apply_to(hub: InputHub, picks_out: PlayerPicks = null) -> bool:
	if not _has_session or hub == null:
		return false
	if hub.button_setup() != _button_setup:
		hub.set_button_setup(_button_setup)
	hub.set_max_players(_max_players)
	hub.restore_schemes(_schemes)
	if picks_out != null:
		picks_out.restore(_picks)
	clear()
	return true


## Forgets the saved session (back to the main menu / fresh login): also
## resets the chosen mode, so a stale ruleset or weekly flag never leaks into
## a later direct launch.
static func clear() -> void:
	_has_session = false
	_schemes.clear()
	_picks.clear()
	_chosen_mode = MODE_CAMPAIGN
	_mode = MODE_CAMPAIGN
	_ruleset_path = ""
	_weekly = false
