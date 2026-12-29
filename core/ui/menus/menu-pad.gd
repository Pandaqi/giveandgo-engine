class_name MenuPad
extends RefCounted
## Edge-triggered raw menu input for keyboard and gamepads. It reads devices
## directly (not through InputHub), so it also works while the scene tree is
## paused and with no player joined. Poll it every frame in _process:
##   var nav := pad.poll(delta)
##   nav["x"] / nav["y"]: -1, 0 or 1 (a held direction repeats after a delay)
##   nav["confirm"], nav["back"], nav["pause"]: true only on the press frame
## Keyboard: arrows or WASD move, Enter/Space confirm, Esc back (and pause), P pause.
## Gamepad: d-pad or left stick move, A confirm, B back, Start pause.

const STICK_DEADZONE := 0.5
const REPEAT_DELAY := 0.36
const REPEAT_RATE := 0.11
const DIRECTIONS: Array[StringName] = [&"left", &"right", &"up", &"down"]

## Turns key repeat off for single-step menus and tests.
var repeat_enabled: bool = true
var _down: Dictionary = {}
var _repeat_left: Dictionary = {}


## Reads the devices now. Pass the frame delta so held directions repeat.
func poll(delta: float = 0.0) -> Dictionary:
	var out := {"x": 0, "y": 0, "confirm": false, "back": false, "pause": false}
	for action in DIRECTIONS:
		var now := _raw(action)
		var was := _was_down(action)
		_down[action] = now
		if now and not was:
			_repeat_left[action] = REPEAT_DELAY
			_apply_dir(out, action)
		elif now and was and repeat_enabled and delta > 0.0:
			var left := float(_repeat_left.get(action, 0.0)) - delta
			if left <= 0.0:
				_repeat_left[action] = REPEAT_RATE
				_apply_dir(out, action)
			else:
				_repeat_left[action] = left
		elif not now:
			_repeat_left.erase(action)
	out["confirm"] = _edge(&"confirm", _raw(&"confirm"))
	out["back"] = _edge(&"back", _raw(&"back"))
	out["pause"] = _edge(&"pause", _raw(&"pause"))
	return out


## Forgets which keys are held, so the next poll starts fresh (call when a
## panel opens while a button may still be down).
func reset() -> void:
	_down.clear()
	_repeat_left.clear()


func _was_down(action: StringName) -> bool:
	return bool(_down.get(action, false))


func _edge(action: StringName, now: bool) -> bool:
	var was := _was_down(action)
	_down[action] = now
	return now and not was


func _apply_dir(out: Dictionary, action: StringName) -> void:
	match action:
		&"left":
			out["x"] = -1
		&"right":
			out["x"] = 1
		&"up":
			out["y"] = -1
		&"down":
			out["y"] = 1


func _raw(action: StringName) -> bool:
	match action:
		&"left":
			return _any_key([KEY_LEFT, KEY_A]) or _any_joy_button([JOY_BUTTON_DPAD_LEFT]) or _stick(JOY_AXIS_LEFT_X, -1.0)
		&"right":
			return _any_key([KEY_RIGHT, KEY_D]) or _any_joy_button([JOY_BUTTON_DPAD_RIGHT]) or _stick(JOY_AXIS_LEFT_X, 1.0)
		&"up":
			return _any_key([KEY_UP, KEY_W]) or _any_joy_button([JOY_BUTTON_DPAD_UP]) or _stick(JOY_AXIS_LEFT_Y, -1.0)
		&"down":
			return _any_key([KEY_DOWN, KEY_S]) or _any_joy_button([JOY_BUTTON_DPAD_DOWN]) or _stick(JOY_AXIS_LEFT_Y, 1.0)
		&"confirm":
			return _any_key([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) or _any_joy_button([JOY_BUTTON_A])
		&"back":
			return _any_key([KEY_ESCAPE, KEY_BACKSPACE]) or _any_joy_button([JOY_BUTTON_B])
		&"pause":
			return _any_key([KEY_ESCAPE, KEY_P]) or _any_joy_button([JOY_BUTTON_START, JOY_BUTTON_BACK])
	return false


func _any_key(keys: Array[Key]) -> bool:
	for key in keys:
		if Input.is_key_pressed(key):
			return true
	return false


func _any_joy_button(buttons: Array[JoyButton]) -> bool:
	for device in Input.get_connected_joypads():
		for button in buttons:
			if Input.is_joy_button_pressed(device, button):
				return true
	return false


func _stick(axis: JoyAxis, sign_value: float) -> bool:
	for device in Input.get_connected_joypads():
		if Input.get_joy_axis(device, axis) * sign_value >= STICK_DEADZONE:
			return true
	return false
