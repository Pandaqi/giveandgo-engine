class_name InputHub
extends Node2D
## Turns local devices into player intents. Any mix of keyboards, mouse and
## gamepads can hot-join up to `max_players`. Game code never reads devices
## directly, so an online layer can later feed intents into the same slots.
## Slots always fill from 0 without gaps: when a player leaves, every higher
## slot moves down one seat (player_left, then player_moved for each).
## Hot-join (set_joining_enabled) and in-play leaving (set_leaving_enabled,
## which also stops an unplugged gamepad from freeing its seat) can be
## switched off to lock seats mid-game.

signal player_joined(slot: int, scheme: InputScheme)
signal player_left(slot: int, scheme: InputScheme)
signal player_moved(from_slot: int, to_slot: int, scheme: InputScheme)

var _catalog: InputCatalog
var _max_players: int = 4
var _button_setup: int = 2
var _slot_of_scheme_id: Dictionary = {}
var _scheme_by_slot: Dictionary = {}
var _intents: Array[PlayerIntent] = []
var _previous_raw: Dictionary = {}
var _current_raw: Dictionary = {}
var _available: Array[InputScheme] = []
var _pad_cache: Dictionary = {}
var _start_just_pressed: bool = false
var _start_was_down: bool = false
var _joining_enabled: bool = true
var _leaving_enabled: bool = true
## Scripted pilots (demo bots, replays) can claim a slot's intent here.
var _intent_overrides: Dictionary = {}


func configure(catalog: InputCatalog, limit: int, setup: int = 2) -> void:
	_catalog = catalog
	_max_players = clampi(limit, 1, 8)
	_button_setup = clampi(setup, 2, 4)
	_slot_of_scheme_id.clear()
	_scheme_by_slot.clear()
	_previous_raw.clear()
	_current_raw.clear()
	_pad_cache.clear()
	_available.clear()
	_intents.clear()
	_intent_overrides.clear()
	_start_just_pressed = false
	_start_was_down = false
	_joining_enabled = true
	_leaving_enabled = true
	for slot in _max_players:
		var intent := PlayerIntent.new()
		intent.slot = slot
		_intents.append(intent)
	_refresh_available()


func poll(origins: Dictionary = {}) -> void:
	_start_just_pressed = false
	if _catalog == null:
		return
	_refresh_available()
	# A gamepad that was unplugged frees its slot straight away, unless leaving
	# is locked (the seat stays reserved until the device returns or the lock opens).
	if _leaving_enabled:
		for slot: int in _scheme_by_slot.keys():
			var assigned := _scheme_by_slot[slot] as InputScheme
			if assigned != null and assigned.device_kind == InputScheme.DeviceKind.GAMEPAD and not _available.has(assigned):
				_remove_slot(slot)
	var pointer_world := get_global_mouse_position()

	# 1. Read every connected scheme once so joins and intents see the same snapshot.
	for scheme in _available:
		var current: RawDeviceState = _current_raw.get(scheme.id) as RawDeviceState
		if current == null:
			current = RawDeviceState.new()
			_current_raw[scheme.id] = current
		DeviceReader.read(scheme, pointer_world, current)

	# 2. Hot-join: the first new button press on a free device claims the next slot.
	for scheme in _available:
		if not _joining_enabled:
			break
		if _slot_of_scheme_id.has(scheme.id):
			continue
		if _is_family_assigned(scheme.family):
			continue
		var free_slot := _first_free_slot()
		if free_slot < 0:
			break
		var current := _current_raw.get(scheme.id) as RawDeviceState
		if current == null:
			continue
		var previous := _previous_state_for(scheme.id)
		if DeviceReader.is_join_pressed(previous, current, scheme):
			_assign(free_slot, scheme)

	# 3. Write intents for every assigned slot.
	for slot in _intents.size():
		var intent: PlayerIntent = _intents[slot]
		intent.clear()
		var scripted := _intent_overrides.get(slot) as PlayerIntent
		if scripted != null:
			intent.copy_from(scripted)
			continue
		var scheme := scheme_for_slot(slot)
		if scheme == null:
			continue
		var current := _current_raw.get(scheme.id) as RawDeviceState
		if current == null:
			continue
		var previous := _previous_state_for(scheme.id)
		var has_origin := origins.has(slot)
		var origin: Vector2 = Vector2.ZERO
		if has_origin:
			origin = origins[slot]
		DeviceReader.write_intent(scheme, previous, current, origin, has_origin, intent)

	# 4. Keep this frame's snapshot as the previous one for edge detection.
	for scheme_id: StringName in _current_raw.keys():
		var current: RawDeviceState = _current_raw[scheme_id]
		var previous: RawDeviceState = _previous_raw.get(scheme_id) as RawDeviceState
		if previous == null:
			previous = RawDeviceState.new()
			_previous_raw[scheme_id] = previous
		previous.copy_from(current)
	for scheme_id: StringName in _previous_raw.keys():
		if not _current_raw.has(scheme_id):
			_previous_raw.erase(scheme_id)
			_current_raw.erase(scheme_id)

	# 5. Global start shortcut (Enter or the gamepad Start button).
	var start_down := _is_start_held()
	_start_just_pressed = start_down and not _start_was_down
	_start_was_down = start_down


