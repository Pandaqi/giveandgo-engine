class_name TeamshotSetup
extends RefCounted
## Builds the data and node tree of a TeamshotDirector. Kept apart so the
## director stays a readable round loop.

const DEFAULT_RULESET_PATH := "res://modules/lobby/teamshot/data/kickback.tres"
const UI_LAYER := 5


## Loads profile, tune, ruleset and the arena / ball / monster lists (test
## overrides win; otherwise the ruleset paths are loaded).
static func load_data(director: TeamshotDirector) -> void:
	director.profile = director.custom_profile if director.custom_profile != null else TuningStore.load_default()
	if director.profile == null:
		director.profile = TuningProfile.new()
	director.profile.ensure_valid()
	director.tune = find_tune(director.profile)
	director.catalog = director.custom_catalog if director.custom_catalog != null else InputCatalog.load_default()
	var ruleset := director.custom_ruleset
	if ruleset == null and ResourceLoader.exists(DEFAULT_RULESET_PATH):
		ruleset = load(DEFAULT_RULESET_PATH) as TeamshotRuleset
	director.ruleset = ruleset if ruleset != null else TeamshotRuleset.new()
	director.arenas = director.custom_arenas.duplicate()
	if director.arenas.is_empty():
		for path in director.ruleset.arena_paths:
			if ResourceLoader.exists(path):
				director.arenas.append(load(path) as ArenaSpec)
	director.ball_specs = director.custom_ball_specs.duplicate()
	if director.ball_specs.is_empty():
		for path in director.ruleset.ball_spec_paths:
			if ResourceLoader.exists(path):
				director.ball_specs.append(load(path) as BallSpec)
	if director.ball_specs.is_empty():
		director.ball_specs.append(BallSpec.new())
	director.enemy_specs = director.custom_enemy_specs.duplicate()
	if director.enemy_specs.is_empty():
		for path in director.ruleset.enemy_spec_paths:
			if ResourceLoader.exists(path):
				director.enemy_specs.append(load(path) as EnemySpec)
	var seed_value := director.profile.round_tune.random_seed
	if seed_value != 0:
		director.rng.seed = seed_value
	else:
		director.rng.randomize()


## Finds the TeamshotTune section of a profile, or appends a fresh one.
static func find_tune(tuning: TuningProfile) -> TeamshotTune:
	for section in tuning.get_sections():
		if section is TeamshotTune:
			return section as TeamshotTune
	var created := TeamshotTune.new()
	tuning.extra_sections.append(created)
	return created


## Builds the stage, game chrome, team HUD and results panel and wires them
## to the director's handlers.
static func build_tree(director: TeamshotDirector) -> void:
	var stage := GameStage.new()
	stage.name = "Stage"
	director.add_child(stage)
	stage.setup(director.profile, director.catalog)
	stage.enemy_defeated.connect(director._on_enemy_defeated)
	stage.player_joined.connect(director._on_player_joined)
	stage.player_left.connect(director._on_player_left)
	stage.player_moved.connect(director._on_player_moved)
	director.stage = stage

	var chrome := GameChrome.new()
	chrome.name = "Chrome"
	director.add_child(chrome)
	chrome.setup(director.profile, director.catalog, "")
	chrome.pause_opened.connect(director._on_pause_opened)
	chrome.restart_requested.connect(director._on_restart_requested)
	chrome.title_requested.connect(director._go_to_main_menu)
	chrome.quit_requested.connect(director._on_quit_requested)
	chrome.profile_replaced.connect(director._on_profile_replaced)
	chrome.settings_changed.connect(director._on_settings_changed)
	chrome.leave_requested.connect(director._on_leave_requested)
	director.chrome = chrome

	var ui_layer := CanvasLayer.new()
	ui_layer.name = "TeamshotLayer"
	ui_layer.layer = UI_LAYER
	director.add_child(ui_layer)
	var hud := TeamshotHud.new()
	hud.name = "TeamshotHud"
	ui_layer.add_child(hud)
	hud.setup(director.profile.ui, director.profile.feedback)
	stage.feedback.popup_sink = Callable(hud, "show_popup")
	director.hud = hud
	var results := ResultsPanel.new()
	results.name = "TeamshotResults"
	ui_layer.add_child(results)
	results.setup(director.profile.ui)
	results.action_selected.connect(director._on_results_action)
	director.results = results


## Debug overlay lines: team state, tune values and the stage readout.
static func debug_lines(director: TeamshotDirector) -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append("TEAMSHOT %s  time %.1f  score %d  chain x%d  lives %d  passes %d  enemies %d" % [
		director.state_name(), director.time_left, director.rules.score,
		director.rules.multiplier(director.tune.max_multiplier), director.rules.lives_left,
		director.rules.passes, director.stage.active_enemy_count(),
	])
	if director.stage.has_arena():
		lines.append_array(director.stage.debug_lines())
	return lines
