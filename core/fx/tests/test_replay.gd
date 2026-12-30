extends TestKit
## Replay tapes: recording PlayerIntent streams, JSON round trip, playback
## through InputHub overrides, slot changes, seed helper and bad-file handling.

const TEMP_TAPE := "user://test-replay-tmp.replay"
const TEMP_DIR := "user://test-replay-dir"


func _make_hub() -> InputHub:
	var hub := InputHub.new()
	track(hub)
	hub.configure(InputCatalog.load_default(), 4)
	return hub


func _make_recorder() -> Replay.Recorder:
	var rec := Replay.Recorder.new()
	track(rec)
	rec.set_physics_process(false)
	return rec


func _make_pilot() -> Replay.Pilot:
	var pilot := Replay.Pilot.new()
	track(pilot)
	pilot.set_physics_process(false)
	return pilot


func _remove_temp() -> void:
	if FileAccess.file_exists(TEMP_TAPE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_TAPE))
	ReplayExport.remove_dir(TEMP_DIR)


func test_tape_round_trip_save_and_load() -> void:
	_remove_temp()
	var tape := Replay.Tape.new()
	tape.game = "Kickback"
	tape.scene = "arcade"
	tape.ruleset = "kickback"
	tape.seed_value = 12345
	tape.tick_rate = 60
	tape.seats = [{"slot": 0, "family": &"kb-left", "device_kind": 0, "device_index": 0}]
	var intent := PlayerIntent.new()
	intent.slot = 0
	intent.move_x = 0.5
	intent.move_y = -0.25
	intent.jump_pressed = true
	intent.jump_held = true
	intent.dash_pressed = false
	intent.grab_pressed = true
	intent.throw_released = true
	intent.dash_is_throw = false
	intent.has_aim_stick = true
	intent.aim_x = 0.75
	intent.aim_y = -0.5
	intent.pointer_aim = true
	intent.pointer_vector = Vector2(640.0, 360.0)
	tape.frames.append([Replay.encode_intent(intent)])
	tape.frames.append([Replay.encode_intent(PlayerIntent.new())])
	assert_true(tape.save(TEMP_TAPE), "a tape saves to a user:// file")
	var loaded := Replay.Tape.load_file(TEMP_TAPE)
	assert_true(loaded != null, "the saved tape loads again")
	if loaded == null:
		_remove_temp()
		return
	assert_eq(loaded.game, "Kickback")
	assert_eq(loaded.scene, "arcade")
	assert_eq(loaded.ruleset, "kickback")
	assert_eq(loaded.seed_value, 12345)
	assert_eq(loaded.tick_rate, 60)
	assert_eq(loaded.tick_count(), 2)
	assert_eq(loaded.row_count(), 2)
	assert_almost(loaded.duration(), 2.0 / 60.0, 0.0001)
	assert_eq(loaded.seats.size(), 1)
	assert_eq(loaded.slots_at(0), [0], "slot list comes back from the rows")
	assert_eq(loaded.slots_at(9), [], "out-of-range ticks have no slots")
	var decoded := PlayerIntent.new()
	Replay.decode_row(loaded.frames[0][0], decoded)
	assert_eq(Replay.encode_intent(decoded), Replay.encode_intent(intent), "every intent field survives the round trip")
	Replay.decode_row(loaded.frames[1][0], decoded)
	assert_eq(decoded.move_x, 0.0, "the next row replaces the previous values")
	assert_false(decoded.jump_pressed)
	assert_true(decoded.dash_is_throw, "flags come from the row, not the old buffer")
	_remove_temp()


