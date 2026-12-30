class_name TeamshotLeaderboard
extends RefCounted
## Local best Teamshot runs per ISO week and ruleset hash. Stored in
## user://teamshot-leaderboard.cfg (ConfigFile, one section per week + hash),
## highest score first, at most MAX_ENTRIES runs per bucket. Every function
## takes an optional `path`; when empty the storage uses `path_override`
## (tests point it at a temp file) or DEFAULT_PATH.

const DEFAULT_PATH := "user://teamshot-leaderboard.cfg"
const MAX_ENTRIES := 5
const SECTION_KEY := "entries"

## Test hook: when set, replaces DEFAULT_PATH for every call with an empty path.
static var path_override: String = ""


static func storage_path(path: String = "") -> String:
	if not path.is_empty():
		return path
	if not path_override.is_empty():
		return path_override
	return DEFAULT_PATH


static func section_key(week: String, ruleset_hash: String) -> String:
	return "%s:%s" % [week, ruleset_hash]


## Builds one leaderboard entry dictionary from a finished run.
static func make_entry(score: int, passes: int, best_multiplier: int, rank: String, players: int, timestamp: int = -1) -> Dictionary:
	var stamp := int(Time.get_unix_time_from_system()) if timestamp < 0 else timestamp
	return {
		"score": maxi(score, 0), "passes": maxi(passes, 0),
		"best_multiplier": maxi(best_multiplier, 1), "rank": rank,
		"players": maxi(players, 1), "timestamp": stamp,
	}


## Saved runs for one week + ruleset hash, best first (never null).
static func entries(week: String, ruleset_hash: String, path: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cfg := ConfigFile.new()
	if cfg.load(storage_path(path)) != OK:
		return out
	var raw: Variant = cfg.get_value(section_key(week, ruleset_hash), SECTION_KEY, [])
	if raw is Array:
		for item: Variant in raw:
			if item is Dictionary:
				out.append((item as Dictionary).duplicate())
	out.sort_custom(_entry_first)
	return out


## Top saved score for one week + ruleset hash (0 when there is no run yet).
static func best_for(week: String, ruleset_hash: String, path: String = "") -> int:
	var list := entries(week, ruleset_hash, path)
	if list.is_empty():
		return 0
	return int(list[0].get("score", 0))


## Adds a run to the bucket. Returns {"rank": 0-based position or -1 when it
## did not make the top MAX_ENTRIES, "placed": bool, "best": top score after,
## "new_best": bool, "entries": saved list}.
static func submit(week: String, ruleset_hash: String, entry: Dictionary, path: String = "") -> Dictionary:
	var target := storage_path(path)
	_ensure_folder(target.get_base_dir())
	var best_before := best_for(week, ruleset_hash, path)
	var list := entries(week, ruleset_hash, path)
	var record := make_entry(
		int(entry.get("score", 0)), int(entry.get("passes", 0)),
		int(entry.get("best_multiplier", 1)), str(entry.get("rank", "C")),
		int(entry.get("players", 1)), int(entry.get("timestamp", -1))
	)
	# Insert in order (equal scores keep the older run first); only the top
	# MAX_ENTRIES runs are kept, so a run below the cap does not place.
	var index := list.size()
	for i in list.size():
		if _entry_first(record, list[i]):
			index = i
			break
	if index < MAX_ENTRIES:
		list.insert(index, record)
		while list.size() > MAX_ENTRIES:
			list.remove_at(list.size() - 1)
	else:
		index = -1
	var cfg := ConfigFile.new()
	cfg.load(target)
	cfg.set_value(section_key(week, ruleset_hash), SECTION_KEY, list)
	var save_error := cfg.save(target)
	if save_error != OK:
		push_warning("TeamshotLeaderboard: could not save %s (%s)" % [target, error_string(save_error)])
	var best := int(list[0].get("score", 0)) if not list.is_empty() else 0
	return {
		"rank": index, "placed": index >= 0, "best": best,
		"new_best": index == 0 and int(record.get("score", 0)) > best_before,
		"entries": list,
	}


## Removes one bucket (week + hash) or, with both empty, the whole file.
static func clear(week: String = "", ruleset_hash: String = "", path: String = "") -> void:
	var target := storage_path(path)
	if week.is_empty() and ruleset_hash.is_empty():
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
		return
	var cfg := ConfigFile.new()
	if cfg.load(target) != OK:
		return
	var key := section_key(week, ruleset_hash)
	if cfg.has_section(key):
		cfg.erase_section(key)
		cfg.save(target)


static func _entry_first(a: Dictionary, b: Dictionary) -> bool:
	var score_a := int(a.get("score", 0))
	var score_b := int(b.get("score", 0))
	if score_a != score_b:
		return score_a > score_b
	return int(a.get("timestamp", 0)) < int(b.get("timestamp", 0))


static func _ensure_folder(dir_path: String) -> void:
	if dir_path.is_empty():
		return
	var absolute := ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(absolute):
		DirAccess.make_dir_recursive_absolute(absolute)