func scheme_for_slot(slot: int) -> InputScheme:
	return _scheme_by_slot.get(slot) as InputScheme


## How many action buttons each scheme binds right now: 2, 3 or 4.
func button_setup() -> int:
	return _button_setup


## Short keycap labels that join a free device right now: jump + dash for the
## keyboard-left scheme and for a gamepad. The login screen shows them so new
## players see which key or button claims a seat.
func join_key_labels() -> Dictionary:
	var keyboard: Array[String] = []
	var gamepad: Array[String] = []
	if _catalog != null:
		for scheme in _catalog.schemes:
			if scheme == null or scheme.button_setup != _button_setup:
				continue
			if scheme.device_kind == InputScheme.DeviceKind.KEYBOARD:
				for binding in scheme.key_bindings:
					if binding == null or keyboard.size() >= 4:
						continue
					if binding.action == InputAction.Kind.JUMP or binding.action == InputAction.Kind.DASH:
						var label := KeyHint.key_label(binding.key)
						if not keyboard.has(label):
							keyboard.append(label)
				if keyboard.size() >= 4:
					break
		var pad := _catalog.gamepad_for(_button_setup)
		if pad != null and pad.gamepad_layout != null:
			for label: String in [KeyHint.gamepad_label(pad.gamepad_layout.jump_button), KeyHint.gamepad_label(pad.gamepad_layout.dash_button)]:
				if not gamepad.has(label):
					gamepad.append(label)
	return {"keyboard": keyboard, "gamepad": gamepad}


## Switches every joined player to their family's scheme for `value` buttons
## (2, 3 or 4) without dropping them from their slot.
func set_button_setup(value: int) -> void:
	var wanted := clampi(value, 2, 4)
	if wanted == _button_setup:
		return
	_button_setup = wanted
	if _catalog == null:
		return
	_pad_cache.clear()
	for slot: int in _scheme_by_slot.keys():
		var old := _scheme_by_slot[slot] as InputScheme
		if old == null:
			continue
		var replacement: InputScheme = null
		if old.device_kind == InputScheme.DeviceKind.GAMEPAD:
			replacement = _pad_scheme_for(old.device_index)
		else:
			for candidate in _catalog.schemes:
				if candidate == null:
					continue
				if candidate.family == old.family and candidate.device_kind == old.device_kind and candidate.button_setup == wanted:
					replacement = candidate
					break
		if replacement == null:
			continue
		_scheme_by_slot[slot] = replacement
		_slot_of_scheme_id.erase(old.id)
		_slot_of_scheme_id[replacement.id] = slot
		_previous_raw.erase(old.id)
		_current_raw.erase(old.id)


func intent_for_slot(slot: int) -> PlayerIntent:
	if slot < 0 or slot >= _intents.size():
		return null
	return _intents[slot]


## Scripted pilot hook: `source` is copied into the slot's intent each poll
## while active. Pass `active = false` to give the slot back to its device.
func debug_set_intent_override(slot: int, source: PlayerIntent, active: bool = true) -> void:
	if active and source != null:
		_intent_overrides[slot] = source
	else:
		_intent_overrides.erase(slot)


func available_schemes() -> Array[InputScheme]:
	return _available.duplicate()


