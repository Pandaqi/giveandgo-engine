extends SceneTree
## Fast arena draft gate check: iterate on a new layout before it enters
## authoring. Reads a plain-text draft with key=value lines, a `---` separator
## and the map rows (16 chars of left half when half=1, else the full width).
## Keys: name, theme, half, tight, players, balls, enemies, targets, gates
## (cell lists like `4,13 26,13`), monsters (extra enemy spec ids to probe,
## e.g. `shellback`; shells are probed on every standing cell).
## Runs the same gates as authoring from arena-gates.gd: base gates, gate
## cells, grown 1-2 gates on mirrored wrapping drafts, and with
## probe=base|all the strict monster probe on the base arena and the 1-2 step
## grown arenas. Exit code 1 on any failure.
## Usage:
##   godot --headless --path . --script res://giveandgo-engine/tools/dev/arena-draft.gd -- draft.txt
##   godot --headless --path . --script res://giveandgo-engine/tools/dev/arena-draft.gd -- draft.txt probe=all

const ArenaGates := preload("res://giveandgo-engine/tools/authoring/arena-gates.gd")
const ENEMY_DIR := "res://giveandgo-engine/modules/enemies/specs"


func _initialize() -> void:
	var path := ""
	var probe := "none"
	var show_grown := 0
	for raw in OS.get_cmdline_user_args():
		if raw.begins_with("probe="):
			probe = raw.substr(6)
		elif raw.begins_with("grown="):
			show_grown = int(raw.substr(6))
		elif path.is_empty():
			path = raw
	if path.is_empty():
		print("usage: arena-draft.gd -- <draft.txt> [probe=none|base|all] [grown=1|2]")
		quit(2)
		return
	var text := _read(path)
	if text.is_empty():
		print("arena-draft: cannot read %s" % path)
		quit(1)
		return
	var meta := {}
	var rows: Array[String] = []
	var in_map := false
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if not in_map and (line.is_empty() or line.begins_with("#")):
			continue
		if line == "---":
			in_map = true
			continue
		if in_map:
			if not line.is_empty():
				rows.append(line)
		else:
			var eq := line.find("=")
			if eq > 0:
				meta[line.substr(0, eq)] = line.substr(eq + 1).strip_edges()
	if rows.is_empty():
		print("arena-draft: no map rows after ---")
		quit(1)
		return
	var spec := _build(meta, rows)
	if show_grown > 0:
		spec = ArenaScale.scaled(spec, show_grown)
	var grid := ArenaGrid.from_spec(spec)
	var issues := ArenaGates.base_problems(spec)
	issues.append_array(ArenaGates.gate_problems(spec, _gate_cells(str(meta.get("gates", "")))))
	if show_grown == 0 and ArenaGates.grows(spec):
		issues.append_array(ArenaGates.growth_problems(spec, 2))
	var monsters := str(meta.get("monsters", ""))
	var probe_steps := 2 if probe == "all" and show_grown == 0 else 0
	if probe != "none":
		issues.append_array(ArenaGates.probe_problems(spec, probe_steps))
		for step in range(0, probe_steps + 1):
			var grown := spec if step == 0 else ArenaScale.scaled(spec, step)
			issues.append_array(_monster_problems(grown, step, monsters))
	print("map (grown %d):\n%s" % [show_grown, "\n".join(spec.solid_rows)])
	print("summary: %s" % ArenaRules.summary_line(spec))
	print("openness: %s" % ArenaOpenness.summary_line(ArenaOpenness.report(spec, grid)))
	for message in issues:
		print("  - %s" % message)
	print("draft: %d issue(s), probe=%s" % [issues.size(), probe])
	quit(1 if issues.size() > 0 else 0)


## Theme folders searched for a theme name, game first, engine last.
const THEME_ROOTS: Array[String] = ["res://data/themes", "res://modules/arenas/themes",
	"res://giveandgo-engine/modules/arenas/themes"]


