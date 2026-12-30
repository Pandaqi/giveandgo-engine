class_name PauseMenu
extends Control
## Pause overlay, fully usable with keyboard, gamepad and mouse. Polls raw
## input itself (MenuPad + the pause key) so it still works while the scene
## tree is paused. Entries sit straight on the dimmed scene: the selected
## entry shows an arrow marker and accent text, and a key hint row explains
## the controls. "Settings" asks the chrome to open the settings panel on top;
## while that panel is open the pause menu ignores its own navigation. While
## seats are open in play (Join / leave mid-game switch on) it lists a
## "Leave as P#" entry per joined player.

signal resume_requested()
signal restart_requested()
signal secondary_requested()
signal settings_requested()
signal quit_requested()
signal title_requested()
signal leave_requested(slot: int)
signal opened()

const MENU_SIZE := Vector2(1280.0, 720.0)
const COLUMN_WIDTH := 520.0

var _ui: UiTune
var _catalog: InputCatalog
var _secondary_label: String = "Physics Lab"
var _pausable: bool = false
var _paused: bool = false
var _sub_open: bool = false
var _selected: int = 0
var _pause_was_down: bool = false
var _restart_was_down: bool = false
var _lab_was_down: bool = false
var _pad := MenuPad.new()
var _entries: Array[Entry] = []
var _leave_slots: Array[int] = []
var _markers: Array[TextureRect] = []
var _buttons: Array[Button] = []


## One pause-menu row: the action id and, for Leave rows, the player slot.
class Entry:
	extends RefCounted
	var id: StringName = &""
	var slot: int = -1

	func _init(entry_id: StringName = &"", entry_slot: int = -1) -> void:
		id = entry_id
		slot = entry_slot


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func setup(ui: UiTune, catalog: InputCatalog, secondary_label: String) -> void:
	_ui = ui
	_catalog = catalog
	_secondary_label = secondary_label
	UiKit.apply_theme(self, ui)
	_rebuild()


func apply_ui(ui: UiTune) -> void:
	_ui = ui
	UiKit.apply_theme(self, ui)
	_rebuild()


func set_pausable(value: bool) -> void:
	_pausable = value
	if not value and _paused:
		_close()


## The settings panel (or another sub-panel) opened on top: ignore navigation
## here until it closes again.
func set_sub_open(open: bool) -> void:
	_sub_open = open
	if not open:
		_pad.reset()


func is_paused() -> bool:
	return _paused


## Slots that get a "Leave as P#" entry (empty when leaving is locked).
func set_leave_slots(slots: Array) -> void:
	var wanted: Array[int] = []
	for value: Variant in slots:
		wanted.append(int(value))
	wanted.sort()
	if wanted == _leave_slots:
		return
	_leave_slots = wanted
	if _ui != null:
		var keep := _selected
		_rebuild()
		_selected = clampi(keep, 0, maxi(_entries.size() - 1, 0))
		_refresh()


func leave_slots() -> Array[int]:
	return _leave_slots.duplicate()


func entry_count() -> int:
	return _entries.size()


func selected_index() -> int:
	return _selected


## Applies one navigation step (keyboard/gamepad poll and tests).
func handle_nav(_x: int, y: int, confirm: bool, back: bool) -> void:
	if not _paused or _sub_open or _entries.is_empty():
		return
	if y != 0:
		_selected = posmod(_selected + y, _entries.size())
		_refresh()
	if confirm:
		_activate(_selected)
	elif back:
		_on_resume_pressed()


func _process(delta: float) -> void:
	if _catalog == null:
		return
	var pause_down := _is_pause_held()
	var pause_pressed := pause_down and not _pause_was_down
	_pause_was_down = pause_down
	var restart_down := Input.is_key_pressed(_catalog.restart_key)
	var restart_pressed := restart_down and not _restart_was_down
	_restart_was_down = restart_down
	var lab_down := Input.is_key_pressed(_catalog.lab_key)
	var lab_pressed := lab_down and not _lab_was_down
	_lab_was_down = lab_down
	if lab_pressed:
		if _paused:
			_close()
		secondary_requested.emit()
		return
	if pause_pressed:
		if _paused:
			if _sub_open:
				return
			_close()
			resume_requested.emit()
		elif _pausable:
			_open()
		return
	if _sub_open:
		return
	if not _paused:
		return
	if restart_pressed:
		_close()
		restart_requested.emit()
		return
	var nav := _pad.poll(delta)
	handle_nav(int(nav["x"]), int(nav["y"]), bool(nav["confirm"]), bool(nav["back"]))


func _open() -> void:
	if _paused or not _pausable:
		return
	_paused = true
	_sub_open = false
	_selected = 0
	visible = true
	_pad.reset()
	_refresh()
	get_tree().paused = true
	opened.emit()


func _close() -> void:
	if not _paused:
		return
	_paused = false
	_sub_open = false
	visible = false
	get_tree().paused = false


