extends SceneTree
## Authors every data resource of the current game: the game's own authoring
## entry, found at res://tools/authoring/author-entry.gd or
## res://modules/<game>/authoring/author-entry.gd.
## The engine's reference data (input catalog, reference profile + presets,
## reference cast specs, Duel Court arena + theme) is only re-authored with the
## `--engine` user argument, so a game run never touches the engine submodule.
## Run it headless from the game project root:
##   ../engines/godot-v4.8.exe --headless --path . --script res://giveandgo-engine/tools/author-resources.gd
##   ../engines/godot-v4.8.exe --headless --path . --script res://giveandgo-engine/tools/author-resources.gd -- --engine

const EngineEntry := preload("res://giveandgo-engine/tools/authoring/author-entry.gd")
const GAME_ENTRY_PATHS: Array[String] = ["res://tools/authoring/author-entry.gd"]


func _initialize() -> void:
	var ok := true
	if OS.get_cmdline_user_args().has("--engine"):
		ok = EngineEntry.new().run()
	var game_entry: Variant = _find_game_entry()
	if game_entry != null:
		ok = bool(game_entry.call("run")) and ok
	quit(0 if ok else 1)


func _find_game_entry() -> Variant:
	for path in GAME_ENTRY_PATHS:
		var found: Variant = _load_entry(path)
		if found != null:
			return found
	var modules := DirAccess.open("res://modules")
	if modules == null:
		return null
	for folder in modules.get_directories():
		var found: Variant = _load_entry("res://modules/%s/authoring/author-entry.gd" % folder)
		if found != null:
			return found
	return null


func _load_entry(path: String) -> Variant:
	if not ResourceLoader.exists(path):
		return null
	var script := load(path) as GDScript
	if script == null:
		return null
	return script.new()
