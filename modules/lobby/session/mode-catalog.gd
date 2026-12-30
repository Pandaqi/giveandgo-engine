class_name ModeCatalog
extends Resource
## Data-driven list of play modes for one game: the main menu and the shared
## login screen read it, so a new mode is one entry, not new menu code. A game
## points at its own catalog in project.godot:
##   [giveandgo]
##   mode_catalog="res://modules/<game>/data/modes.tres"
## Without the setting the shared default res://modules/lobby/session/data/modes.tres
## (the Kickback! catalog) is used.

const SETTING := "giveandgo/mode_catalog"
const DEFAULT_PATH := "res://modules/lobby/session/data/modes.tres"

@export var game_title: String = "KICKBACK!"
@export var game_subtitle: String = "LOCAL MULTIPLAYER  ·  BALL BOUNCING ACTION"
@export var sticker_text: String = "LOCAL MAYHEM!"
@export var modes: Array[ModeDef] = []

static var _cache: Dictionary = {}


## Path of the current game's catalog (project setting, else the default).
static func catalog_path() -> String:
	var configured := str(ProjectSettings.get_setting(SETTING, ""))
	if not configured.is_empty():
		return configured
	return DEFAULT_PATH


static func reset_cache() -> void:
	_cache.clear()


## The game's mode catalog, cached per path.
static func load_default(force_reload: bool = false) -> ModeCatalog:
	var path := catalog_path()
	if force_reload:
		_cache.clear()
	if _cache.has(path):
		return _cache[path] as ModeCatalog
	var loaded: ModeCatalog = null
	if ResourceLoader.exists(path):
		loaded = load(path) as ModeCatalog
	if loaded == null:
		loaded = ModeCatalog.new()
	_cache[path] = loaded
	return loaded


## The mode entry with `mode_id` in the current game's catalog, or null.
static func find(mode_id: StringName) -> ModeDef:
	for def in load_default().modes:
		if def != null and def.id == mode_id:
			return def
	return null


## Every catalog entry, lowest `order` first (ties keep authoring order).
func ordered_modes() -> Array[ModeDef]:
	var out: Array[ModeDef] = []
	for def in modes:
		if def != null:
			out.append(def)
	out.sort_custom(func(a: ModeDef, b: ModeDef) -> bool: return a.order < b.order)
	return out


func mode_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for def in ordered_modes():
		ids.append(def.id)
	return ids


func has_mode(mode_id: StringName) -> bool:
	for def in modes:
		if def != null and def.id == mode_id:
			return true
	return false
