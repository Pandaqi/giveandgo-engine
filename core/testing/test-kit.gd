class_name TestKit
extends RefCounted
## Base class for headless tests. Subclass it, write `test_*` methods and run
## them with tools/run-tests.gd. Every test method runs on a fresh instance
## that shares one SceneTree. Add nodes with track() so cleanup frees them.

var tree: SceneTree
var failures: PackedStringArray = PackedStringArray()
var _tracked: Array[Node] = []


## Records a failure and returns false, so callers can `return check(...)`.
func check(condition: bool, message: String) -> bool:
	if not condition:
		failures.append(message)
		return false
	return true


func fail(message: String) -> void:
	failures.append(message)


func assert_true(condition: bool, message: String = "expected true") -> void:
	check(condition, message)


func assert_false(condition: bool, message: String = "expected false") -> void:
	check(not condition, message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if typeof(actual) == typeof(expected) and actual == expected:
		return
	var detail := "expected <%s>, got <%s>" % [str(expected), str(actual)]
	fail(message if message.is_empty() else "%s (%s)" % [message, detail])


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	if typeof(actual) != typeof(unexpected) or actual != unexpected:
		return
	var detail := "did not expect <%s>" % str(unexpected)
	fail(message if message.is_empty() else "%s (%s)" % [message, detail])


func assert_almost(actual: float, expected: float, epsilon: float = 0.001, message: String = "") -> void:
	if absf(actual - expected) <= epsilon:
		return
	var detail := "expected %s +- %s, got %s" % [str(expected), str(epsilon), str(actual)]
	fail(message if message.is_empty() else "%s (%s)" % [message, detail])


func assert_contains(text: String, part: String, message: String = "") -> void:
	if text.contains(part):
		return
	var detail := "<%s> does not contain <%s>" % [text, part]
	fail(message if message.is_empty() else "%s (%s)" % [message, detail])


func assert_not_empty(text: String, message: String = "expected a non-empty string") -> void:
	if not text.is_empty():
		return
	fail(message)


## Adds a node under the scene tree root and frees it after the test.
func track(node: Node) -> Node:
	tree.root.add_child(node)
	_tracked.append(node)
	return node


## Waits `count` sixtieths of a second worth of physics ticks. The count is
## scaled by the physics tick rate (120 Hz -> twice as many ticks), so tests
## express time in 60 Hz frames no matter how fast the physics runs.
func wait_physics(count: int = 1) -> void:
	var ticks := maxi(1, int(round(float(count) * float(Engine.physics_ticks_per_second) / 60.0)))
	for _index in ticks:
		await tree.physics_frame


func wait_frame(count: int = 1) -> void:
	for _index in count:
		await tree.process_frame



## True in the reference game (Kickback!): the project uses the shared default
## mode catalog (no giveandgo/mode_catalog override). Shared tests use this to
## skip reference-content checks in games that ship their own catalog, rulesets
## and arenas.
func is_reference_game() -> bool:
	return str(ProjectSettings.get_setting("giveandgo/mode_catalog", "")).is_empty()

## Frees tracked nodes and restores global engine state. Called by the runner.
func cleanup() -> void:
	Engine.time_scale = 1.0
	tree.paused = false
	for index in range(_tracked.size() - 1, -1, -1):
		var node := _tracked[index]
		if node == null or not is_instance_valid(node):
			continue
		var parent := node.get_parent()
		if parent != null:
			parent.remove_child(node)
		node.queue_free()
	_tracked.clear()