## Mid-game joining switch: when off, new devices cannot claim a seat until
## it is turned on again (devices that already have a seat keep playing).
func set_joining_enabled(enabled: bool) -> void:
	_joining_enabled = enabled


func is_joining_enabled() -> bool:
	return _joining_enabled


## Mid-game leaving switch: when off, no seat can be given up in play: a
## leave request is refused and an unplugged gamepad keeps its seat.
func set_leaving_enabled(enabled: bool) -> void:
	_leaving_enabled = enabled


func is_leaving_enabled() -> bool:
	return _leaving_enabled


## Plain-data description of every claimed seat (slot, scheme family, device
## kind and gamepad index). Mode scenes restore the same seats after the
## shared login screen hands off to them.
func export_schemes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in _max_players:
		var scheme := _scheme_by_slot.get(slot) as InputScheme
		if scheme == null:
			continue
		out.append({
			"slot": slot,
			"family": scheme.family,
			"device_kind": scheme.device_kind,
			"device_index": scheme.device_index,
		})
	return out


## Claims the seats from export_schemes() data again (used by a mode scene
## after the shared login screen). Emits player_joined for every restored
## seat. Returns how many seats came back.
func restore_schemes(entries: Array) -> int:
	for slot: int in _scheme_by_slot.keys():
		_remove_slot(slot, false)
	_refresh_available()
	var restored := 0
	for raw: Variant in entries:
		var entry: Dictionary = raw as Dictionary
		if entry.is_empty():
			continue
		var scheme := _scheme_for_entry(entry)
		if scheme == null:
			continue
		var wanted := clampi(int(entry.get("slot", restored)), 0, maxi(_max_players - 1, 0))
		var slot := wanted
		if _scheme_by_slot.has(slot):
			slot = _first_free_slot()
		if slot < 0 or _scheme_by_slot.has(slot) or _slot_of_scheme_id.has(scheme.id):
			continue
		if _is_family_assigned(scheme.family):
			continue
		_assign(slot, scheme)
		restored += 1
	return restored


func _scheme_for_entry(entry: Dictionary) -> InputScheme:
	var family := StringName(str(entry.get("family", "")))
	var kind := int(entry.get("device_kind", InputScheme.DeviceKind.KEYBOARD))
	if kind == InputScheme.DeviceKind.GAMEPAD:
		var device := int(entry.get("device_index", 0))
		for candidate in _available:
			if candidate.device_kind == InputScheme.DeviceKind.GAMEPAD and candidate.device_index == device:
				return candidate
		return null
	for candidate in _available:
		if candidate.family == family and candidate.device_kind == kind:
			return candidate
	return null


## Schemes that can still be claimed by a new player right now.
func unassigned_schemes() -> Array[InputScheme]:
	var result: Array[InputScheme] = []
	if not _joining_enabled:
		return result
	for scheme in _available:
		if _slot_of_scheme_id.has(scheme.id):
			continue
		if _is_family_assigned(scheme.family):
			continue
		result.append(scheme)
	return result


func is_start_just_pressed() -> bool:
	return _start_just_pressed


func joined_count() -> int:
	return _scheme_by_slot.size()


func max_players() -> int:
	return _max_players


## Changes the player limit live without dropping players in lower slots.
func set_max_players(value: int) -> void:
	var wanted := clampi(value, 1, 8)
	if wanted == _max_players:
		return
	if wanted < _max_players:
		for slot in range(wanted, _max_players):
			_remove_slot(slot, false)
	_max_players = wanted
	while _intents.size() < _max_players:
		var intent := PlayerIntent.new()
		intent.slot = _intents.size()
		_intents.append(intent)
	while _intents.size() > _max_players:
		_intents.pop_back()


## Frees a slot on request (lobby Leave button, tests). Emits player_left,
## then player_moved for every higher seat that slides down to close the gap.
func leave_slot(slot: int) -> bool:
	if not _leaving_enabled or not _scheme_by_slot.has(slot):
		return false
	_remove_slot(slot)
	return true


func assigned_slots() -> Array[int]:
	var slots: Array[int] = []
	for slot in _max_players:
		if _scheme_by_slot.has(slot):
			slots.append(slot)
	return slots


func has_free_slot() -> bool:
	return _first_free_slot() >= 0