func test_recorder_and_playback_reproduce_intents() -> void:
	var hub := _make_hub()
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_eq(hub.debug_join(&"kb-right"), 1)
	var rec := _make_recorder()
	rec.begin(hub, {"scene": "unit", "ruleset": "rt", "seed": 77})
	assert_eq(rec.tape.tick_rate, Engine.physics_ticks_per_second, "the tape stores the physics tick rate")
	var p1 := PlayerIntent.new()
	p1.slot = 0
	var p2 := PlayerIntent.new()
	p2.slot = 1
	hub.debug_set_intent_override(0, p1, true)
	hub.debug_set_intent_override(1, p2, true)
	var sent: Array = []
	for tick in 12:
		p1.clear()
		p2.clear()
		p1.move_x = 0.5 if tick % 2 == 0 else -0.5
		p1.jump_pressed = tick == 2
		p1.jump_held = tick >= 2 and tick < 5
		p1.throw_released = tick == 7
		p2.aim_x = 0.75
		p2.has_aim_stick = true
		p2.dash_pressed = tick == 3
		p2.dash_held = tick >= 3 and tick < 6
		hub.poll()
		rec.sample()
		sent.append([Replay.encode_intent(hub.intent_for_slot(0)), Replay.encode_intent(hub.intent_for_slot(1))])
	var tape := rec.finish()
	assert_true(tape != null)
	assert_false(rec.active, "finishing stops the recorder")
	assert_eq(tape.tick_count(), 12)
	assert_eq(tape.row_count(), 24)
	assert_eq(tape.seed_value, 77)
	assert_eq(tape.scene, "unit")
	assert_eq(tape.slots_at(0), [0, 1])
	assert_true(int(tape.frames[2][0][5]) != 0, "the jump press edge is recorded")
	assert_true(int(tape.frames[3][0][5]) != 0, "the jump hold is recorded")
	var hub2 := _make_hub()
	var pilot := _make_pilot()
	var finished_count: Array[int] = [0]
	pilot.finished.connect(func() -> void: finished_count[0] += 1)
	pilot.setup(tape, hub2)
	assert_true(pilot.start(), "the pilot starts")
	assert_eq(hub2.assigned_slots(), [0, 1], "recorded seats are restored on an empty hub")
	for tick in 12:
		assert_true(pilot.step(), "tape tick %d plays" % tick)
		hub2.poll()
		assert_eq(Replay.encode_intent(hub2.intent_for_slot(0)), sent[tick][0], "slot 0 intent matches on tick %d" % tick)
		assert_eq(Replay.encode_intent(hub2.intent_for_slot(1)), sent[tick][1], "slot 1 intent matches on tick %d" % tick)
	assert_false(pilot.step(), "the tape ends after its last tick")
	assert_false(pilot.active)
	assert_eq(finished_count[0], 1, "finished fires once")
	hub2.poll()
	assert_eq(hub2.intent_for_slot(0).move_x, 0.0, "the override is released after the tape ends")
	assert_false(hub2.intent_for_slot(0).jump_pressed)


func test_slots_joining_and_leaving_are_tracked() -> void:
	var hub := _make_hub()
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_eq(hub.debug_join(&"kb-right"), 1)
	var a := PlayerIntent.new()
	a.slot = 0
	a.move_x = 0.5
	var b := PlayerIntent.new()
	b.slot = 1
	b.move_x = -0.5
	var tape := Replay.Tape.new()
	tape.tick_rate = 60
	tape.frames.append([Replay.encode_intent(a), Replay.encode_intent(b)])
	tape.frames.append([Replay.encode_intent(a)])
	tape.frames.append([])
	var pilot := _make_pilot()
	pilot.setup(tape, hub, false, false)
	pilot.start()
	assert_true(pilot.step())
	hub.poll()
	assert_eq(hub.intent_for_slot(0).move_x, 0.5)
	assert_eq(hub.intent_for_slot(1).move_x, -0.5)
	assert_true(pilot.step())
	hub.poll()
	assert_eq(hub.intent_for_slot(0).move_x, 0.5)
	assert_eq(hub.intent_for_slot(1).move_x, 0.0, "a slot missing from the frame loses its override")
	assert_true(pilot.step())
	hub.poll()
	assert_eq(hub.intent_for_slot(0).move_x, 0.0, "an empty frame releases every override")
	pilot.loop = true
	assert_true(pilot.step(), "looping wraps to the first tick")
	assert_true(pilot.active)
	hub.poll()
	assert_eq(hub.intent_for_slot(1).move_x, -0.5)
	# Recorder side: seats appearing and disappearing change the per-tick rows.
	var hub2 := _make_hub()
	var rec := _make_recorder()
	assert_eq(hub2.debug_join(&"kb-left"), 0)
	rec.begin(hub2)
	hub2.poll()
	rec.sample()
	assert_eq(hub2.debug_join(&"kb-right"), 1)
	hub2.poll()
	rec.sample()
	hub2.leave_slot(0)
	hub2.poll()
	rec.sample()
	var recorded := rec.finish()
	assert_eq(recorded.tick_count(), 3)
	assert_eq(recorded.slots_at(0), [0])
	assert_eq(recorded.slots_at(1), [0, 1])
	assert_eq(recorded.slots_at(2), [0], "after a seat leaves only the remaining slot is sampled")
	assert_eq(recorded.seats.size(), 1, "the final seat snapshot holds the remaining seat")


