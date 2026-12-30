class_name GameChrome
extends Node
## Shared UI chrome for every mode: the pause menu, the settings panel, debug
## overlay and live tuning panel on one CanvasLayer. Mode-specific UI lives in
## its own module. GameSettings are loaded here once and applied on change
## (audio, window mode, control hints); modes listen to `settings_changed` to
## re-read join policy and aim-assist settings. `apply_match_rules` is the one
## place that turns the settings + a mode's play state into live rules (seat
## locks, pause-menu Leave entries, aim helper, on-field feedback text).

signal pause_opened()
signal restart_requested()
signal secondary_requested()
signal title_requested()
signal quit_requested()
signal leave_requested(slot: int)
signal settings_changed(settings: GameSettings)
signal profile_replaced(profile: TuningProfile)

var layer: CanvasLayer
var pause: PauseMenu
var settings: GameSettings
var settings_panel: SettingsPanel
var debug: DebugOverlay
var tuning: TuningPanel
var _profile: TuningProfile


func setup(profile: TuningProfile, catalog: InputCatalog, secondary_label: String, debug_position: Vector2 = DebugOverlay.PANEL_POS) -> void:
	_profile = profile
	settings = GameSettings.load_settings()
	settings.apply_audio()
	settings.apply_display()
	apply_global_settings(settings)
	if profile != null and profile.ui != null:
		profile.ui.show_controls_hint = settings.show_controls_hint

	layer = CanvasLayer.new()
	layer.name = "ChromeLayer"
	layer.layer = 10
	add_child(layer)

	pause = PauseMenu.new()
	pause.name = "PauseMenu"
	layer.add_child(pause)
	pause.setup(profile.ui, catalog, secondary_label)
	pause.opened.connect(func() -> void: pause_opened.emit())
	pause.restart_requested.connect(func() -> void: restart_requested.emit())
	pause.secondary_requested.connect(func() -> void: secondary_requested.emit())
	pause.title_requested.connect(func() -> void: title_requested.emit())
	pause.leave_requested.connect(func(slot: int) -> void: leave_requested.emit(slot))
	pause.quit_requested.connect(func() -> void: quit_requested.emit())
	pause.settings_requested.connect(_open_settings)

	settings_panel = SettingsPanel.new()
	settings_panel.name = "SettingsPanel"
	layer.add_child(settings_panel)
	settings_panel.setup(profile.ui, settings)
	settings_panel.changed.connect(_on_settings_changed)
	settings_panel.closed.connect(_on_settings_closed)

	debug = DebugOverlay.new()
	debug.name = "DebugOverlay"
	layer.add_child(debug)
	debug.setup(catalog, profile.ui, debug_position)

	tuning = TuningPanel.new()
	tuning.name = "TuningPanel"
	layer.add_child(tuning)
	tuning.setup(profile, catalog)
	tuning.profile_replaced.connect(_on_panel_profile_replaced)


func apply_ui(ui: UiTune) -> void:
	if pause != null:
		pause.apply_ui(ui)
	if settings_panel != null:
		settings_panel.apply_ui(ui, settings)


## Opens the settings panel on top of the open pause menu.
func open_settings() -> void:
	if pause == null or settings_panel == null or settings == null:
		return
	pause.set_sub_open(true)
	settings_panel.open()


func set_pausable(value: bool) -> void:
	if pause != null:
		pause.set_pausable(value)


## Per-player "Leave as P#" entries in the pause menu (empty list: none).
func set_leave_slots(slots: Array) -> void:
	if pause != null:
		pause.set_leave_slots(slots)


## Settings that every screen shares: large text and colour-blind patterns.
func apply_global_settings(new_settings: GameSettings) -> void:
	UiKit.text_scale = 1.25 if new_settings != null and new_settings.large_text else 1.0
	PlayerPortrait.pattern_mode = clampi(new_settings.team_pattern, 0, 2) if new_settings != null else 0


## Applies the live match rules to `stage` for `playing` = a level/round is
## running. While playing, the Join / leave mid-game switch locks every seat
## change: no hot-join, no leaving, no unplug removal, no pause-menu Leave
## entries. `aim_assist` is the mode strength (-1 = profile default); the
## settings' master switch turns aim assist off everywhere. Screen shake and
## on-field feedback text follow the settings too.
func apply_match_rules(stage: GameStage, playing: bool, aim_assist: float = -1.0) -> void:
	if stage == null:
		return
	var open_seats := not playing or (settings != null and settings.allow_midgame_join)
	var hub := stage.input_hub
	if hub != null:
		hub.set_joining_enabled(open_seats)
		hub.set_leaving_enabled(open_seats)
		set_leave_slots(hub.assigned_slots() if open_seats else [])
	if settings != null and not settings.aim_assist_enabled:
		aim_assist = 0.0
	stage.aim_assist_override = aim_assist
	stage.set_shake_scale(settings.screen_shake if settings != null else 1.0)
	stage.set_flash_scale(settings.flash_intensity if settings != null else 1.0)
	stage.set_team_pattern(settings.team_pattern if settings != null else 0)
	stage.set_toggle_aim(settings.toggle_aim if settings != null else false)
	if hub != null:
		hub.set_pad_swap(settings.pad_swap if settings != null else false)
	if stage.feedback != null:
		stage.feedback.popups_enabled = settings.show_feedback_text if settings != null else true


## True while the debug overlay is on screen: modes check this before they
## build their debug text, so nothing is allocated while it is hidden.
func debug_visible() -> bool:
	return debug != null and debug.is_overlay_visible()


func set_debug_lines(lines: PackedStringArray) -> void:
	if debug_visible():
		debug.set_lines(lines)


func show_debug_overlay() -> void:
	debug.show_overlay()


func show_tuning_panel() -> void:
	tuning.show_panel()


func _open_settings() -> void:
	open_settings()


func _on_settings_closed() -> void:
	if pause != null:
		pause.set_sub_open(false)


## A setting changed on the panel: apply it live, save (the panel saves) and
## tell the modes. Control hints changing rebuilds the mode UI through the
## usual profile_replaced path.
func _on_settings_changed(new_settings: GameSettings) -> void:
	var hints_flipped := false
	if _profile != null and _profile.ui != null:
		hints_flipped = _profile.ui.show_controls_hint != new_settings.show_controls_hint
		_profile.ui.show_controls_hint = new_settings.show_controls_hint
	var text_flipped := UiKit.text_scale != (1.25 if new_settings.large_text else 1.0)
	apply_global_settings(new_settings)
	var rebuild := hints_flipped or text_flipped
	new_settings.apply_audio()
	new_settings.apply_display()
	if text_flipped and _profile != null and _profile.ui != null:
		settings_panel.apply_ui(_profile.ui, new_settings)
	settings_changed.emit(new_settings)
	if rebuild and _profile != null:
		profile_replaced.emit(_profile)


func _on_panel_profile_replaced(new_profile: TuningProfile) -> void:
	if pause != null:
		pause.apply_ui(new_profile.ui)
	profile_replaced.emit(new_profile)
