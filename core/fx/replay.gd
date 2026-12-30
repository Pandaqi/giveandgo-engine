class_name Replay
extends RefCounted
## Replay tapes: deterministic recordings of the PlayerIntent stream. A tape
## stores every physics tick's intents for the joined seats (slot + all
## PlayerIntent fields, packed into one short row per active player), the seat
## snapshot and the RNG seed, as JSON text with the `.replay` extension.
##
##   var rec := Replay.Recorder.new()          # add to the tree (runs last)
##   rec.begin(stage.input_hub, {"scene": "arcade", "seed": 7})
##   ... play ...                              # rec.finish() -> Replay.Tape
##   var pilot := Replay.Pilot.new()           # add to the tree (runs first)
##   pilot.setup(tape, stage.input_hub)
##   pilot.start()                             # restores seats, feeds intents
##   Replay.apply_seed(stage, tape.seed_value)
##
## Playback feeds the recorded intents through InputHub.debug_set_intent_override
## so modes receive them exactly like a live device or a scripted pilot. Modes
## that use randomness must use stage.rng (seeded through Replay.apply_seed) to
## reproduce a recorded run.

const FORMAT_VERSION := 1
const FORMAT_NAME := "giveandgo-replay"
const EXTENSION := ".replay"
const DEFAULT_FOLDER := "user://replays"
## PlayerIntent bool fields packed into a bitfield, in bit order.
const FLAG_FIELDS: Array[StringName] = [
	&"jump_pressed", &"jump_held", &"dash_pressed", &"dash_held",
	&"grab_pressed", &"grab_held", &"throw_pressed", &"throw_held",
	&"throw_released", &"dash_is_throw", &"has_aim_stick", &"pointer_aim",
]
## Row layout: slot, move_x, move_y, aim_x, aim_y, flags, pointer_x, pointer_y.
const ROW_WIDTH := 8


## Seeds a GameStage's RNG from a tape so playback rolls the same random
## numbers. `stage` is typed Object so core/fx stays free of stage imports.
static func apply_seed(stage: Object, seed_value: int) -> void:
	if stage != null and seed_value != 0 and stage.has_method(&"seed_rng"):
		stage.call(&"seed_rng", seed_value)


## Turns a replay name or path into a full path: names get EXTENSION and the
## folder (DEFAULT_FOLDER when empty); paths with a slash, res:// or user://
## are used as given.
static func resolve_path(text: String, folder: String = "") -> String:
	if text.begins_with("res://") or text.begins_with("user://") or text.contains("/") or text.contains("\\"):
		return text
	var base := folder if not folder.is_empty() else DEFAULT_FOLDER
	var file_name := text if text.ends_with(EXTENSION) else text + EXTENSION
	return base.path_join(file_name)


## Packs one intent into a tape row (floats rounded to keep tapes small).
static func encode_intent(intent: PlayerIntent) -> Array:
	var flags := 0
	for index in FLAG_FIELDS.size():
		if bool(intent.get(FLAG_FIELDS[index])):
			flags |= 1 << index
	return [
		intent.slot,
		snappedf(intent.move_x, 0.001), snappedf(intent.move_y, 0.001),
		snappedf(intent.aim_x, 0.001), snappedf(intent.aim_y, 0.001),
		flags,
		snappedf(intent.pointer_vector.x, 0.1), snappedf(intent.pointer_vector.y, 0.1),
	]


## Writes a tape row back into an existing PlayerIntent buffer.
static func decode_row(row: Array, intent: PlayerIntent) -> void:
	intent.slot = int(row[0])
	intent.move_x = float(row[1])
	intent.move_y = float(row[2])
	intent.aim_x = float(row[3])
	intent.aim_y = float(row[4])
	var flags := int(row[5])
	for index in FLAG_FIELDS.size():
		intent.set(FLAG_FIELDS[index], (flags & (1 << index)) != 0)
	intent.pointer_vector = Vector2(float(row[6]), float(row[7]))


