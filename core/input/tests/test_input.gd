extends TestKit
## Input hub slots, families and leaving.

func _make_hub(max_players: int = 4) -> InputHub:
	var hub := InputHub.new()
	track(hub)
	hub.configure(InputCatalog.load_default(), max_players)
	return hub


func test_catalog_has_keyboard_schemes() -> void:
	var catalog := InputCatalog.load_default()
	assert_true(catalog != null, "catalog loads")
	if catalog == null:
		return
	var ids: Array[StringName] = []
	for scheme in catalog.schemes:
		if scheme != null:
			ids.append(scheme.id)
	assert_true(ids.has(&"kb-left"), "kb-left scheme exists")
	assert_true(ids.has(&"kb-right"), "kb-right scheme exists")
	assert_true(ids.has(&"kb-mouse"), "kb-mouse scheme exists")


func test_debug_join_assigns_slots_and_families() -> void:
	var hub := _make_hub()
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_eq(hub.debug_join(&"kb-mouse"), -1, "kb-mouse shares the kb-left family")
	assert_eq(hub.debug_join(&"kb-right"), 1)
	assert_eq(hub.debug_join(&"kb-left"), -1, "already assigned")
	assert_eq(hub.joined_count(), 2)
	var slots := hub.assigned_slots()
	assert_eq(slots, [0, 1])
	assert_true(hub.scheme_for_slot(0) != null)
	assert_eq(hub.scheme_for_slot(0).id, &"kb-left")
	assert_true(hub.intent_for_slot(0) != null, "assigned slot has an intent")
	assert_true(hub.intent_for_slot(3) != null, "every slot index has an intent buffer")


func test_leave_slot_frees_scheme() -> void:
	var hub := _make_hub(2)
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_true(hub.leave_slot(0), "leaving an occupied slot returns true")
	assert_eq(hub.joined_count(), 0)
	assert_eq(hub.debug_join(&"kb-left"), 0, "scheme can join again after leaving")
	assert_false(hub.leave_slot(1), "leaving an empty slot returns false")


func test_leaving_switch_gates_leave_requests() -> void:
	var hub := _make_hub()
	assert_true(hub.is_leaving_enabled(), "leaving is allowed by default")
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_eq(hub.debug_join(&"kb-right"), 1)
	hub.set_leaving_enabled(false)
	assert_false(hub.leave_slot(0), "a leave request is refused while the switch is off")
	assert_eq(hub.joined_count(), 2, "every seat keeps its player")
	assert_eq(hub.assigned_slots(), [0, 1])
	hub.set_leaving_enabled(true)
	assert_true(hub.leave_slot(0), "the same leave works when the switch is back on")
	assert_eq(hub.assigned_slots(), [0], "the higher seat slides down as usual")


func test_max_players_limits_slots() -> void:
	var hub := _make_hub(1)
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_eq(hub.debug_join(&"kb-right"), -1, "no free slot above the limit")
	hub.set_max_players(4)
	assert_true(hub.max_players() >= 1)


func _scheme(catalog: InputCatalog, id: StringName) -> InputScheme:
	for scheme in catalog.schemes:
		if scheme != null and scheme.id == id:
			return scheme
	return null


func _actions(scheme: InputScheme) -> Array:
	var actions: Array = []
	for binding in scheme.key_bindings:
		if binding != null and not actions.has(binding.action):
			actions.append(binding.action)
	for binding in scheme.mouse_bindings:
		if binding != null and not actions.has(binding.action):
			actions.append(binding.action)
	return actions


