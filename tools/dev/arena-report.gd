extends SceneTree
## Quick arena gate report. Prints every hard gate for each arena found under
## res://modules (any folder that holds an arena.tres), or for the arena .tres
## files given after `--`: spec validation, open-air spawns, clearance,
## ArenaRules, ArenaOpenness, spawn fairness, spawn landing and the grown 1-2
## step checks on mirrored wrapping arenas (design, clearance and openness,
## from arena-gates.gd). Add `probe=1` to also run the strict monster
## never-stuck probe on the base arenas and on the grown 1-2 steps of arenas
## that grow with player count. Exit code 1 when any arena fails.
## Usage:
##   godot --headless --path . --script res://giveandgo-engine/tools/dev/arena-report.gd
##   godot --headless --path . --script res://giveandgo-engine/tools/dev/arena-report.gd -- probe=1
##   godot --headless --path . --script res://giveandgo-engine/tools/dev/arena-report.gd -- path/to/arena.tres

const ArenaGates := preload("res://giveandgo-engine/tools/authoring/arena-gates.gd")
const MODULE_ROOTS: Array[String] = ["res://modules", "res://giveandgo-engine/modules"]


func _initialize() -> void:
	var paths: Array[String] = []
	var probe := false
	for raw in OS.get_cmdline_user_args():
		if raw == "probe=1":
			probe = true
		else:
			paths.append(raw)
	if paths.is_empty():
		paths = _shipped_paths()
	var failures := 0
	for path: String in paths:
		var spec := load(path) as ArenaSpec
		if spec == null:
			print("FAIL  %s  (cannot load ArenaSpec)" % path)
			failures += 1
			continue
		var grid := ArenaGrid.from_spec(spec)
		var info := ArenaOpenness.report(spec, grid)
		var check_growth := ArenaGates.grows(spec)
		var issues := ArenaGates.base_problems(spec)
		var grown_ok := true
		if check_growth:
			for message in ArenaGates.growth_problems(spec, 2):
				issues.append(str(message))
				grown_ok = false
		if probe and ArenaGates.wrapping(spec) and not spec.enemy_spawns.is_empty():
			var probe_steps := 2 if check_growth else 0
			for message in ArenaGates.probe_problems(spec, probe_steps):
				issues.append(str(message))
				if str(message).begins_with("grown "):
					grown_ok = false
		var verdict := "PASS" if issues.is_empty() else "FAIL"
		print("%s  %-16s  %s  spots %d" % [verdict, spec.display_name, ArenaOpenness.summary_line(info), int(info["spots"])])
		if spec.balanced:
			print("      balance: %s" % ArenaBalance.summary_line(ArenaBalance.report(spec, grid)))
		for issue in issues:
			print("      - %s" % issue)
		if check_growth:
			print("      grown 1-2: %s" % ("ok" if grown_ok else "see failures above"))
		if not issues.is_empty():
			failures += 1
	print("%d arena(s) checked, %d failed" % [paths.size(), failures])
	quit(1 if failures > 0 else 0)


## Every arena under the game's modules and the engine's modules.
func _shipped_paths() -> Array[String]:
	var paths: Array[String] = []
	for base in MODULE_ROOTS:
		_scan(base, paths)
	paths.sort()
	return paths


func _scan(dir_path: String, paths: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for name in dir.get_directories():
		_scan(dir_path.path_join(name), paths)
	for name in dir.get_files():
		if name == "arena.tres":
			paths.append(dir_path.path_join(name))