## One recorded session: metadata, seats and per-tick intent rows.
class Tape:
	extends RefCounted

	var version: int = Replay.FORMAT_VERSION
	var game: String = ""
	var scene: String = ""
	var ruleset: String = ""
	var seed_value: int = 0
	var tick_rate: int = 60
	var seats: Array = []
	## One entry per tick; each tick is an Array of intent rows (see Replay).
	var frames: Array = []

	func tick_count() -> int:
		return frames.size()

	func duration() -> float:
		return float(frames.size()) / float(maxi(tick_rate, 1))

	func row_count() -> int:
		var total := 0
		for frame: Variant in frames:
			if frame is Array:
				total += (frame as Array).size()
		return total

	## Slots that had an intent row on `tick` (empty when out of range).
	func slots_at(tick: int) -> Array[int]:
		var out: Array[int] = []
		if tick < 0 or tick >= frames.size():
			return out
		for row: Variant in frames[tick] as Array:
			if row is Array and not (row as Array).is_empty():
				out.append(int((row as Array)[0]))
		return out

	func summary() -> String:
		return "%d ticks @ %d Hz (%.2fs), %d rows" % [tick_count(), tick_rate, duration(), row_count()]

	func to_dict() -> Dictionary:
		return {
			"format": Replay.FORMAT_NAME,
			"version": version,
			"game": game,
			"scene": scene,
			"ruleset": ruleset,
			"seed": seed_value,
			"tick_rate": tick_rate,
			"seats": seats.duplicate(true),
			"frames": frames.duplicate(true),
		}

	## Builds a tape from parsed JSON data; null when it is not a valid tape.
	static func from_dict(data: Variant) -> Replay.Tape:
		if not (data is Dictionary):
			return null
		var dict := data as Dictionary
		if str(dict.get("format", "")) != Replay.FORMAT_NAME:
			return null
		var version_number := int(dict.get("version", 0))
		if version_number < 1 or version_number > Replay.FORMAT_VERSION:
			return null
		var rate := int(dict.get("tick_rate", 0))
		if rate <= 0:
			return null
		var raw_frames: Variant = dict.get("frames", null)
		if not (raw_frames is Array):
			return null
		var tape := Replay.Tape.new()
		tape.version = version_number
		tape.game = str(dict.get("game", ""))
		tape.scene = str(dict.get("scene", ""))
		tape.ruleset = str(dict.get("ruleset", ""))
		tape.seed_value = int(dict.get("seed", 0))
		tape.tick_rate = rate
		var raw_seats: Variant = dict.get("seats", null)
		if raw_seats is Array:
			tape.seats = (raw_seats as Array).duplicate(true)
		for raw_frame: Variant in raw_frames as Array:
			if not (raw_frame is Array):
				return null
			var frame: Array = []
			for raw_row: Variant in raw_frame as Array:
				if not (raw_row is Array):
					return null
				var row := raw_row as Array
				if row.size() < Replay.ROW_WIDTH:
					return null
				frame.append(row.duplicate())
			tape.frames.append(frame)
		return tape

	## Writes the tape as JSON text, creating the folder when needed.
	func save(path: String) -> bool:
		if path.is_empty():
			return false
		var folder := path.get_base_dir()
		if not folder.is_empty() and not DirAccess.dir_exists_absolute(folder):
			var error := DirAccess.make_dir_recursive_absolute(folder)
			if error != OK and error != ERR_ALREADY_EXISTS:
				return false
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return false
		file.store_string(JSON.stringify(to_dict()))
		file.close()
		return true

	## Loads a tape from disk; null when missing, unreadable or invalid.
	static func load_file(path: String) -> Replay.Tape:
		if path.is_empty() or not FileAccess.file_exists(path):
			return null
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return null
		var text := file.get_as_text()
		file.close()
		var json := JSON.new()
		if json.parse(text) != OK:
			return null
		return Replay.Tape.from_dict(json.data)