func test_catalog_has_three_button_setups_per_family() -> void:
	var catalog := InputCatalog.load_default()
	assert_true(catalog != null, "catalog loads")
	if catalog == null:
		return
	for setup: int in [2, 3, 4]:
		assert_true(catalog.gamepad_for(setup) != null, "gamepad template for %d buttons" % setup)
		assert_eq(catalog.gamepad_for(setup).button_setup if catalog.gamepad_for(setup) != null else -1, setup)
		var count := 0
		for scheme in catalog.schemes:
			if scheme != null and scheme.button_setup == setup:
				count += 1
		assert_eq(count, 3, "three keyboard schemes for the %d-button setup" % setup)
	var two := _scheme(catalog, &"kb-left")
	var three := _scheme(catalog, &"kb-left-3")
	var four := _scheme(catalog, &"kb-left-4")
	assert_true(two != null and three != null and four != null, "kb-left has 2, 3 and 4 button variants")
	if two == null or three == null or four == null:
		return
	assert_false(_actions(two).has(InputAction.Kind.THROW), "2-button setup throws with DASH")
	assert_true(_actions(three).has(InputAction.Kind.DASH) and _actions(three).has(InputAction.Kind.THROW), "3-button setup separates DASH and THROW/GRAB")
	assert_false(_actions(three).has(InputAction.Kind.GRAB), "3-button setup shares one throw/grab button")
	assert_true(_actions(four).has(InputAction.Kind.GRAB) and _actions(four).has(InputAction.Kind.THROW), "4-button setup has separate GRAB and THROW")
	for setup: int in [2, 3, 4]:
		var families: Dictionary = {}
		for scheme in catalog.schemes:
			if scheme != null and scheme.button_setup == setup:
				families[scheme.family] = int(families.get(scheme.family, 0)) + 1
		assert_eq(int(families.get(&"kb-left", 0)), 2, "kb-left family has keyboard and mouse variants for %d buttons" % setup)
		assert_eq(int(families.get(&"kb-right", 0)), 1, "kb-right family has one variant for %d buttons" % setup)
	assert_eq(_scheme(catalog, &"kb-mouse-4").family, &"kb-left", "kb-mouse stays in the kb-left family in every setup")


func test_button_setup_switches_joined_players_live() -> void:
	var hub := _make_hub()
	assert_eq(hub.debug_join(&"kb-left"), 0)
	hub.set_button_setup(3)
	assert_eq(hub.button_setup(), 3)
	assert_eq(hub.scheme_for_slot(0).id, &"kb-left-3", "joined player moves to the 3-button scheme of the same family")
	assert_eq(hub.debug_join(&"kb-right-3"), 1, "new joins use the selected setup")
	assert_eq(hub.debug_join(&"kb-right"), -1, "2-button schemes are not available while 3-button is selected")
	hub.set_button_setup(4)
	assert_eq(hub.scheme_for_slot(0).id, &"kb-left-4")
	assert_eq(hub.scheme_for_slot(1).id, &"kb-right-4")
	hub.set_button_setup(2)
	assert_eq(hub.scheme_for_slot(0).id, &"kb-left")
	assert_eq(hub.scheme_for_slot(1).id, &"kb-right")


