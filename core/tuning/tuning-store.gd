class_name TuningStore
extends RefCounted
## Loads, saves and lists tuning presets. Presets are plain Resource files that
## can be edited in the inspector, copied, and swapped while the game runs.

const DEFAULT_PROFILE_PATH := "res://giveandgo-engine/core/tuning/data/default.tres"
## A game overrides the default profile in project.godot: [giveandgo]
## default_profile="res://giveandgo-engine/modules/<game>/data/<game>-default.tres"
const DEFAULT_PROFILE_SETTING := "giveandgo/default_profile"
const USER_PRESET_DIR := "user://tuning-presets"
const SHIPPED_PRESET_DIR := "res://giveandgo-engine/core/tuning/data/presets"


## Path of the profile the game ships as its default (project setting, else
## the bundled reference profile).
static func default_profile_path() -> String:
	var configured := str(ProjectSettings.get_setting(DEFAULT_PROFILE_SETTING, ""))
	if not configured.is_empty() and ResourceLoader.exists(configured):
		return configured
	return DEFAULT_PROFILE_PATH


static func load_default() -> TuningProfile:
	return load_profile(default_profile_path())


## Loads a profile from disk and returns a fresh, editable copy.
static func load_profile(path: String) -> TuningProfile:
	if not ResourceLoader.exists(path):
		push_warning("TuningStore: profile not found at %s, using script defaults." % path)
		var fallback := TuningProfile.new()
		fallback.ensure_valid()
		return fallback
	var resource: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var profile := resource as TuningProfile
	if profile == null:
		push_warning("TuningStore: %s is not a TuningProfile, using script defaults." % path)
		var fallback := TuningProfile.new()
		fallback.ensure_valid()
		return fallback
	var copy := profile.duplicate(true) as TuningProfile
	copy.ensure_valid()
	return copy


## Saves a copy of the profile to the user preset folder. Returns the saved path,
## or an empty string when saving failed.
static func save_preset(profile: TuningProfile, preset_name: String) -> String:
	var safe_name := sanitize_name(preset_name)
	if safe_name.is_empty():
		return ""
	var dir_error := DirAccess.make_dir_recursive_absolute(USER_PRESET_DIR)
	if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
		push_warning("TuningStore: could not create preset folder (%s)." % error_string(dir_error))
		return ""
	var copy := profile.duplicate(true) as TuningProfile
	copy.ensure_valid()
	var path := "%s/%s.tres" % [USER_PRESET_DIR, safe_name]
	var save_error := ResourceSaver.save(copy, path)
	if save_error != OK:
		push_warning("TuningStore: could not save %s (%s)." % [path, error_string(save_error)])
		return ""
	return path


## Returns full paths of every preset file: user presets first, then shipped ones.
static func list_preset_paths() -> Array[String]:
	var paths: Array[String] = []
	_append_tres_files(USER_PRESET_DIR, paths)
	_append_tres_files(SHIPPED_PRESET_DIR, paths)
	return paths


static func preset_label(path: String) -> String:
	return path.get_file().get_basename().replace("-", " ").capitalize()


static func sanitize_name(raw_name: String) -> String:
	var result := ""
	var lowered := raw_name.strip_edges().to_lower()
	for index in lowered.length():
		var character := lowered[index]
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9"):
			result += character
		elif character == " " or character == "-" or character == "_":
			if not result.ends_with("-"):
				result += "-"
	while result.ends_with("-"):
		result = result.substr(0, result.length() - 1)
	return result


static func _append_tres_files(dir_path: String, out_paths: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.ends_with(".tres"):
			out_paths.append("%s/%s" % [dir_path, entry])
		entry = dir.get_next()
	dir.list_dir_end()
