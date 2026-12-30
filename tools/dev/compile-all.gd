extends SceneTree
## Loads every GDScript in the project once so the parser reports its
## diagnostics. Used by tools/check-warnings.py, which temporarily turns every
## enabled GDScript warning into an error before running this script.


func _initialize() -> void:
	var files: Array[String] = []
	for base: String in ["res://giveandgo-engine/core", "res://giveandgo-engine/modules",
			"res://giveandgo-engine/tools", "res://modules", "res://tools"]:
		_collect(base, files)
	files.sort()
	var failed := 0
	for path in files:
		if path.ends_with("compile-all.gd"):
			continue
		var script := load(path) as GDScript
		if script == null:
			failed += 1
	print("compile-all: %d scripts, %d failed to load" % [files.size(), failed])
	quit(1 if failed > 0 else 0)


func _collect(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var _ignored := dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var child := dir_path.path_join(entry)
		if dir.current_is_dir():
			_collect(child, out_files)
		elif entry.ends_with(".gd"):
			out_files.append(child)
		entry = dir.get_next()
	dir.list_dir_end()