func test_seats_compact_when_a_lower_player_leaves() -> void:
	var catalog := InputCatalog.load_default()
	var template := _scheme(catalog, &"kb-right")
	assert_true(template != null)
	if template == null:
		return
	var extra := template.duplicate() as InputScheme
	extra.id = &"extra-a"
	extra.family = &"extra-a"
	extra.label = "Extra A"
	catalog.schemes.append(extra)
	var hub := InputHub.new()
	track(hub)
	hub.configure(catalog, 4)
	assert_eq(hub.debug_join(&"kb-left"), 0, "P1")
	assert_eq(hub.debug_join(&"kb-right"), 1, "P2")
	assert_eq(hub.debug_join(&"extra-a"), 2, "P3")
	var events: Array[String] = []
	hub.player_left.connect(func(slot: int, _input_scheme: InputScheme) -> void: events.append("left:%d" % slot))
	hub.player_moved.connect(func(from_slot: int, to_slot: int, scheme: InputScheme) -> void: events.append("moved:%d>%d:%s" % [from_slot, to_slot, scheme.id]))
	assert_true(hub.leave_slot(1), "P2 leaves")
	assert_eq(hub.assigned_slots(), [0, 1], "seats stay compact: P3 became the new P2")
	assert_eq(hub.scheme_for_slot(1).id, &"extra-a", "P3's device keeps playing in its new seat")
	assert_true(hub.scheme_for_slot(2) == null, "the old top seat is free")
	assert_eq(events, ["left:1", "moved:2>1:extra-a"] as Array[String], "listeners hear left first, then moved")
	assert_eq(hub.debug_join(&"kb-right"), 2, "P2's device can rejoin in the free top seat")
	assert_true(hub.leave_slot(0), "P1 leaves")
	assert_eq(hub.assigned_slots(), [0, 1], "everyone above the gap slides down one seat")
	assert_eq(hub.scheme_for_slot(0).id, &"extra-a", "P3 is now P1")
	assert_eq(hub.scheme_for_slot(1).id, &"kb-right", "the rejoined player moved from slot 2 to 1")
	assert_true(hub.leave_slot(0))
	assert_eq(hub.assigned_slots(), [0])
	assert_eq(hub.scheme_for_slot(0).id, &"kb-right", "alone means slot 0, never P2 alone")


func test_joining_switch_blocks_hot_join_but_keeps_seated_players() -> void:
	var hub := _make_hub()
	assert_false(hub.unassigned_schemes().is_empty(), "free devices are offered by default")
	hub.set_joining_enabled(false)
	assert_false(hub.is_joining_enabled())
	assert_true(hub.unassigned_schemes().is_empty(), "no free device is offered for hot-join while joining is disabled")
	assert_eq(hub.debug_join(&"kb-left"), 0, "tests can still seat a player directly")
	hub.poll({})
	assert_eq(hub.joined_count(), 1, "a seated player keeps playing while joining is off")
	hub.set_joining_enabled(true)
	var offered := false
	for scheme in hub.unassigned_schemes():
		if scheme != null and scheme.family == &"kb-right":
			offered = true
	assert_true(offered, "the free kb-right device is offered again once joining is on")


func test_three_button_intent_mirrors_grab_and_throw() -> void:
	var scheme := _scheme(InputCatalog.load_default(), &"kb-left-3")
	assert_true(scheme != null)
	if scheme == null:
		return
	var previous := RawDeviceState.new()
	var current := RawDeviceState.new()
	current.connected = true
	var intent := PlayerIntent.new()
	DeviceReader.write_intent(scheme, previous, current, Vector2.ZERO, false, intent)
	assert_false(intent.dash_is_throw, "3-button setup has a separate throw button")
	current.throw_held = true
	current.move_y = -1.0
	DeviceReader.write_intent(scheme, previous, current, Vector2.ZERO, false, intent)
	assert_true(intent.throw_pressed and intent.grab_pressed, "the throw/grab button grabs on press and starts a throw")
	assert_almost(intent.move_y, -1.0, 0.001, "up/down keys feed the movement/aim axis")
	previous.copy_from(current)
	current.throw_held = false
	current.move_y = 0.0
	DeviceReader.write_intent(scheme, previous, current, Vector2.ZERO, false, intent)
	assert_true(intent.throw_released, "releasing the button reports a throw release")
	assert_false(intent.throw_pressed)


func test_gamepad_right_stick_and_extra_buttons() -> void:
	var template := InputCatalog.load_default().gamepad_for(4)
	assert_true(template != null, "4-button gamepad template exists")
	if template == null:
		return
	assert_true(template.gamepad_layout.aim_x_axis == JOY_AXIS_RIGHT_X and template.gamepad_layout.aim_y_axis == JOY_AXIS_RIGHT_Y, "right stick aims")
	assert_true(template.gamepad_layout.grab_button != template.gamepad_layout.throw_button, "grab and throw use separate face buttons")
	assert_true(template.button_setup == 4)