## Records the hub's intents once per physics tick. Add it to the scene tree
## with a high physics priority so it samples after the stage polled its hub.
class Recorder:
	extends Node

	var hub: InputHub
	var tape: Replay.Tape
	var active: bool = false

	func _init() -> void:
		process_physics_priority = 100

	func _physics_process(_delta: float) -> void:
		if active:
			sample()

	## Starts a new tape. `info` accepts scene, ruleset, game and seed.
	func begin(target_hub: InputHub, info: Dictionary = {}) -> void:
		hub = target_hub
		tape = Replay.Tape.new()
		tape.game = str(info.get("game", str(ProjectSettings.get_setting("application/config/name", ""))))
		tape.scene = str(info.get("scene", ""))
		tape.ruleset = str(info.get("ruleset", ""))
		tape.seed_value = int(info.get("seed", 0))
		tape.tick_rate = maxi(Engine.physics_ticks_per_second, 1)
		tape.seats = hub.export_schemes() if hub != null else []
		tape.frames = []
		active = true

	## Appends one frame with a row for every seat joined right now.
	func sample() -> void:
		if not active or hub == null or tape == null:
			return
		var frame: Array = []
		for slot: int in hub.assigned_slots():
			var intent := hub.intent_for_slot(slot)
			if intent != null:
				frame.append(Replay.encode_intent(intent))
		tape.frames.append(frame)

	## Stops recording and returns the tape (with the final seat snapshot).
	func finish() -> Replay.Tape:
		active = false
		if tape == null:
			return null
		if hub != null and hub.joined_count() > 0:
			tape.seats = hub.export_schemes()
		return tape


## Feeds a saved tape back into an InputHub tick by tick. Add it to the scene
## tree with a low physics priority so the overrides are in place before the
## stage polls. Emits `finished` when the tape ends (never while looping).
class Pilot:
	extends Node
	signal finished()

	var tape: Replay.Tape
	var hub: InputHub
	var active: bool = false
	## Restart from tick 0 when the tape ends instead of finishing.
	var loop: bool = false
	## Restore the recorded seats into an empty hub when playback starts.
	var auto_join: bool = true
	var tick: int = 0

	var _buffers: Dictionary = {}
	var _last_slots: Array[int] = []

	func _init() -> void:
		process_physics_priority = -100

	func setup(p_tape: Replay.Tape, p_hub: InputHub, p_loop: bool = false, p_auto_join: bool = true) -> void:
		tape = p_tape
		hub = p_hub
		loop = p_loop
		auto_join = p_auto_join
		tick = 0
		_buffers.clear()
		_last_slots.clear()

	func _physics_process(_delta: float) -> void:
		if active:
			step()

	## Restores the recorded seats (when the hub is empty) and arms the pilot.
	func start() -> bool:
		if tape == null or hub == null:
			return false
		if auto_join and hub.joined_count() == 0 and not tape.seats.is_empty():
			hub.restore_schemes(tape.seats)
		tick = 0
		_last_slots.clear()
		active = true
		return true

	## Advances one tape tick. Returns false when the tape ended (and not looping).
	func step() -> bool:
		if tape == null or hub == null or tape.frames.is_empty():
			finish()
			return false
		if tick >= tape.frames.size():
			if loop:
				tick = 0
			else:
				finish()
				return false
		apply_frame(tick)
		tick += 1
		return true

	## Feeds the intents of tape frame `index` into the hub as slot overrides.
	func apply_frame(index: int) -> void:
		var frame := tape.frames[index] as Array
		var present: Array[int] = []
		for row: Variant in frame:
			var values := row as Array
			var slot := int(values[0])
			present.append(slot)
			var intent := _buffer_for(slot)
			Replay.decode_row(values, intent)
			hub.debug_set_intent_override(slot, intent, true)
		for slot: int in _last_slots:
			if not present.has(slot):
				hub.debug_set_intent_override(slot, null, false)
		_last_slots = present

	## Drops every override this pilot installed.
	func release() -> void:
		if hub != null:
			for slot: int in _last_slots:
				hub.debug_set_intent_override(slot, null, false)
		_last_slots.clear()

	## Stops playback, releases the overrides and emits `finished` once.
	func finish() -> void:
		if not active:
			return
		active = false
		release()
		finished.emit()

	func _buffer_for(slot: int) -> PlayerIntent:
		var intent := _buffers.get(slot) as PlayerIntent
		if intent == null:
			intent = PlayerIntent.new()
			intent.slot = slot
			_buffers[slot] = intent
		return intent
