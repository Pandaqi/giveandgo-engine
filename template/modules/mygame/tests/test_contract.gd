extends TestKit
## Contract tests for a new Give & Go game: the project settings, the shared
## framework folders, the authored mode catalog, the Teamshot ruleset stub
## (which really runs the shared Teamshot mode by data), the arena gates and
## the marketing plan placeholders. They are discovered by the shared test
## runner automatically (folder modules/<game>/tests/). Replace the module id
## `mygame` with your own when you rename the skeleton.

const MAIN_MENU := "res://giveandgo-engine/modules/lobby/main-menu.tscn"
const MARKETING_PLAN := "res://tools/dev/marketing-plan.json"
const MARKETING_DOC := "res://docs/marketing-plan.md"
const FRAMEWORK_CONFIG := "res://tools/framework.json"
const SHARED_FOLDERS: Array[String] = [
	"res://core", "res://modules/lobby", "res://modules/stage", "res://modules/arenas",
	"res://modules/balls", "res://modules/players", "res://modules/enemies",
]


func test_project_settings_and_shared_framework() -> void:
	assert_eq(str(ProjectSettings.get_setting("application/run/main_scene", "")), MAIN_MENU,
		"the shared main menu is the project's main scene")
	assert_true(ResourceLoader.exists(MAIN_MENU))
	for folder in SHARED_FOLDERS:
		assert_true(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)),
			"engine submodule folder exists (checkout with git submodule update): %s" % folder)
	var catalog_path := str(ProjectSettings.get_setting("giveandgo/mode_catalog", ""))
	assert_true(not catalog_path.is_empty() and ResourceLoader.exists(catalog_path),
		"giveandgo/mode_catalog points at the game's mode catalog (run author-resources): %s" % catalog_path)
	var profile_path := str(ProjectSettings.get_setting("giveandgo/default_profile", ""))
	assert_true(not profile_path.is_empty() and ResourceLoader.exists(profile_path),
		"giveandgo/default_profile points at the game's default tuning profile: %s" % profile_path)
	if ResourceLoader.exists(profile_path):
		assert_eq(TuningStore.default_profile_path(), profile_path, "TuningStore uses the game's default profile")
		var profile := TuningStore.load_default()
		assert_true(profile != null, "the game's default tuning profile loads")


func test_mode_catalog_entries_resolve() -> void:
	var catalog := ModeCatalog.load_default(true)
	assert_true(catalog != null)
	assert_true(not catalog.game_title.is_empty(), "the catalog names the game")
	var modes := catalog.ordered_modes()
	assert_true(modes.size() >= 2, "the catalog lists the game mode and Teamshot by data")
	for def in modes:
		assert_true(ResourceLoader.exists(def.scene), "mode scene exists: %s" % def.scene)
		assert_true(def.min_players >= 1, "mode %s needs at least one player" % def.id)
		assert_true(not def.label().is_empty(), "mode %s has a menu label" % def.id)
		if not def.ruleset_path.is_empty():
			assert_true(ResourceLoader.exists(def.ruleset_path), "mode ruleset exists: %s" % def.ruleset_path)
	assert_true(catalog.has_mode(&"mygame"), "the game mode is in the catalog")
	assert_true(catalog.has_mode(&"mygame-teamshot"), "the Teamshot row is in the catalog")
	assert_true(LoginScreen.config_for(&"mygame-teamshot").get("scene") == "res://giveandgo-engine/modules/lobby/teamshot/teamshot.tscn",
		"the login screen reads the catalog entry for Teamshot")