func _is_pause_held() -> bool:
	if Input.is_key_pressed(_catalog.pause_key):
		return true
	for device in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(device, _catalog.pause_joy_button):
			return true
	return false


func _move_selection(step: int) -> void:
	if _entries.is_empty():
		return
	_selected = posmod(_selected + step, _entries.size())
	_refresh()


func _select_entry(index: int) -> void:
	if not _paused or _sub_open or index < 0 or index >= _entries.size() or _selected == index:
		return
	_selected = index
	_refresh()


func _activate(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	match _entries[index].id:
		&"resume":
			_on_resume_pressed()
		&"restart":
			_on_restart_pressed()
		&"settings":
			settings_requested.emit()
		&"secondary":
			_on_secondary_pressed()
		&"leave":
			_on_leave_pressed(_entries[index].slot)
		&"title":
			_on_title_pressed()
		&"quit":
			_on_quit_pressed()


func _on_resume_pressed() -> void:
	_close()
	resume_requested.emit()


func _on_restart_pressed() -> void:
	_close()
	restart_requested.emit()


func _on_secondary_pressed() -> void:
	_close()
	secondary_requested.emit()


func _on_leave_pressed(slot: int) -> void:
	if slot < 0:
		return
	_close()
	leave_requested.emit(slot)


func _on_title_pressed() -> void:
	_close()
	title_requested.emit()


func _on_quit_pressed() -> void:
	_close()
	quit_requested.emit()


func _refresh() -> void:
	for index in _buttons.size():
		var selected := index == _selected
		var marker := _markers[index]
		if marker != null:
			marker.visible = selected
		var button := _buttons[index]
		if button != null:
			button.add_theme_color_override("font_color", _ui.accent if selected else _ui.text)


func _rebuild() -> void:
	_entries.clear()
	_markers.clear()
	_buttons.clear()
	if _ui == null:
		return
	UiKit.clear_children(self)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.04, 0.1, 0.7)
	backdrop.size = MENU_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	PopStyle.add_burst(self, Vector2(MENU_SIZE.x * 0.5, 250.0), 280.0, Color(_ui.accent, 0.16))
	PopStyle.add_checker_strip(self, Vector2(0.0, 0.0), MENU_SIZE.x, _ui.accent)
	PopStyle.add_checker_strip(self, Vector2(0.0, MENU_SIZE.y - 8.0), MENU_SIZE.x, PopStyle.POP_YELLOW)
	var center := CenterContainer.new()
	center.size = MENU_SIZE
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	center.add_child(column)

	var title := UiKit.heading("PAUSED", _ui.title_size - 12, _ui.accent, HORIZONTAL_ALIGNMENT_CENTER, 12)
	column.add_child(title)
	var mark := PopStyle.add_checker_strip(column, Vector2.ZERO, 140.0, _ui.accent)
	if mark != null:
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 12.0)
	column.add_child(gap)

	_add_entry(column, &"resume", "Resume")
	_add_entry(column, &"restart", "Restart round")
	_add_entry(column, &"settings", "Settings")
	if not _secondary_label.is_empty():
		_add_entry(column, &"secondary", _secondary_label)
	for slot in _leave_slots:
		_add_entry(column, &"leave", "Leave as P%d" % (slot + 1), slot)
	_add_entry(column, &"title", "Back to main menu")
	_add_entry(column, &"quit", "Quit to desktop")

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0.0, 14.0)
	column.add_child(gap2)
	var hints := HBoxContainer.new()
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	hints.add_theme_constant_override("separation", 14)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints.add_child(KeyHint.make(_ui, ["↑", "↓"], "CHOOSE", _ui.text_dim))
	hints.add_child(KeyHint.make(_ui, ["ENTER", "A"], "SELECT", _ui.text_dim))
	hints.add_child(KeyHint.make(_ui, ["ESC", "B"], "RESUME", _ui.text_dim))
	column.add_child(hints)
	_refresh()


func _add_entry(parent: Control, id: StringName, text: String, slot: int = -1) -> void:
	var index := _entries.size()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var marker := TextureRect.new()
	marker.texture = UiKit.tinted_texture(UiKit.ARROW_PATH, _ui.accent)
	marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marker.custom_minimum_size = Vector2(22.0, 22.0)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.visible = false
	row.add_child(marker)
	var button := Button.new()
	button.text = text
	UiKit.style_menu_button(button, _ui, _ui.body_size + 4)
	button.custom_minimum_size = Vector2(COLUMN_WIDTH - 40.0, 42.0)
	button.pressed.connect(func() -> void: _activate(index))
	button.mouse_entered.connect(_select_entry.bind(index))
	row.add_child(button)
	_entries.append(Entry.new(id, slot))
	_markers.append(marker)
	_buttons.append(button)


func _exit_tree() -> void:
	if _paused:
		_paused = false
		var tree := get_tree()
		if tree != null:
			tree.paused = false
