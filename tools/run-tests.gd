extends SceneTree
## Headless test runner. Scans every `tests/` folder under
## res://giveandgo-engine/core, res://giveandgo-engine/modules and res://modules
## for `test_*.gd` files (scripts that extend TestKit), runs every `test_*`
## method on a fresh instance and exits 0 only when all pass.
##
## Run all tests:
##   ../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://giveandgo-engine/tools/run-tests.gd
## Run one or more files or folders (substring filters after `--`; a file
## runs when it matches any of them):
##   ../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://giveandgo-engine/tools/run-tests.gd -- test_arenas test_campaign_rules
##
## Options after `--`:
##   --shard=I/N       run only the matched files whose sorted index is I
##                     modulo N (lets a check script run N shards at once)
##   --timeout=SECONDS watchdog per test method (default 180): a test that is
##                     still waiting after SECONDS fails the run and exits 1
##   --verbose         print the duration of every test method
## A file with no `test_*` methods still counts as a failure, so an empty
## filter never passes silently.

const SCAN_ROOTS: Array[String] = ["res://giveandgo-engine/core", "res://giveandgo-engine/modules", "res://modules"]
const DEFAULT_TIMEOUT := 180.0
## Test methods slower than this are always listed with their duration.
const SLOW_REPORT := 5.0

var _filters: Array[String] = []
var _shard_index: int = 0
var _shard_count: int = 1
var _timeout: float = DEFAULT_TIMEOUT
var _verbose: bool = false
var _total: int = 0
var _failed: int = 0
var _case_label: String = ""
var _case_started_ms: int = 0
var _watchdog_running: bool = false
var _finished: bool = false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shard="):
			var parts := arg.trim_prefix("--shard=").split("/")
			if parts.size() == 2 and int(parts[1]) > 0:
				_shard_count = int(parts[1])
				_shard_index = clampi(int(parts[0]), 0, _shard_count - 1)
		elif arg.begins_with("--timeout="):
			_timeout = maxf(float(arg.trim_prefix("--timeout=")), 1.0)
		elif arg == "--verbose":
			_verbose = true
		elif not arg.begins_with("-"):
			_filters.append(arg)
	_run_all.call_deferred()


func _run_all() -> void:
	var started := Time.get_ticks_msec()
	var files: Array[String] = []
	for scan_root in SCAN_ROOTS:
		_collect(scan_root, files)
	files.sort()
	var matched: Array[String] = []
	for file in files:
		if _matches(file):
			matched.append(file)
	var shard: Array[String] = []
	for index in matched.size():
		if index % _shard_count == _shard_index:
			shard.append(matched[index])
	if _shard_count > 1:
		print("shard %d/%d: %d of %d files" % [_shard_index + 1, _shard_count, shard.size(), matched.size()])
	_start_watchdog()
	var files_failed := 0
	for file in shard:
		if _finished:
			return
		if not await _run_file(file):
			files_failed += 1
		await process_frame
	if _finished:
		return
	_finished = true
	print("")
	print("tests: %d run, %d passed, %d failed in %d files (%.1fs)%s" % [
		_total, _total - _failed, _failed, shard.size(),
		float(Time.get_ticks_msec() - started) / 1000.0,
		"  [shard %d/%d]" % [_shard_index + 1, _shard_count] if _shard_count > 1 else ""])
	if matched.is_empty():
		print("tests: no test files matched filter '%s'" % " ".join(_filters))
	quit(1 if _failed > 0 or files_failed > 0 or matched.is_empty() else 0)


## Watches the running test method: a test that waits forever (on a signal,
## frame or physics tick that never arrives) fails the run instead of hanging.
func _start_watchdog() -> void:
	if _watchdog_running:
		return
	_watchdog_running = true
	_watchdog()


func _watchdog() -> void:
	while not _finished:
		await process_frame
		if _finished or _timeout <= 0.0 or _case_label.is_empty():
			continue
		var elapsed := float(Time.get_ticks_msec() - _case_started_ms) / 1000.0
		if elapsed > _timeout:
			_finished = true
			print("")
			print("FAIL %s: timed out after %.1fs (limit %.0fs)" % [_case_label, elapsed, _timeout])
			print("tests: TIMEOUT - aborted so the run cannot hang")
			quit(1)
			return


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
	var file_started := Time.get_ticks_msec()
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
		var label := "%s::%s" % [short_name, method_name]
		var test_started := Time.get_ticks_msec()
		_case_label = label
		_case_started_ms = test_started
		await test_case.call(method_name)
		_case_label = ""
		if _finished:
			return false
		var test_seconds := float(Time.get_ticks_msec() - test_started) / 1000.0
		_total += 1
		if not test_case.failures.is_empty():
			_failed += 1
			file_failed += 1
			print("FAIL %s (%.1fs)" % [label, test_seconds])
			for message in test_case.failures:
				print("     - %s" % message)
		elif _verbose or test_seconds >= SLOW_REPORT:
			print("     %-78s %6.1fs" % [label, test_seconds])
		await _cleanup_case(test_case)
	if file_failed == 0:
		print("ok   %s (%d tests, %.1fs)" % [short_name, methods.size(), float(Time.get_ticks_msec() - file_started) / 1000.0])
	return file_failed == 0


func _cleanup_case(test_case: TestKit) -> void:
	test_case.cleanup()
	await process_frame