func test_teamshot_ruleset_stub_loads_and_runs_by_data() -> void:
	var def := ModeCatalog.find(&"mygame-teamshot")
	assert_true(def != null, "the Teamshot catalog entry exists")
	if def == null:
		return
	var ruleset := load(def.ruleset_path) as TeamshotRuleset
	assert_true(ruleset != null, "the Teamshot ruleset stub loads")
	if ruleset == null:
		return
	assert_eq(ruleset.id, &"mygame")
	assert_true(not ruleset.arena_paths.is_empty(), "the ruleset names at least one arena")
	for path in ruleset.arena_paths:
		assert_true(ResourceLoader.exists(path), "arena exists: %s" % path)
	for path in ruleset.ball_spec_paths:
		assert_true(ResourceLoader.exists(path), "ball exists: %s" % path)
	assert_true(not ruleset.ball_spec_paths.is_empty())
	assert_true(not ruleset.enemy_spec_paths.is_empty(), "the ruleset names its monsters")
	for path in ruleset.enemy_spec_paths:
		assert_true(ResourceLoader.exists(path), "enemy exists: %s" % path)
	var arena := load(ruleset.arena_paths[0]) as ArenaSpec
	assert_true(arena != null and arena.theme != null, "the game arena loads and has a shared theme")
	if arena != null:
		var gates := load("res://giveandgo-engine/tools/authoring/arena-gates.gd")
		var issues: PackedStringArray = gates.problems(arena, true, true, false, 2)
		assert_true(issues.is_empty(), "the game arena passes the shared arena gates: %s" % str(issues))
	# Teamshot runs the game's ruleset purely by data: no Teamshot code needed.
	LobbySession.clear()
	LobbySession.set_rule_selection(def.ruleset_path)
	var director := TeamshotDirector.new()
	track(director)
	assert_eq(director.ruleset.id, &"mygame", "Teamshot loads the game's ruleset chosen by the lobby session")
	assert_eq(director.arenas.size(), ruleset.arena_paths.size(), "Teamshot loads the game's arenas")
	assert_eq(director.ball_specs.size(), ruleset.ball_spec_paths.size(), "Teamshot loads the game's balls")
	assert_eq(director.enemy_specs.size(), ruleset.enemy_spec_paths.size(), "Teamshot loads the game's monsters")
	assert_eq(director.state_name(), "WAITING", "Teamshot waits for a player on a direct launch")
	var hub := director.stage.input_hub
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_true(director.start_round(), "a Teamshot round starts on the game arena")
	assert_eq(director.state_name(), "PLAYING")
	assert_eq(director.stage.balls.size(), 1, "Teamshot spawns its shared ball")
	LobbySession.clear()


func test_game_module_structure_and_marketing_plan() -> void:
	for path in ["res://modules/mygame/mygame.tscn", "res://modules/mygame/mygame-director.gd",
			"res://modules/mygame/authoring/author-entry.gd", "res://giveandgo-engine/tools/lint-structure.py",
			"res://giveandgo-engine/tools/check-warnings.py", "res://docs/new-game.md"]:
		assert_true(FileAccess.file_exists(path), "project file exists: %s" % path)
	var config := _read_json(FRAMEWORK_CONFIG)
	assert_true(not config.is_empty(), "tools/framework.json is valid JSON")
	var modules: Variant = config.get("modules", {})
	assert_true(modules is Dictionary, "tools/framework.json has a modules object")
	if modules is Dictionary:
		var module_map: Dictionary = modules
		assert_true(module_map.has("mygame"), "tools/framework.json declares the mygame module for the lint")
		if module_map.has("mygame"):
			assert_true(module_map.get("mygame") is Array, "the mygame module lists the modules it may use")
	assert_true(FileAccess.file_exists(MARKETING_DOC), "docs/marketing-plan.md is in place (copy the template stub)")
	var plan := _read_json(MARKETING_PLAN)
	assert_true(not plan.is_empty(), "tools/dev/marketing-plan.json is valid JSON (copy the template stub)")
	for key in ["title", "output", "shots", "store"]:
		assert_true(plan.has(key), "the marketing plan has '%s'" % key)
	var shots: Variant = plan.get("shots", [])
	assert_true(shots is Array and not (shots as Array).is_empty(), "the marketing plan lists at least one shot")
	var store_value: Variant = plan.get("store", {})
	assert_true(store_value is Dictionary, "the marketing plan has a store block")
	if store_value is Dictionary:
		var store: Dictionary = store_value
		for key in ["app_name", "short_description", "long_description"]:
			assert_true(store.has(key), "the store block has '%s'" % key)


func _read_json(path: String) -> Dictionary:
	var empty: Dictionary = {}
	if not FileAccess.file_exists(path):
		return empty
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return empty
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not (data is Dictionary):
		return empty
	var result: Dictionary = data
	return result
