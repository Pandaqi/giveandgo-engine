class_name ModeCatalog
extends Resource
## Data-driven list of play modes for one game: the main menu and the shared
## login screen read it, so a new mode is one entry, not new menu code. A game
## points at its own catalog in project.godot:
##   [giveandgo]
##   mode_catalog="res://giveandgo-engine/modules/<game>/data/modes.tres"
## Without the setting the shared default res://giveandgo-engine/modules/lobby/session/data/modes.tres
## (the Kickback! catalog) is used.

const SETTING := "giveandgo/mode_catalog"
const DEFAULT_PATH := "res://giveandgo-engine/modules/lobby/session/data/modes.tres"

@export var game_title: String = ""
@export var game_subtitle: String = "LOCAL MULTIPLAYER  ·  BALL BOUNCING ACTION"
@export var sticker_text: String = "LOCAL MAYHEM!"
@export var modes: Array[ModeDef] = []
## Optional extra main-menu screen (for example Foodball's recipe book).
## Empty hides the menu row; a scene path shows it after the play modes.
@export var book_title: String = "RECIPE BOOK"
@export var book_note: String = "Recipes, dishes and flavours"
@export var book_scene: String = ""

static var _cache: Dictionary = {}


## Path of the current game's catalog (project setting, or empty when unset).
static func catalog_path() -> String:
	return str(ProjectSettings.get_setting(SETTING, ""))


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
	if not path.is_empty() and ResourceLoader.exists(path):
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
