extends SceneTree
## Headless test runner. Scans every `tests/` folder under res://core and
## res://modules for `test_*.gd` files (scripts that extend TestKit), runs every
## `test_*` method on a fresh instance and exits 0 only when all pass.
##
## Run all tests:
##   ../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://giveandgo-engine/tools/run-tests.gd
## Run one or more files or folders (substring filters after `--`; a file
## runs when it matches any of them):
##   ../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://giveandgo-engine/tools/run-tests.gd -- test_arenas test_campaign_rules

const SCAN_ROOTS: Array[String] = ["res://giveandgo-engine/core", "res://giveandgo-engine/modules", "res://modules"]

var _filters: Array[String] = []
var _total: int = 0
var _failed: int = 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("-"):
			_filters.append(arg)
	_run_all.call_deferred()


func _run_all() -> void:
	var started := Time.get_ticks_msec()
	var files: Array[String] = []
	for scan_root in SCAN_ROOTS:
		_collect(scan_root, files)
	files.sort()
	var files_failed := 0
	var files_run := 0
	for file in files:
		if not _matches(file):
			continue
		files_run += 1
		if not await _run_file(file):
			files_failed += 1
		await process_frame
	print("")
	print("tests: %d run, %d passed, %d failed in %d files (%.1fs)" % [
		_total, _total - _failed, _failed, files_run, float(Time.get_ticks_msec() - started) / 1000.0])
	if files_run == 0:
		print("tests: no test files matched filter '%s'" % " ".join(_filters))
	quit(1 if _failed > 0 or files_failed > 0 or files_run == 0 else 0)


func _matches(file: String) -> bool:
	if _filters.is_empty():
		return true
	for filter in _filters:
		if file.contains(filter):
			return true
	return false


func _collect(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if dir.current_is_dir() and not entry.begins_with("."):
			var child := dir_path.path_join(entry)
			if entry == "tests":
				_collect_test_files(child, out_files)
			else:
				_collect(child, out_files)
		entry = dir.get_next()
	dir.list_dir_end()


func _collect_test_files(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if dir.current_is_dir():
			if not entry.begins_with("."):
				_collect_test_files(dir_path.path_join(entry), out_files)
		elif entry.begins_with("test_") and entry.ends_with(".gd"):
			out_files.append(dir_path.path_join(entry))
		entry = dir.get_next()
	dir.list_dir_end()


func _run_file(file: String) -> bool:
	var short_name := file.trim_prefix("res://")
	var script := load(file) as GDScript
	if script == null:
		print("FAIL %s: could not load script" % short_name)
		_total += 1
		_failed += 1
		return false
	var methods: Array[String] = []
	for info: Dictionary in script.get_script_method_list():
		var method_name: String = str(info.get("name", ""))
		if method_name.begins_with("test_") and not methods.has(method_name):
			methods.append(method_name)
	if methods.is_empty():
		print("FAIL %s: no test_* methods" % short_name)
		_total += 1
		_failed += 1
		return false
	var file_failed := 0
	for method_name in methods:
		# A fresh instance per test keeps member helpers and failure lists clean.
		var instance: Variant = script.new()
		if not (instance is TestKit):
			print("FAIL %s: script does not extend TestKit" % short_name)
			_total += 1
			_failed += 1
			return false
		var test_case := instance as TestKit
		test_case.tree = self
		await test_case.call(method_name)
		_total += 1
		if not test_case.failures.is_empty():
			_failed += 1
			file_failed += 1
			print("FAIL %s::%s" % [short_name, method_name])
			for message in test_case.failures:
				print("     - %s" % message)
		await _cleanup_case(test_case)
	if file_failed == 0:
		print("ok   %s (%d tests)" % [short_name, methods.size()])
	return file_failed == 0


func _cleanup_case(test_case: TestKit) -> void:
	test_case.cleanup()
	await process_frame
