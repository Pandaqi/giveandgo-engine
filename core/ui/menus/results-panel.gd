class_name ResultsPanel
extends Control
## End-of-run screen for any mode: victory or game over, an optional short
## message line, optional per-player columns (ResultColumn: portrait + colour,
## title, one stat per line) and selectable actions. Everything sits straight
## on the dimmed scene with outlines and shadows, using only UiKit and UiTune,
## so every mode can share it without touching another mode's module.
## Actions (optional: [{id, label}]) are chosen with left/right and confirmed
## with Enter/A (the director polls player JUMP presses through
## activate_selected); the selected one shows an arrow marker and accent text.
## Mouse hover selects and a click confirms.

signal action_selected(id: StringName)

const RESULT_SIZE := Vector2(1280.0, 720.0)
const CONTENT_WIDTH := 1120.0
const PORTRAIT_SIZE := Vector2(56.0, 56.0)
const COLUMN_MIN_WIDTH := 150.0
const COLUMN_SEPARATION := 18

var _ui: UiTune
var _content: Control
var _last_open: Dictionary = {}
var _actions: Array[Dictionary] = []
var _action_index: int = 0
var _action_buttons: Array[Button] = []
var _action_markers: Array[TextureRect] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func setup(ui: UiTune) -> void:
	_ui = ui
	UiKit.apply_theme(self, ui)


func apply_ui(ui: UiTune) -> void:
	_ui = ui
	UiKit.apply_theme(self, ui)
	if not _last_open.is_empty():
		_build(_last_open)


## `default_id` picks the action that starts highlighted (a loss screen opens
## on RETRY, a win screen on CONTINUE, for example). Empty = first action.
func open(won: bool, title_text: String, subtitle: String, lines: PackedStringArray, prompt: String, accent: Color, win_color: Color, actions: Array = [], columns: Array = [], default_id: StringName = &"") -> void:
	_last_open = {
		"won": won, "title": title_text, "subtitle": subtitle,
		"lines": lines, "prompt": prompt, "accent": accent, "win_color": win_color,
		"actions": actions.duplicate(true), "columns": columns.duplicate(),
	}
	_action_index = 0
	if default_id != &"":
		for index in actions.size():
			var entry: Variant = actions[index]
			if entry is Dictionary and (entry as Dictionary).get("id", &"") == default_id:
				_action_index = index
				break
	if _ui == null:
		return
	_build(_last_open)
	visible = true
	if _content != null:
		_content.pivot_offset = _content.size * 0.5
		_content.scale = Vector2(0.88, 0.88)
		_content.modulate.a = 0.0
		var tween := _content.create_tween()
		tween.tween_property(_content, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_content, "modulate:a", 1.0, 0.16)


func hide_panel() -> void:
	visible = false


func action_count() -> int:
	return _action_buttons.size()


func selected_index() -> int:
	return _action_index


func selected_action() -> StringName:
	if _action_index < 0 or _action_index >= _actions.size():
		return &""
	return _actions[_action_index].get("id", &"") as StringName


## Moves the action selection by `step`, wrapping around.
func move_selection(step: int) -> void:
	if _action_buttons.is_empty() or step == 0:
		return
	_action_index = posmod(_action_index + step, _action_buttons.size())
	_refresh_actions()


## Confirms the selected action (Enter/A or a player JUMP press).
func activate_selected() -> void:
	if not visible or _action_buttons.is_empty():
		return
	_activate_action(_action_index)


func _select_action(index: int) -> void:
	if index < 0 or index >= _action_buttons.size() or _action_index == index:
		return
	_action_index = index
	_refresh_actions()


func _activate_action(index: int) -> void:
	if index < 0 or index >= _actions.size():
		return
	_action_index = index
	_refresh_actions()
	action_selected.emit(_actions[index].get("id", &"") as StringName)


func _refresh_actions() -> void:
	for index in _action_buttons.size():
		var selected := index == _action_index
		if index < _action_markers.size() and _action_markers[index] != null:
			_action_markers[index].visible = selected
		var button := _action_buttons[index]
		if button != null:
			button.add_theme_color_override("font_color", _ui.accent if selected else _ui.text_dim)


