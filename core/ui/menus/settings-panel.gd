class_name SettingsPanel
extends Control
## Settings screen (Pause > Settings, shared by every mode). Every row works
## with keyboard, gamepad and mouse: up/down picks a row, left/right (or
## A / Enter / a click on the value) changes it, Esc or B goes back. Changes
## apply and save at once; the mode listens to `changed` to apply them live.
## The selected row shows an arrow marker, an accent title and an accent
## value, with a key hint row at the bottom. The rows live in a fixed-height
## ScrollContainer (SCROLL_HEIGHT) that scrolls to keep the selected row in
## view, so adding settings never grows the menu past a comfortable height.
##
## Every row is one typed `SettingRow` definition (key, title, hint, kind):
## no parallel title/hint/order dictionaries that can drift apart.

signal changed(settings: GameSettings)
signal closed()

enum RowKind { TOGGLE, VOLUME, SHAKE, FLASH, PATTERN }

## One settings row: which value it edits and how the screen presents it.
class SettingRow:
	extends RefCounted
	var key: StringName
	var title: String
	var hint: String
	var kind: RowKind

	func _init(row_key: StringName, row_title: String, row_hint: String, row_kind: RowKind) -> void:
		key = row_key
		title = row_title
		hint = row_hint
		kind = row_kind

	func is_toggle() -> bool:
		return kind == RowKind.TOGGLE


const PANEL_SIZE := Vector2(1280.0, 720.0)
const COLUMN_WIDTH := 800.0
const HINT_WIDTH := 500.0
## Fixed height of the scrolling row viewport, whatever the row count.
const SCROLL_HEIGHT := 356.0

## Where changes are written (tests point this at a temp file).
var save_path: String = GameSettings.PATH

var _ui: UiTune
var _settings: GameSettings
var _pad := MenuPad.new()
var _selected: int = 0
var _rows_built: int = 0
var _rows: Array[SettingRow] = []
var _markers: Array[TextureRect] = []
var _titles: Array[Label] = []
var _values: Array[Label] = []
var _row_boxes: Array[Control] = []
var _scroll: ScrollContainer
var _list: VBoxContainer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_rows = _build_rows()


## The settings rows in screen order.
static func _build_rows() -> Array[SettingRow]:
	return [
		SettingRow.new(&"allow_midgame_join", "Join / leave mid-game", "Let players join or leave while a game is running. Off: seats lock when a level starts.", RowKind.TOGGLE),
		SettingRow.new(&"aim_assist_enabled", "Aim assist", "Gently pulls your throws toward monsters. The difficulty mode decides how strong it is.", RowKind.TOGGLE),
		SettingRow.new(&"master_volume", "Master volume", "Loudness of all game audio.", RowKind.VOLUME),
		SettingRow.new(&"screen_shake", "Screen shake", "Strength of camera shake on hits, surges and blasts.", RowKind.SHAKE),
		SettingRow.new(&"fullscreen", "Fullscreen", "Fill the whole monitor instead of running in a window.", RowKind.TOGGLE),
		SettingRow.new(&"show_controls_hint", "Control hints", "Show the key hint rows on the HUD, login screen and lobby screens.", RowKind.TOGGLE),
		SettingRow.new(&"show_feedback_text", "Feedback text", "Show short callouts like PASS! or STOMP! on the play field. Off: no on-field feedback text.", RowKind.TOGGLE),
		SettingRow.new(&"flow_enabled", "Flow meter", "Charge FLOW with skilled plays for bonus lives. Off: no FLOW meter, callouts or rewards.", RowKind.TOGGLE),
		SettingRow.new(&"flash_intensity", "Screen flash", "Strength of the full-screen flash on hits and wins. Off: no screen flash.", RowKind.FLASH),
		SettingRow.new(&"team_pattern", "Colour-blind patterns", "Adds stripes or chevrons to team colours so players are easy to tell apart without relying on hue.", RowKind.PATTERN),
		SettingRow.new(&"large_text", "Large text", "Use bigger text on menus, HUD and login screens.", RowKind.TOGGLE),
		SettingRow.new(&"toggle_aim", "Toggle aim", "Press throw once to aim and press again to throw. Off: hold throw to aim and release to throw.", RowKind.TOGGLE),
		SettingRow.new(&"pad_swap", "Swap gamepad buttons", "Swap the gamepad jump and dash buttons.", RowKind.TOGGLE),
	]


func setup(ui: UiTune, settings: GameSettings) -> void:
	_ui = ui
	_settings = settings if settings != null else GameSettings.new()
	UiKit.apply_theme(self, ui)
	_rebuild()
	_refresh()


## New UI tuning (theme/sizes) while keeping the open state.
func apply_ui(ui: UiTune, settings: GameSettings = null) -> void:
	_ui = ui
	if settings != null:
		_settings = settings
	UiKit.apply_theme(self, ui)
	_rebuild()
	_refresh()


func open() -> void:
	if _ui == null or _settings == null:
		return
	visible = true
	_selected = 0
	_pad.reset()
	_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func row_count() -> int:
	return _rows.size()


