extends TestKit
## Keyboard/gamepad navigation of the shared menus: pause menu entries
## (selection marker, confirm, back, settings hand-off) and the results
## action row (move, confirm, wrap, mouse hover).


func _ui() -> UiTune:
	return TuningStore.load_default().ui


func test_pause_menu_navigates_and_activates_entries() -> void:
	var menu := PauseMenu.new()
	track(menu)
	menu.setup(_ui(), InputCatalog.load_default(), "Physics Lab")
	menu.set_pausable(true)
	assert_eq(menu.entry_count(), 6, "resume, restart, settings, lab, login, quit")
	var resume_count := [0]
	var settings_count := [0]
	var restart_count := [0]
	var secondary_count := [0]
	var title_count := [0]
	menu.resume_requested.connect(func() -> void: resume_count[0] += 1)
	menu.settings_requested.connect(func() -> void: settings_count[0] += 1)
	menu.restart_requested.connect(func() -> void: restart_count[0] += 1)
	menu.secondary_requested.connect(func() -> void: secondary_count[0] += 1)
	menu.title_requested.connect(func() -> void: title_count[0] += 1)
	menu.handle_nav(0, 1, true, false)
	assert_eq(menu.selected_index(), 0, "a closed pause menu ignores navigation")
	menu._open()
	assert_true(menu.is_paused())
	assert_eq(menu.selected_index(), 0, "the pause menu opens on Resume")
	menu.handle_nav(0, 1, false, false)
	assert_eq(menu.selected_index(), 1, "down moves the selection")
	menu.handle_nav(0, 1, false, false)
	assert_eq(menu.selected_index(), 2, "down again lands on Settings")
	menu.handle_nav(0, 0, true, false)
	assert_eq(settings_count[0], 1, "confirm on Settings asks the chrome to open the settings panel")
	assert_true(menu.is_paused(), "the pause menu stays open under the settings panel")
	menu.set_sub_open(true)
	menu.handle_nav(0, 1, true, false)
	assert_eq(menu.selected_index(), 2, "navigation is frozen while the settings panel is open")
	assert_eq(restart_count[0], 0)
	menu.set_sub_open(false)
	menu.handle_nav(0, -1, false, false)
	menu.handle_nav(0, -1, false, false)
	menu.handle_nav(0, -1, false, false)
	assert_eq(menu.selected_index(), 5, "moving up past Resume wraps to the last entry")
	menu.handle_nav(0, 1, false, false)
	assert_eq(menu.selected_index(), 0, "moving down past the last entry wraps to Resume")
	menu.handle_nav(0, 1, false, false)
	menu.handle_nav(0, 1, false, false)
	menu.handle_nav(0, 1, false, false)
	assert_eq(menu.selected_index(), 3, "the Physics Lab entry sits under Settings")
	menu.handle_nav(0, 0, true, false)
	assert_eq(secondary_count[0], 1, "confirm on the secondary entry (Physics Lab) fires its signal")
	assert_false(menu.is_paused(), "that action closes the pause menu")
	menu._open()
	menu.handle_nav(0, 0, false, true)
	assert_false(menu.is_paused(), "back (Esc / B) resumes")
	assert_eq(resume_count[0], 1)
	menu._open()
	menu.handle_nav(0, 1, false, false)
	menu.handle_nav(0, 1, false, false)
	menu.handle_nav(0, 0, true, false)
	assert_eq(settings_count[0], 2, "Settings opens again after the menu was reopened")
	menu.set_sub_open(true)
	menu.set_sub_open(false)
	menu._select_entry(4)
	assert_eq(menu.selected_index(), 4)
	menu.handle_nav(0, 0, true, false)
	assert_eq(title_count[0], 1, "confirm on Back to login fires title_requested")
	assert_false(menu.is_paused())


func test_pause_menu_lists_a_leave_entry_per_player_when_allowed() -> void:
	var menu := PauseMenu.new()
	track(menu)
	menu.setup(_ui(), InputCatalog.load_default(), "Ember Keep")
	menu.set_pausable(true)
	var left: Array[int] = []
	menu.leave_requested.connect(func(slot: int) -> void: left.append(slot))
	assert_true(menu.leave_slots().is_empty(), "no Leave entries while the switch is off")
	assert_eq(menu.entry_count(), 6, "default pause entries are unchanged")
	menu.set_leave_slots([0, 2])
	assert_eq(menu.leave_slots(), [0, 2] as Array[int])
	assert_eq(menu.entry_count(), 8, "one Leave entry per joined player")
	menu._open()
	menu._select_entry(5)
	menu.handle_nav(0, 0, true, false)
	assert_eq(left, [2] as Array[int], "confirm on the second Leave entry frees slot 2")
	assert_false(menu.is_paused(), "choosing Leave closes the pause menu")
	menu.set_leave_slots([])
	assert_eq(menu.entry_count(), 6, "entries are removed again when leaving locks")


func test_results_panel_action_row_moves_wraps_and_confirms() -> void:
	var panel := ResultsPanel.new()
	track(panel)
	panel.setup(_ui())
	var picked: Array[StringName] = []
	panel.action_selected.connect(func(id: StringName) -> void: picked.append(id))
	var actions: Array = [
		{"id": &"continue", "label": "WORLD MAP"},
		{"id": &"replay", "label": "REPLAY"},
		{"id": &"login", "label": "LOGIN"},
	]
	panel.open(true, "ARENA CLEARED", "Ember Keep", PackedStringArray(["P1  Kills 4"]), "R: replay · Q: login", Color.WHITE, Color.WHITE, actions)
	assert_true(panel.visible)
	assert_eq(panel.action_count(), 3)
	assert_eq(panel.selected_action(), &"continue", "the first action is selected when the screen opens")
	panel.move_selection(1)
	assert_eq(panel.selected_action(), &"replay", "right moves the selection")
	panel.move_selection(1)
	assert_eq(panel.selected_action(), &"login")
	panel.move_selection(1)
	assert_eq(panel.selected_action(), &"continue", "moving past the last action wraps")
	panel.move_selection(-1)
	assert_eq(panel.selected_action(), &"login", "moving left of the first action wraps")
	panel.move_selection(-1)
	assert_eq(panel.selected_action(), &"replay")
	panel.activate_selected()
	assert_eq(picked, [&"replay"] as Array[StringName], "confirm fires action_selected with the highlighted action")
	panel.move_selection(1)
	panel.activate_selected()
	assert_eq(picked, [&"replay", &"login"] as Array[StringName])
	# A plain win/loss screen without actions accepts no selection input.
	panel.open(false, "DEFEATED", "", PackedStringArray(["Score 10"]), "R: retry", Color.WHITE, Color.RED)
	assert_eq(panel.action_count(), 0)
	panel.move_selection(1)
	panel.activate_selected()
	assert_eq(picked.size(), 2, "no actions means confirm does nothing")
	panel.hide_panel()
	assert_false(panel.visible)


func test_settings_panel_ignores_input_while_hidden() -> void:
	var panel := SettingsPanel.new()
	track(panel)
	panel.setup(_ui(), GameSettings.new())
	var closed := [0]
	panel.closed.connect(func() -> void: closed[0] += 1)
	panel.handle_nav(0, 0, false, true)
	assert_eq(closed[0], 0, "back on a closed panel does nothing")
	panel.open()
	panel.handle_nav(0, 0, false, true)
	assert_eq(closed[0], 1, "back closes an open panel")