func _build(data: Dictionary) -> void:
	if _ui == null:
		return
	UiKit.clear_children(self)
	_action_buttons.clear()
	_action_markers.clear()
	_actions.clear()
	for entry: Variant in data.get("actions", []) as Array:
		if entry is Dictionary:
			_actions.append(entry as Dictionary)
	_action_index = clampi(_action_index, 0, maxi(_actions.size() - 1, 0))
	var won := bool(data.get("won", false))
	var win_color: Color = data.get("win_color", _ui.good)
	var accent: Color = data.get("accent", _ui.accent)
	var title_color := win_color if won else _ui.bad

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.1, 0.68)
	shade.size = RESULT_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	# Soft horizontal band behind the text, fading out at both ends, so the
	# scene still shows through while the copy stays easy to read.
	for index in 3:
		var band := ColorRect.new()
		band.color = Color(0.03, 0.04, 0.1, 0.22 - float(index) * 0.05)
		band.position = Vector2(0.0, 196.0 - float(index) * 26.0)
		band.size = Vector2(RESULT_SIZE.x, 328.0 + float(index) * 52.0)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(band)

	PopStyle.add_burst(self, Vector2(RESULT_SIZE.x * 0.5, 244.0), 330.0, Color(title_color, 0.16))
	PopStyle.add_checker_strip(self, Vector2(0.0, 0.0), RESULT_SIZE.x, accent)
	PopStyle.add_checker_strip(self, Vector2(0.0, RESULT_SIZE.y - 8.0), RESULT_SIZE.x, PopStyle.POP_YELLOW)
	var center := CenterContainer.new()
	center.size = RESULT_SIZE
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(CONTENT_WIDTH, 0.0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)
	_content = column

	var mark := PopStyle.add_checker_strip(column, Vector2.ZERO, 140.0, title_color)
	if mark != null:
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	else:
		column.add_child(_rule(title_color))
	var title := UiKit.heading(str(data.get("title", "")), _ui.title_size + 2, title_color, HORIZONTAL_ALIGNMENT_CENTER, 14)
	column.add_child(title)

	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", UiKit.ribbon_style(_ui, accent, 1.0))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var subtitle := UiKit.label_as(str(data.get("subtitle", "")).to_upper(), "bold", _ui.body_size - 4, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_child(subtitle)
	column.add_child(tag)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 8.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)

	var lines: PackedStringArray = data.get("lines", PackedStringArray())
	if not lines.is_empty():
		var body := UiKit.label_as("\n".join(lines), "body", _ui.body_size, _ui.text, HORIZONTAL_ALIGNMENT_CENTER)
		body.add_theme_constant_override("line_spacing", 6)
		UiKit.add_outline(body, 6)
		UiKit.add_shadow(body, Vector2(2.0, 3.0))
		column.add_child(body)

	var columns := _columns_of(data)
	if not columns.is_empty():
		column.add_child(_build_columns(columns))

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0.0, 8.0)
	gap2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap2)

	if not _actions.is_empty():
		var gap_actions := Control.new()
		gap_actions.custom_minimum_size = Vector2(0.0, 8.0)
		gap_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(gap_actions)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 30)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(row)
		for index in _actions.size():
			row.add_child(_action_cell(_actions[index], index))
		var gap_keys := Control.new()
		gap_keys.custom_minimum_size = Vector2(0.0, 8.0)
		gap_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(gap_keys)
		var keys := HBoxContainer.new()
		keys.alignment = BoxContainer.ALIGNMENT_CENTER
		keys.add_theme_constant_override("separation", 14)
		keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keys.add_child(KeyHint.make(_ui, ["←", "→"], "CHOOSE", _ui.text_dim))
		keys.add_child(KeyHint.make(_ui, ["ENTER", "A"], "SELECT", _ui.text_dim))
		column.add_child(keys)
		_refresh_actions()
		var prompt_small := UiKit.caption(str(data.get("prompt", "")), _ui.small_size + 1, _ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER)
		column.add_child(prompt_small)
	else:
		var prompt := UiKit.heading(str(data.get("prompt", "")), _ui.body_size + 2, accent, HORIZONTAL_ALIGNMENT_CENTER, 6)
		column.add_child(prompt)


func _columns_of(data: Dictionary) -> Array[ResultColumn]:
	var columns: Array[ResultColumn] = []
	for entry: Variant in data.get("columns", []) as Array:
		if entry is ResultColumn:
			columns.append(entry as ResultColumn)
	return columns


## Side-by-side player columns: avatar + colour at the top, then one stat per
## line under it.
func _build_columns(columns: Array[ResultColumn]) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", COLUMN_SEPARATION)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for column in columns:
		row.add_child(_column_cell(column))
	return row


func _column_cell(data: ResultColumn) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.panel_style(_ui))
	card.custom_minimum_size = Vector2(COLUMN_MIN_WIDTH, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var holder := Control.new()
	holder.custom_minimum_size = PORTRAIT_SIZE
	holder.size = PORTRAIT_SIZE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(holder)
	if data.portrait != null:
		var shadow := TextureRect.new()
		shadow.texture = data.portrait
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shadow.size = PORTRAIT_SIZE
		shadow.position = Vector2(2.5, 2.5)
		shadow.modulate = Color(0.02, 0.03, 0.07, 0.8)
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(shadow)
		var icon := TextureRect.new()
		icon.texture = data.portrait
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = PORTRAIT_SIZE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.modulate = data.color
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(icon)
	var bar := ColorRect.new()
	bar.color = data.color
	bar.custom_minimum_size = Vector2(44.0, 4.0)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	var title := UiKit.label_as(data.title, "bold", _ui.body_size + 2, data.color, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(title)
	for line in data.lines:
		box.add_child(UiKit.label_as(line, "bold", _ui.body_size - 4, _ui.text, HORIZONTAL_ALIGNMENT_CENTER))
	return card


func _action_cell(entry: Dictionary, index: int) -> Control:
	var cell := HBoxContainer.new()
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_theme_constant_override("separation", 2)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marker := TextureRect.new()
	marker.texture = UiKit.tinted_texture(UiKit.ARROW_PATH, _ui.accent)
	marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marker.custom_minimum_size = Vector2(20.0, 20.0)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.visible = false
	cell.add_child(marker)
	var button := Button.new()
	button.text = str(entry.get("label", ""))
	UiKit.style_menu_button(button, _ui, _ui.body_size + 2)
	button.pressed.connect(func() -> void: _activate_action(index))
	button.mouse_entered.connect(_select_action.bind(index))
	cell.add_child(button)
	_action_markers.append(marker)
	_action_buttons.append(button)
	return cell


func _rule(color: Color) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in 2:
		var bar := ColorRect.new()
		bar.color = color
		bar.custom_minimum_size = Vector2(130.0, 4.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		if side == 0:
			var spark := TextureRect.new()
			spark.texture = UiKit.tinted_texture(UiKit.SPARK_PATH, color)
			spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			spark.custom_minimum_size = Vector2(18.0, 18.0)
			spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(spark)
	return row