## Finds `<theme>/theme.tres` in the game's or the engine's theme folders.
func _theme_path(theme_name: String) -> String:
	if theme_name.begins_with("res://"):
		return theme_name
	if theme_name.is_empty():
		return ""
	for base: String in THEME_ROOTS:
		var found := _find_theme(base, theme_name)
		if not found.is_empty():
			return found
	var modules := DirAccess.open("res://modules")
	if modules != null:
		for folder in modules.get_directories():
			var found := _find_theme("res://modules/%s/themes" % folder, theme_name)
			if not found.is_empty():
				return found
	return ""


func _find_theme(dir_path: String, theme_name: String) -> String:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return ""
	if dir.dir_exists(theme_name):
		var candidate := dir_path.path_join(theme_name).path_join("theme.tres")
		if ResourceLoader.exists(candidate):
			return candidate
	for name in dir.get_directories():
		var found := _find_theme(dir_path.path_join(name), theme_name)
		if not found.is_empty():
			return found
	return ""


func _read(path: String) -> String:
	var full := path
	if not path.begins_with("res://") and not path.begins_with("user://") and not path.is_absolute_path():
		full = ProjectSettings.globalize_path("res://" + path)
	var file := FileAccess.open(full, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _build(meta: Dictionary, rows: Array[String]) -> ArenaSpec:
	var half := str(meta.get("half", "1")) == "1"
	var spec := ArenaSpec.new()
	spec.display_name = str(meta.get("name", "Draft"))
	var theme_name := str(meta.get("theme", ""))
	var theme_path := _theme_path(theme_name)
	if not theme_path.is_empty() and ResourceLoader.exists(theme_path):
		spec.theme = load(theme_path) as TileTheme
	spec.columns = rows[0].length() * (2 if half else 1)
	spec.rows = rows.size()
	spec.tile_size = 32
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	spec.mirrored = half
	spec.tight = str(meta.get("tight", "0")) == "1"
	var full_rows := PackedStringArray()
	for line in rows:
		full_rows.append(line + line.reverse() if half else line)
	spec.solid_rows = full_rows
	spec.player_spawns = _cells(str(meta.get("players", "")))
	spec.ball_spawns = _cells(str(meta.get("balls", "")))
	spec.enemy_spawns = _cells(str(meta.get("enemies", "")))
	spec.target_spots = _cells(str(meta.get("targets", "")))
	return spec


func _cells(text: String) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for piece in text.split(" ", false):
		var parts := piece.split(",")
		if parts.size() == 2:
			points.append(Vector2(float(parts[0]) * 32.0 + 16.0, float(parts[1]) * 32.0 + 16.0))
	return points


func _gate_cells(text: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for piece in text.split(" ", false):
		var parts := piece.split(",")
		if parts.size() == 2:
			cells.append(Vector2i(int(parts[0]), int(parts[1])))
	return cells


## Extra monster probes beyond the default arena probe (slime + bat): a
## PATROLLER such as the Shellback is probed on every standing cell, other
## categories use the default sample.
func _monster_problems(spec: ArenaSpec, step: int, monsters: String) -> PackedStringArray:
	var issues := PackedStringArray()
	var prefix := "" if step == 0 else "grown %d: " % step
	for raw in monsters.split(",", false):
		var id := raw.strip_edges()
		if id.is_empty():
			continue
		var enemy_path := "%s/%s.tres" % [ENEMY_DIR, id]
		if not ResourceLoader.exists(enemy_path):
			issues.append("%sunknown monster spec %s" % [prefix, id])
			continue
		var enemy := load(enemy_path) as EnemySpec
		var sample := 0 if enemy.mobility == EnemySpec.Mobility.PATROLLER else EnemyStuckProbe.DEFAULT_SPAWN_COUNT
		for message in EnemyStuckProbe.problems(enemy, ArenaGrid.from_spec(spec), EnemyStuckProbe.DEFAULT_SECONDS, sample):
			issues.append("%s%s" % [prefix, message])
	return issues
