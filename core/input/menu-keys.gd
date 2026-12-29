class_name MenuKeys
extends RefCounted
## Menu input helpers shared by mode directors: edge-triggered keyboard keys
## and "any joined player pressed JUMP or DASH" checks.

var _key_states: Dictionary = {}
var _axis_x: Dictionary = {}


## True on the tick a key changes from up to down.
func pressed_once(key: Key) -> bool:
	var down := Input.is_key_pressed(key)
	var was_down := bool(_key_states.get(key, false))
	_key_states[key] = down
	return down and not was_down


## Edge-triggered left/right menu step from any joined player's move keys or
## stick: -1, 0 or 1. Holding a direction does not repeat.
func axis_x(hub: InputHub) -> int:
	if hub == null:
		return 0
	var step := 0
	for slot in hub.assigned_slots():
		var intent := hub.intent_for_slot(slot)
		if intent == null:
			continue
		var x := 0
		if intent.move_x < -0.5:
			x = -1
		elif intent.move_x > 0.5:
			x = 1
		var previous := int(_axis_x.get(slot, 0))
		_axis_x[slot] = x
		if x != 0 and x != previous:
			step = x
	return step


## True when any joined player pressed JUMP or DASH on this tick.
func any_play_pressed(hub: InputHub) -> bool:
	if hub == null:
		return false
	for slot in hub.assigned_slots():
		var intent := hub.intent_for_slot(slot)
		if intent != null and (intent.jump_pressed or intent.dash_pressed):
			return true
	return false
