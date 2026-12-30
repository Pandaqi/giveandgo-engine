extends TestKit
## Game settings: defaults, save/load round trip and the settings screen
## (keyboard/gamepad navigation, wrapping, switches, value steps, saving).

const TEMP_PATH := "user://test-settings.cfg"


func _remove_temp() -> void:
	if FileAccess.file_exists(TEMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))


func test_defaults_and_save_load_round_trip() -> void:
	_remove_temp()
	var fresh := GameSettings.load_from(TEMP_PATH)
	assert_false(fresh.allow_midgame_join, "mid-game join is off by default")
	assert_true(fresh.aim_assist_enabled, "aim assist is on by default")
	assert_almost(fresh.master_volume, 0.8, 0.001)
	assert_almost(fresh.screen_shake, 1.0, 0.001)
	assert_false(fresh.fullscreen)
	assert_true(fresh.show_controls_hint)
	assert_true(fresh.show_feedback_text, "short reason callouts are on by default")
	assert_true(fresh.flow_enabled, "the flow meter is on by default")
	assert_almost(fresh.flash_intensity, 1.0, 0.001, "screen flash is normal by default")
	assert_eq(fresh.team_pattern, 0, "team patterns are off by default")
	assert_false(fresh.large_text, "large text is off by default")
	assert_false(fresh.toggle_aim, "hold-to-aim is the default")
	assert_false(fresh.pad_swap, "gamepad buttons are not swapped by default")
	fresh.allow_midgame_join = true
	fresh.aim_assist_enabled = false
	fresh.master_volume = 0.4
	fresh.screen_shake = 0.5
	fresh.fullscreen = true
	fresh.show_controls_hint = false
	fresh.show_feedback_text = false
	fresh.flow_enabled = false
	fresh.flash_intensity = 0.3
	fresh.team_pattern = 2
	fresh.large_text = true
	fresh.toggle_aim = true
	fresh.pad_swap = true
	assert_true(fresh.save_to(TEMP_PATH), "settings save to the file")
	var loaded := GameSettings.load_from(TEMP_PATH)
	assert_true(loaded.allow_midgame_join)
	assert_false(loaded.aim_assist_enabled)
	assert_almost(loaded.master_volume, 0.4, 0.001)
	assert_almost(loaded.screen_shake, 0.5, 0.001)
	assert_true(loaded.fullscreen)
	assert_false(loaded.show_controls_hint)
	assert_false(loaded.show_feedback_text, "the feedback text switch survives a save")
	assert_false(loaded.flow_enabled, "the flow switch survives a save")
	assert_almost(loaded.flash_intensity, 0.3, 0.001, "the flash strength survives a save")
	assert_eq(loaded.team_pattern, 2, "the colour-blind pattern survives a save")
	assert_true(loaded.large_text, "the large text switch survives a save")
	assert_true(loaded.toggle_aim, "the toggle aim switch survives a save")
	assert_true(loaded.pad_swap, "the gamepad swap switch survives a save")
	_remove_temp()