func row_key(index: int) -> StringName:
	if index < 0 or index >= _rows.size():
		return &""
	return _rows[index].key


## Adds one more row (for settings added later) and rebuilds the open screen.
## The menu keeps its fixed height and simply scrolls further.
func add_row(row: SettingRow) -> void:
	if row == null:
		return
	_rows.append(row)
	if _ui != null:
		_rebuild()
		_refresh()


func selected_index() -> int:
	return _selected


## Height of the scrolling viewport (always SCROLL_HEIGHT once laid out).
func scroll_height() -> float:
	if _scroll == null:
		return 0.0
	return _scroll.size.y if _scroll.size.y > 0.0 else _scroll.custom_minimum_size.y


## Total height of the settings rows inside the scroll view.
func content_height() -> float:
	if _list == null:
		return 0.0
	return _list.get_combined_minimum_size().y


func scroll_offset() -> float:
	return float(_scroll.scroll_vertical) if _scroll != null else 0.0


func max_scroll() -> float:
	if _scroll == null:
		return 0.0
	var bar := _scroll.get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


## Applies one navigation step. Keyboard/gamepad come through _process -> poll,
## mouse buttons call the row helpers directly; tests call this.
func handle_nav(x: int, y: int, confirm: bool, back: bool) -> void:
	if not visible:
		return
	if back:
		close()
		return
	if y != 0:
		_selected = posmod(_selected + y, _rows.size())
		_refresh()
	if x != 0:
		_change(_selected, x)
	if confirm:
		_activate(_selected)


func _process(delta: float) -> void:
	if not visible:
		return
	var nav := _pad.poll(delta)
	handle_nav(int(nav["x"]), int(nav["y"]), bool(nav["confirm"]), bool(nav["back"]) or bool(nav["pause"]))


func _activate(index: int) -> void:
	if index < 0 or index >= _rows.size():
		return
	if _rows[index].is_toggle():
		_toggle(index)
	else:
		_change(index, 1)


func _change(index: int, direction: int) -> void:
	if index < 0 or index >= _rows.size():
		return
	var row := _rows[index]
	if row.is_toggle():
		_toggle(index)
		return
	if row.kind == RowKind.VOLUME:
		var step := clampi(roundi(_settings.master_volume * 10.0) + direction, 0, 10)
		_settings.master_volume = float(step) / 10.0
	elif row.kind == RowKind.SHAKE:
		var shake_step := clampi(roundi(_settings.screen_shake * 10.0) + direction, 0, 15)
		_settings.screen_shake = float(shake_step) / 10.0
	elif row.kind == RowKind.FLASH:
		var flash_step := clampi(roundi(_settings.flash_intensity * 10.0) + direction, 0, 10)
		_settings.flash_intensity = float(flash_step) / 10.0
	elif row.kind == RowKind.PATTERN:
		_settings.team_pattern = posmod(_settings.team_pattern + direction, 3)
	_commit()


func _toggle(index: int) -> void:
	match _rows[index].key:
		&"allow_midgame_join":
			_settings.allow_midgame_join = not _settings.allow_midgame_join
		&"aim_assist_enabled":
			_settings.aim_assist_enabled = not _settings.aim_assist_enabled
		&"fullscreen":
			_settings.fullscreen = not _settings.fullscreen
		&"show_controls_hint":
			_settings.show_controls_hint = not _settings.show_controls_hint
		&"show_feedback_text":
			_settings.show_feedback_text = not _settings.show_feedback_text
		&"flow_enabled":
			_settings.flow_enabled = not _settings.flow_enabled
		&"large_text":
			_settings.large_text = not _settings.large_text
		&"toggle_aim":
			_settings.toggle_aim = not _settings.toggle_aim
		&"pad_swap":
			_settings.pad_swap = not _settings.pad_swap
		_:
			return
	_commit()


func _commit() -> void:
	if not _settings.save_to(save_path):
		push_warning("Settings could not be saved to %s" % save_path)
	_refresh()
	changed.emit(_settings)


func _select_row(index: int) -> void:
	if not visible or index < 0 or index >= _rows.size() or _selected == index:
		return
	_selected = index
	_refresh()


## Display value of one row: ON/OFF for switches, percentages for sliders.
func _value_text(key: StringName) -> String:
	match key:
		&"allow_midgame_join":
			return _on_off(_settings.allow_midgame_join)
		&"aim_assist_enabled":
			return _on_off(_settings.aim_assist_enabled)
		&"master_volume":
			return "%d%%" % roundi(_settings.master_volume * 100.0)
		&"screen_shake":
			return "%d%%" % roundi(_settings.screen_shake * 100.0)
		&"fullscreen":
			return _on_off(_settings.fullscreen)
		&"show_controls_hint":
			return _on_off(_settings.show_controls_hint)
		&"show_feedback_text":
			return _on_off(_settings.show_feedback_text)
		&"flow_enabled":
			return _on_off(_settings.flow_enabled)
		&"flash_intensity":
			return "%d%%" % roundi(_settings.flash_intensity * 100.0)
		&"team_pattern":
			return ["OFF", "STRIPES", "CHEVRONS"][clampi(_settings.team_pattern, 0, 2)]
		&"large_text":
			return _on_off(_settings.large_text)
		&"toggle_aim":
			return _on_off(_settings.toggle_aim)
		&"pad_swap":
			return _on_off(_settings.pad_swap)
	return ""