## Test and debug helper: claims a scheme from the available list without a real press.
func debug_join(scheme_id: StringName, forced_slot: int = -1) -> int:
	_refresh_available()
	var scheme: InputScheme = null
	for candidate in _available:
		if candidate.id == scheme_id:
			scheme = candidate
			break
	if scheme == null or _slot_of_scheme_id.has(scheme.id):
		return -1
	if _is_family_assigned(scheme.family):
		return -1
	var slot := forced_slot
	if slot < 0:
		slot = _first_free_slot()
	if slot < 0 or slot >= _max_players or _scheme_by_slot.has(slot):
		return -1
	_assign(slot, scheme)
	return slot


func _assign(slot: int, scheme: InputScheme) -> void:
	_scheme_by_slot[slot] = scheme
	_slot_of_scheme_id[scheme.id] = slot
	player_joined.emit(slot, scheme)


func _remove_slot(slot: int, compact: bool = true) -> void:
	var scheme := _scheme_by_slot.get(slot) as InputScheme
	if scheme == null:
		return
	_scheme_by_slot.erase(slot)
	_slot_of_scheme_id.erase(scheme.id)
	if slot >= 0 and slot < _intents.size():
		_intents[slot].clear()
	player_left.emit(slot, scheme)
	if compact:
		_compact_above(slot)


## Slides every player above `slot` down one seat so the joined players always
## fill slots 0..n-1 (P3 becomes the new P2 when P2 leaves).
func _compact_above(slot: int) -> void:
	for higher in range(maxi(slot + 1, 0), _max_players):
		var moving := _scheme_by_slot.get(higher) as InputScheme
		if moving == null:
			continue
		var target := higher - 1
		_scheme_by_slot.erase(higher)
		_scheme_by_slot[target] = moving
		_slot_of_scheme_id[moving.id] = target
		if _intents.size() > higher:
			_intents[higher].clear()
		if _intent_overrides.has(higher):
			_intent_overrides[target] = _intent_overrides[higher]
			_intent_overrides.erase(higher)
		player_moved.emit(higher, target, moving)


func _first_free_slot() -> int:
	for slot in _max_players:
		if not _scheme_by_slot.has(slot):
			return slot
	return -1


func _is_family_assigned(family: StringName) -> bool:
	for slot: int in _scheme_by_slot.keys():
		var scheme := _scheme_by_slot[slot] as InputScheme
		if scheme != null and scheme.family == family:
			return true
	return false


func _previous_state_for(scheme_id: StringName) -> RawDeviceState:
	var previous: RawDeviceState = _previous_raw.get(scheme_id) as RawDeviceState
	if previous == null:
		previous = RawDeviceState.new()
		_previous_raw[scheme_id] = previous
	return previous


func _refresh_available() -> void:
	_available.clear()
	for scheme in _catalog.schemes:
		if scheme != null and scheme.button_setup == _button_setup:
			_available.append(scheme)
	if _catalog.gamepad_for(_button_setup) == null:
		return
	var connected_pads := Input.get_connected_joypads()
	connected_pads.sort()
	var counted := 0
	for device in connected_pads:
		if counted >= _catalog.max_gamepads:
			break
		counted += 1
		_available.append(_pad_scheme_for(device))


func _pad_scheme_for(device: int) -> InputScheme:
	var cache_key := "%d:%d" % [device, _button_setup]
	var cached: InputScheme = _pad_cache.get(cache_key) as InputScheme
	if cached != null:
		return cached
	var template := _catalog.gamepad_for(_button_setup)
	if template == null:
		return null
	var scheme := template.duplicate() as InputScheme
	scheme.id = StringName("gamepad-%d" % device)
	scheme.family = StringName("gamepad-%d" % device)
	scheme.label = "%s %d" % [template.label, device + 1]
	scheme.device_kind = InputScheme.DeviceKind.GAMEPAD
	scheme.device_index = device
	scheme.button_setup = _button_setup
	_pad_cache[cache_key] = scheme
	return scheme


func _is_start_held() -> bool:
	if _catalog == null:
		return false
	if Input.is_key_pressed(_catalog.start_key):
		return true
	for device in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(device, _catalog.start_joy_button):
			return true
	return false