func test_settings_panel_navigates_toggles_steps_and_saves() -> void:
	_remove_temp()
	var ui := TuningStore.load_default().ui
	var settings := GameSettings.new()
	var panel := SettingsPanel.new()
	track(panel)
	panel.save_path = TEMP_PATH
	panel.setup(ui, settings)
	var changes: Array[GameSettings] = []
	var closed: Array[bool] = []
	panel.changed.connect(func(new_settings: GameSettings) -> void: changes.append(new_settings))
	panel.closed.connect(func() -> void: closed.append(true))
	panel.handle_nav(0, 1, false, false)
	assert_eq(panel.selected_index(), 0, "navigation is ignored while the panel is closed")
	panel.open()
	assert_eq(panel.selected_index(), 0, "the panel opens on the first row")
	assert_eq(panel.row_count(), 13)
	panel.handle_nav(0, 1, false, false)
	assert_eq(panel.selected_index(), 1)
	panel.handle_nav(0, -1, false, false)
	assert_eq(panel.selected_index(), 0)
	panel.handle_nav(0, -1, false, false)
	assert_eq(panel.selected_index(), 12, "moving up from the first row wraps to the last")
	panel.handle_nav(0, 1, false, false)
	assert_eq(panel.selected_index(), 0, "moving down from the last row wraps to the first")
	# Row 0: join / leave mid-game (switch).
	panel.handle_nav(0, 0, true, false)
	assert_true(settings.allow_midgame_join, "confirm toggles the selected switch on")
	assert_eq(changes.size(), 1)
	assert_true(GameSettings.load_from(TEMP_PATH).allow_midgame_join, "a change is saved at once")
	panel.handle_nav(1, 0, false, false)
	assert_false(settings.allow_midgame_join, "left/right also toggles a switch")
	assert_false(GameSettings.load_from(TEMP_PATH).allow_midgame_join)
	panel.handle_nav(0, 0, true, false)
	assert_true(settings.allow_midgame_join, "row 0 is back on for the save check")
	# Row 2: master volume (value steps).
	panel.handle_nav(0, 2, false, false)
	panel.handle_nav(-1, 0, false, false)
	assert_almost(settings.master_volume, 0.7, 0.001, "left lowers the volume by 10%")
	panel.handle_nav(1, 0, false, false)
	panel.handle_nav(1, 0, false, false)
	assert_almost(settings.master_volume, 0.9, 0.001, "right raises the volume by 10%")
	for _i in 20:
		panel.handle_nav(-1, 0, false, false)
	assert_almost(settings.master_volume, 0.0, 0.001, "volume stops at 0%")
	for _i in 20:
		panel.handle_nav(1, 0, false, false)
	assert_almost(settings.master_volume, 1.0, 0.001, "volume stops at 100%")
	# Row 3: screen shake.
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_almost(settings.screen_shake, 1.1, 0.001, "confirm steps the shake strength up")
	# Row 4: fullscreen; row 5: control hints.
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_true(settings.fullscreen)
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_false(settings.show_controls_hint, "row 5 toggles the control hints")
	# Row 6: short feedback text; row 7: flow meter.
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_false(settings.show_feedback_text, "row 6 switches the reason callouts off")
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_false(settings.flow_enabled, "row 7 switches the flow meter off")
	# Row 8: screen flash; row 9: colour-blind team patterns.
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(-1, 0, false, false)
	assert_almost(settings.flash_intensity, 0.9, 0.001, "row 8 steps the flash strength down")
	panel.handle_nav(0, 0, true, false)
	assert_almost(settings.flash_intensity, 1.0, 0.001, "confirm steps the flash strength up")
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_eq(settings.team_pattern, 1, "row 9 cycles team patterns forward")
	panel.handle_nav(0, 0, true, false)
	assert_eq(settings.team_pattern, 2)
	panel.handle_nav(-1, 0, false, false)
	assert_eq(settings.team_pattern, 1, "left steps the team pattern back")
	# Rows 10-12: large text, toggle aim, swapped gamepad buttons.
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_true(settings.large_text, "row 10 turns large text on")
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_true(settings.toggle_aim, "row 11 turns toggle aim on")
	panel.handle_nav(0, 1, false, false)
	panel.handle_nav(0, 0, true, false)
	assert_true(settings.pad_swap, "row 12 swaps the gamepad buttons")
	panel.handle_nav(0, 1, false, false)
	assert_eq(panel.selected_index(), 0, "moving down from the last row wraps to the first")
	var saved := GameSettings.load_from(TEMP_PATH)
	assert_true(saved.allow_midgame_join)
	assert_almost(saved.master_volume, 1.0, 0.001)
	assert_almost(saved.screen_shake, 1.1, 0.001)
	assert_true(saved.fullscreen)
	assert_false(saved.show_controls_hint)
	assert_false(saved.show_feedback_text)
	assert_false(saved.flow_enabled)
	assert_almost(saved.flash_intensity, 1.0, 0.001)
	assert_eq(saved.team_pattern, 1)
	assert_true(saved.large_text)
	assert_true(saved.toggle_aim)
	assert_true(saved.pad_swap)
	# Back closes the panel without changing anything.
	var count_before := changes.size()
	panel.handle_nav(0, 0, false, true)
	assert_false(panel.is_open())
	assert_eq(closed.size(), 1)
	assert_eq(changes.size(), count_before)
	_remove_temp()


func test_settings_rows_scroll_inside_a_fixed_height_viewport() -> void:
	_remove_temp()
	var ui := TuningStore.load_default().ui
	var settings := GameSettings.new()
	var panel := SettingsPanel.new()
	track(panel)
	panel.save_path = TEMP_PATH
	panel.setup(ui, settings)
	panel.open()
	await wait_frame(3)
	assert_almost(panel.scroll_height(), SettingsPanel.SCROLL_HEIGHT, 0.5, "the viewport keeps its fixed height")
	assert_almost(panel.scroll_offset(), 0.0, 0.5, "the first row is visible at the top")
	# Add 12 more rows: the menu keeps its height and scrolls instead.
	for _i in 12:
		panel.add_row(SettingsPanel.SettingRow.new(&"fullscreen", "Fullscreen", "Fill the whole monitor instead of running in a window.", SettingsPanel.RowKind.TOGGLE))
	await wait_frame(3)
	assert_eq(panel.row_count(), 25)
	assert_almost(panel.scroll_height(), SettingsPanel.SCROLL_HEIGHT, 0.5, "adding rows does not grow the scroll viewport")
	assert_true(panel.content_height() > panel.scroll_height() + 1.0, "the row list is taller than the viewport")
	assert_true(panel.max_scroll() > 1.0, "the row list can scroll")
	# Walk down to the last row: the viewport scrolls it into view.
	for _i in 24:
		panel.handle_nav(0, 1, false, false)
	await wait_frame(3)
	assert_eq(panel.selected_index(), 24)
	assert_true(panel.scroll_offset() > 0.0, "the viewport scrolls down to keep the selected row visible")
	assert_almost(panel.scroll_offset(), panel.max_scroll(), 2.0, "the last row sits at the bottom of the scroll")
	# Walk back up to the first row: the viewport scrolls back to the top.
	for _i in 24:
		panel.handle_nav(0, -1, false, false)
	await wait_frame(3)
	assert_almost(panel.scroll_offset(), 0.0, 0.5, "back at the first row the view returns to the top")
	assert_almost(panel.scroll_height(), SettingsPanel.SCROLL_HEIGHT, 0.5, "the menu is still its fixed height after scrolling")
	panel.close()
	_remove_temp()