static func _on_off(value: bool) -> String:
	return "ON" if value else "OFF"


## True when the rows are taller than the fixed viewport (a scrollbar shows).
func is_scrollable() -> bool:
	return _scroll != null and _scroll.visible and content_height() > scroll_height() + 0.5


func _refresh() -> void:
	if _ui == null or _rows_built != _rows.size():
		return
	for index in _rows.size():
		var selected := index == _selected
		var marker := _markers[index]
		if marker != null:
			marker.visible = selected
		var title := _titles[index]
		if title != null:
			title.add_theme_color_override("font_color", _ui.accent if selected else _ui.text)
		var value := _values[index]
		if value != null:
			value.text = _value_text(_rows[index].key)
			value.add_theme_color_override("font_color", _ui.accent if selected else _ui.text_dim)
	_ensure_selected_visible()
	_ensure_selected_visible.call_deferred()


## Scrolls the row viewport just enough to keep the selected row on screen.
func _ensure_selected_visible() -> void:
	if _scroll == null or _selected < 0 or _selected >= _row_boxes.size():
		return
	var box := _row_boxes[_selected]
	if box != null and is_instance_valid(box):
		_scroll.ensure_control_visible(box)


func _rebuild() -> void:
	_markers.clear()
	_titles.clear()
	_values.clear()
	_row_boxes.clear()
	_scroll = null
	_list = null
	_rows_built = 0
	if _ui == null:
		return
	UiKit.clear_children(self)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.04, 0.1, 0.9)
	backdrop.size = PANEL_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var center := CenterContainer.new()
	center.size = PANEL_SIZE
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	center.add_child(column)
	column.add_child(UiKit.heading("SETTINGS", _ui.title_size - 14, _ui.accent, HORIZONTAL_ALIGNMENT_CENTER, 10))
	var rule := ColorRect.new()
	rule.color = _ui.accent
	rule.custom_minimum_size = Vector2(96.0, 4.0)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 10.0)
	column.add_child(gap)
	# Fixed-height viewport: a long list scrolls inside it, it never grows.
	_scroll = ScrollContainer.new()
	_scroll.name = "SettingsScroll"
	_scroll.custom_minimum_size = Vector2(COLUMN_WIDTH, SCROLL_HEIGHT)
	_scroll.size_flags_horizontal = Control.SIZE_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(_ui))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(panel)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 12)
	panel.add_child(_list)
	for index in _rows.size():
		_list.add_child(_build_row(index))
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0.0, 12.0)
	column.add_child(gap2)
	var hints := HBoxContainer.new()
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	hints.add_theme_constant_override("separation", 14)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints.add_child(KeyHint.make(_ui, ["↑", "↓"], "CHOOSE", _ui.text_dim))
	hints.add_child(KeyHint.make(_ui, ["←", "→", "ENTER", "A"], "CHANGE", _ui.text_dim))
	hints.add_child(KeyHint.make(_ui, ["ESC", "B"], "BACK", _ui.text_dim))
	column.add_child(hints)
	_rows_built = _rows.size()


func _build_row(index: int) -> Control:
	var row := _rows[index]
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_entered.connect(_select_row.bind(index))
	_row_boxes.append(box)
	var marker := TextureRect.new()
	marker.texture = UiKit.tinted_texture(UiKit.ARROW_PATH, _ui.accent)
	marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marker.custom_minimum_size = Vector2(20.0, 20.0)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.visible = false
	box.add_child(marker)
	_markers.append(marker)
	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 0)
	text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text_column)
	var title := UiKit.label_as(row.title, "bold", _ui.body_size + 2, _ui.text)
	text_column.add_child(title)
	_titles.append(title)
	var hint := UiKit.label(row.hint, _ui.small_size, _ui.text_dim)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(HINT_WIDTH, 0.0)
	text_column.add_child(hint)
	var value_row := HBoxContainer.new()
	value_row.add_theme_constant_override("separation", 4)
	value_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(value_row)
	value_row.add_child(_step_button("◀", index, -1))
	var value := UiKit.label_as(_value_text(row.key), "bold", _ui.body_size + 2, _ui.text, HORIZONTAL_ALIGNMENT_CENTER)
	value.custom_minimum_size = Vector2(86.0, 0.0)
	value_row.add_child(value)
	_values.append(value)
	value_row.add_child(_step_button("▶", index, 1))
	return box


func _step_button(text: String, index: int, direction: int) -> Button:
	var button := Button.new()
	button.text = text
	UiKit.style_menu_button(button, _ui, _ui.body_size)
	button.custom_minimum_size = Vector2(36.0, 40.0)
	button.pressed.connect(func() -> void:
		_select_row(index)
		_change(index, direction))
	return button