func test_missing_and_corrupt_tapes_return_null() -> void:
	assert_true(Replay.Tape.load_file("user://no-such-replay-file.replay") == null)
	var garbage := "user://test-replay-garbage.replay"
	var file := FileAccess.open(garbage, FileAccess.WRITE)
	file.store_string("not json {{{")
	file.close()
	assert_true(Replay.Tape.load_file(garbage) == null, "unparseable text gives null")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(garbage))
	assert_true(Replay.Tape.from_dict(null) == null)
	assert_true(Replay.Tape.from_dict("text") == null)
	assert_true(Replay.Tape.from_dict({"format": "other", "version": 1, "tick_rate": 60, "frames": []}) == null)
	assert_true(Replay.Tape.from_dict({"format": "giveandgo-replay", "version": 99, "tick_rate": 60, "frames": []}) == null)
	assert_true(Replay.Tape.from_dict({"format": "giveandgo-replay", "version": 1, "tick_rate": 0, "frames": []}) == null)
	assert_true(Replay.Tape.from_dict({"format": "giveandgo-replay", "version": 1, "tick_rate": 60, "frames": "nope"}) == null)
	assert_true(Replay.Tape.from_dict({"format": "giveandgo-replay", "version": 1, "tick_rate": 60, "frames": [[[0, 1, 2]]]}) == null, "a short row is rejected")
	var empty := Replay.Tape.from_dict({"format": "giveandgo-replay", "version": 1, "tick_rate": 60, "frames": []})
	assert_true(empty != null, "an empty valid tape loads")
	if empty != null:
		assert_eq(empty.tick_count(), 0)
		assert_eq(empty.slots_at(0), [])
	var pilot := _make_pilot()
	pilot.setup(empty, _make_hub())
	pilot.start()
	assert_false(pilot.step(), "playing an empty tape ends at once")
	assert_false(pilot.active)


func test_seed_helper_and_tape_records_seed() -> void:
	var profile := TuningStore.load_default()
	var stage := GameStage.new()
	track(stage)
	stage.setup(profile, InputCatalog.load_default())
	Replay.apply_seed(stage, 4242)
	assert_eq(stage.rng.seed, 4242, "apply_seed seeds the stage RNG")
	var rec := _make_recorder()
	rec.begin(stage.input_hub, {"seed": 4242})
	assert_eq(rec.finish().seed_value, 4242, "the tape stores the RNG seed")


func test_resolve_path_folder_creation_and_size() -> void:
	assert_eq(Replay.resolve_path("arcade"), "user://replays/arcade.replay")
	assert_eq(Replay.resolve_path("arcade.replay", "user://x"), "user://x/arcade.replay")
	assert_eq(Replay.resolve_path("res://giveandgo-engine/docs/media/replays/a.replay", "user://x"), "res://giveandgo-engine/docs/media/replays/a.replay")
	assert_eq(Replay.resolve_path("C:/tmp/a.replay", "user://x"), "C:/tmp/a.replay")
	_remove_temp()
	var tape := Replay.Tape.new()
	tape.tick_rate = 120
	var p := PlayerIntent.new()
	p.slot = 0
	p.move_x = 0.5
	p.jump_held = true
	var q := PlayerIntent.new()
	q.slot = 1
	q.move_x = -0.25
	for _tick in 120:
		tape.frames.append([Replay.encode_intent(p), Replay.encode_intent(q)])
	var text := JSON.stringify(tape.to_dict())
	assert_true(text.length() < 60000, "120 ticks x 2 slots stays compact (%d bytes)" % text.length())
	assert_eq(tape.row_count(), 240, "row count is ticks x slots")
	var nested := TEMP_DIR.path_join("sub").path_join("tape.replay")
	assert_true(tape.save(nested), "saving creates missing folders")
	var loaded := Replay.Tape.load_file(nested)
	assert_true(loaded != null, "the nested tape loads")
	if loaded != null:
		assert_eq(loaded.tick_count(), 120, "the loaded nested tape keeps its ticks")
		assert_eq(loaded.slots_at(119), [0, 1], "slots come back from the nested tape")
	_remove_temp()
