class_name GameSettings
extends Resource
## Player-facing game settings, saved to user://settings.cfg. Loaded by each
## mode's GameChrome and edited on the settings screen (Pause > Settings).
## Defaults are the intended out-of-the-box experience:
## - mid-game joining is OFF (seats lock while a level or round is playing),
## - aim assist is ON (the difficulty mode still sets how strong it is),
## - master volume 80%, screen shake 100%, windowed, control hints shown,
## - short feedback text (PASS!, STOMP!, ...) and the FLOW meter are ON.

const PATH := "user://settings.cfg"
const SECTION := "settings"

## When off, seats lock while a level or round runs: new devices cannot claim
## a seat, players cannot leave in play and an unplugged gamepad keeps its seat.
@export var allow_midgame_join: bool = false
## Master switch for the aim helper; the strength comes from the mode.
@export var aim_assist_enabled: bool = true
## Master bus volume, 0..1.
@export_range(0.0, 1.0, 0.1) var master_volume: float = 0.8
## Camera shake strength multiplier, 0..1.5 (1 = normal, 0 = no shake).
@export_range(0.0, 1.5, 0.1) var screen_shake: float = 1.0
@export var fullscreen: bool = false
## Show the key hint rows on the HUD, login screen and lobby screens.
@export var show_controls_hint: bool = true
## Show the short one-word callouts on the play field (PASS!, STOMP!, ...).
@export var show_feedback_text: bool = true
## Show the FLOW meter, its callouts and its rewards in the campaign.
@export var flow_enabled: bool = true


## Loads user://settings.cfg, or fresh defaults when it does not exist yet.
static func load_settings() -> GameSettings:
	return load_from(PATH)


## Loads settings from any path (tests use a temp file).
static func load_from(path: String) -> GameSettings:
	var settings := GameSettings.new()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return settings
	settings.allow_midgame_join = bool(cfg.get_value(SECTION, "allow_midgame_join", settings.allow_midgame_join))
	settings.aim_assist_enabled = bool(cfg.get_value(SECTION, "aim_assist_enabled", settings.aim_assist_enabled))
	settings.master_volume = clampf(float(cfg.get_value(SECTION, "master_volume", settings.master_volume)), 0.0, 1.0)
	settings.screen_shake = clampf(float(cfg.get_value(SECTION, "screen_shake", settings.screen_shake)), 0.0, 1.5)
	settings.fullscreen = bool(cfg.get_value(SECTION, "fullscreen", settings.fullscreen))
	settings.show_controls_hint = bool(cfg.get_value(SECTION, "show_controls_hint", settings.show_controls_hint))
	settings.show_feedback_text = bool(cfg.get_value(SECTION, "show_feedback_text", settings.show_feedback_text))
	settings.flow_enabled = bool(cfg.get_value(SECTION, "flow_enabled", settings.flow_enabled))
	return settings


func save() -> bool:
	return save_to(PATH)


func save_to(path: String) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "allow_midgame_join", allow_midgame_join)
	cfg.set_value(SECTION, "aim_assist_enabled", aim_assist_enabled)
	cfg.set_value(SECTION, "master_volume", master_volume)
	cfg.set_value(SECTION, "screen_shake", screen_shake)
	cfg.set_value(SECTION, "fullscreen", fullscreen)
	cfg.set_value(SECTION, "show_controls_hint", show_controls_hint)
	cfg.set_value(SECTION, "show_feedback_text", show_feedback_text)
	cfg.set_value(SECTION, "flow_enabled", flow_enabled)
	return cfg.save(path) == OK


## Applies the volume to the Master audio bus.
func apply_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, master_volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(master_volume, 0.001, 1.0)))


## Applies the window mode (skipped when running headless, e.g. tests).
func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
