class_name TuningPanel
extends Control
## Live, auto-generated editor for the current TuningProfile. Every exported
## value gets a widget, and presets can be saved, loaded and reset while playing.

signal profile_replaced(profile: TuningProfile)

const PANEL_WIDTH := 440.0
const PANEL_MARGIN := 12.0
const PANEL_HEIGHT := 696.0
const LABEL_WIDTH := 122.0
const SKIP_PROPERTIES: PackedStringArray = ["resource_name", "resource_local_to_scene", "resource_path", "script"]
const VECTOR_MIN := -3000.0
const VECTOR_MAX := 3000.0
const DEFAULT_INT_HINT := "-100000,100000,1,or_greater,or_lesser"
const MAX_COLOR_PICKERS := 8

var _profile: TuningProfile
var _catalog: InputCatalog
var _panel: PanelContainer
var _scroll: ScrollContainer
var _sections_box: VBoxContainer
var _name_edit: LineEdit
var _preset_option: OptionButton
var _preset_paths: Array[String] = []
var _status_label: Label
var _key_was_down: bool = false
var _ui: UiTune
var _bounds_pass: int = 0
var _scroll_fraction: float = -1.0
var _scroll_hold: int = 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func setup(profile: TuningProfile, catalog: InputCatalog) -> void:
	_profile = profile
	_catalog = catalog
	_rebuild()
	_refresh_presets()


func show_panel() -> void:
	visible = true
	_refit()


## Scrolls the property list (0 = top, 1 = bottom), for captures and tests.
## Applied over a few frames so it lands after the panel has been fitted.
func scroll_to_fraction(fraction: float) -> void:
	_scroll_fraction = clampf(fraction, 0.0, 1.0)
	_scroll_hold = 3


func hide_panel() -> void:
	visible = false


func toggle() -> void:
	visible = not visible
	if visible and _profile != null:
		_refresh_presets()
		_refit()


## Fits the panel once it is visible: hidden controls are never laid out, so
## the bounds have to be measured again when the panel is shown.
func _refit() -> void:
	_bounds_pass = 0
	_apply_panel_bounds.call_deferred()


func _process(_delta: float) -> void:
	if _scroll_fraction >= 0.0 and _scroll != null and _scroll_hold > 0:
		var bar := _scroll.get_v_scroll_bar()
		var span := maxf(bar.max_value - bar.page, 0.0)
		_scroll.scroll_vertical = int(round(span * _scroll_fraction))
		_scroll_hold -= 1
		if _scroll_hold == 0:
			_scroll_fraction = -1.0
	if _catalog == null:
		return
	var down := Input.is_key_pressed(_catalog.debug_panel_key)
	if down and not _key_was_down:
		toggle()
	_key_was_down = down


func _rebuild() -> void:
	if _profile == null:
		return
	_ui = _profile.ui if _profile.ui != null else UiTune.new()
	UiKit.clear_children(self)
	UiKit.apply_theme(self, _ui)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(_ui, Color(0.0, 0.0, 0.0, 0.0), 0.98))
	_panel.position = Vector2(1280.0 - PANEL_WIDTH - PANEL_MARGIN, PANEL_MARGIN)
	_panel.size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	_panel.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := UiKit.label("TUNING PANEL", _ui.heading_size - 4, _ui.accent)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "Close (F2)"
	UiKit.style_button(close_button, _ui)
	close_button.pressed.connect(hide_panel)
	header.add_child(close_button)

	var info := UiKit.label("Edits apply live. Save a preset to keep them.", _ui.small_size, _ui.text_dim)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(info)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll = scroll
	root.add_child(scroll)

	_sections_box = VBoxContainer.new()
	_sections_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_sections_box)
	_build_sections()

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 6)
	root.add_child(save_row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "preset name"
	_name_edit.text = "my-preset"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.style_line_edit(_name_edit, _ui)
	save_row.add_child(_name_edit)
	_add_button(save_row, "Save", _on_save_pressed)

	var load_row := HBoxContainer.new()
	load_row.add_theme_constant_override("separation", 6)
	root.add_child(load_row)
	_preset_option = OptionButton.new()
	_preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.style_option(_preset_option, _ui)
	load_row.add_child(_preset_option)
	_add_button(load_row, "Load", _on_load_pressed)
	_add_button(load_row, "Reset", _on_reset_pressed)

	_status_label = UiKit.label("Presets are stored in user://tuning-presets", _ui.small_size, _ui.text_dim)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_label)
	# Fit the panel to its widest row once the rows have been laid out, and keep
	# it fully on screen (deferred: the scroll content reports a tall minimum
	# size until the first layout pass).
	_bounds_pass = 0
	_apply_panel_bounds.call_deferred()


func _apply_panel_bounds() -> void:
	if _panel == null or not is_instance_valid(_panel) or not is_inside_tree():
		return
	var needed := _panel.get_combined_minimum_size()
	var width := clampf(maxf(PANEL_WIDTH, needed.x), PANEL_WIDTH, 660.0)
	var height := minf(PANEL_HEIGHT, get_viewport_rect().size.y - PANEL_MARGIN * 2.0)
	_panel.position = Vector2(1280.0 - width - PANEL_MARGIN, PANEL_MARGIN)
	_panel.size = Vector2(width, height)
	if absf(_panel.size.y - height) > 0.5 and _bounds_pass < 4:
		# The scroll content still reports a tall minimum on the first pass.
		_bounds_pass += 1
		_apply_panel_bounds.call_deferred()


func _build_sections() -> void:
	for section in _profile.get_sections():
		if section == null:
			continue
		var section_box := VBoxContainer.new()
		section_box.add_theme_constant_override("separation", 4)
		_sections_box.add_child(section_box)
		var header := UiKit.label(_section_title(section).to_upper(), _ui.body_size, _ui.accent)
		section_box.add_child(header)
		for prop in section.get_property_list():
			if not _is_editable_property(prop):
				continue
			_add_property_row(section_box, section, prop)


func _is_editable_property(prop: Dictionary) -> bool:
	var usage: int = int(prop.get("usage", 0))
	if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
		return false
	if (usage & PROPERTY_USAGE_EDITOR) == 0:
		return false
	var prop_name: String = str(prop.get("name", ""))
	return not SKIP_PROPERTIES.has(prop_name)


func _add_property_row(parent: Control, section: Resource, prop: Dictionary) -> void:
	var prop_name: String = str(prop.get("name", ""))
	var prop_type: int = int(prop.get("type", TYPE_NIL))
	var hint: int = int(prop.get("hint", PROPERTY_HINT_NONE))
	var hint_string: String = str(prop.get("hint_string", ""))
	var value: Variant = section.get(prop_name)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var label := UiKit.label(prop_name.capitalize(), _ui.small_size, _ui.text)
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	row.add_child(label)

	var widget: Control = null
	match prop_type:
		TYPE_BOOL:
			var check := CheckBox.new()
			check.button_pressed = bool(value)
			UiKit.style_check(check, _ui)
			check.toggled.connect(func(pressed: bool) -> void: _apply_value(section, prop_name, pressed))
			widget = check
		TYPE_INT:
			if hint == PROPERTY_HINT_ENUM and not hint_string.is_empty():
				widget = _make_enum_option(section, prop_name, int(value), hint_string)
			else:
				var int_hint := hint_string if hint == PROPERTY_HINT_RANGE else DEFAULT_INT_HINT
				widget = _make_spinbox(section, prop_name, float(int(value)), true, int_hint)
		TYPE_FLOAT:
			var float_hint := hint_string if hint == PROPERTY_HINT_RANGE else DEFAULT_INT_HINT
			widget = _make_spinbox(section, prop_name, float(value), false, float_hint)
		TYPE_COLOR:
			widget = _make_color_picker(section, prop_name, value as Color)
		TYPE_VECTOR2:
			widget = _make_vector_editor(section, prop_name, value as Vector2)
		TYPE_ARRAY:
			if prop_name == "colors" and value is Array:
				widget = _make_color_array_editor(section, prop_name, value as Array)
			else:
				widget = UiKit.label("edit in inspector", _ui.small_size, _ui.text_dim)
		_:
			widget = null
	if widget != null:
		widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(widget)


## Dropdown for int properties exported as enums (hint PROPERTY_HINT_ENUM):
## the items are the enum names from the hint string, selected = int value.
func _make_enum_option(section: Resource, prop_name: String, current: int, hint_string: String) -> OptionButton:
	var option := OptionButton.new()
	UiKit.style_option(option, _ui)
	var names := hint_string.split(",")
	for index in names.size():
		option.add_item(names[index].split(":")[0].strip_edges(), index)
	option.selected = clampi(current, 0, maxi(names.size() - 1, 0))
	option.item_selected.connect(func(index: int) -> void: _apply_value(section, prop_name, index))
	return option


func _make_spinbox(section: Resource, prop_name: String, current: float, integer: bool, hint_string: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.custom_minimum_size = Vector2(78.0, 0.0)
	var parts := hint_string.split(",")
	var min_part: String = parts[0] if parts.size() > 0 else ""
	var max_part: String = parts[1] if parts.size() > 1 else ""
	var step_part: String = parts[2] if parts.size() > 2 else ""
	spin.min_value = min_part.to_float() if min_part != "" else -100000.0
	spin.max_value = max_part.to_float() if max_part != "" else 100000.0
	spin.step = step_part.to_float() if step_part != "" else (1.0 if integer else 0.01)
	spin.allow_greater = hint_string.contains("or_greater")
	spin.allow_lesser = hint_string.contains("or_lesser")
	spin.rounded = integer
	spin.value = current
	spin.update_on_text_changed = false
	spin.select_all_on_focus = true
	spin.value_changed.connect(func(new_value: float) -> void:
		if integer:
			_apply_value(section, prop_name, int(round(new_value)))
		else:
			_apply_value(section, prop_name, new_value)
	)
	return spin


func _make_color_picker(section: Resource, prop_name: String, current: Color) -> Control:
	return _swatch_picker(current, Vector2(104.0, 22.0), true, func(color: Color) -> void: _apply_value(section, prop_name, color))


## A ColorPickerButton inside a chunky pixel swatch frame. The picker itself
## is a bare colour chip (ColorPickerButton draws its own swatch), so the
## frame gives it the same dark outline and hover accent as every other widget.
func _swatch_picker(current: Color, swatch_size: Vector2, edit_alpha: bool, on_color: Callable) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.swatch_frame_style(_ui, false))
	frame.tooltip_text = "Click to pick a colour"
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	var picker := ColorPickerButton.new()
	picker.color = current
	picker.edit_alpha = edit_alpha
	picker.custom_minimum_size = swatch_size
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.style_swatch_picker(picker, _ui)
	picker.color_changed.connect(on_color)
	picker.mouse_entered.connect(func() -> void: frame.add_theme_stylebox_override("panel", UiKit.swatch_frame_style(_ui, true)))
	picker.mouse_exited.connect(func() -> void: frame.add_theme_stylebox_override("panel", UiKit.swatch_frame_style(_ui, false)))
	frame.add_child(picker)
	return frame


func _make_vector_editor(section: Resource, prop_name: String, current: Vector2) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var spin_x := SpinBox.new()
	spin_x.custom_minimum_size = Vector2(64.0, 0.0)
	spin_x.min_value = VECTOR_MIN
	spin_x.max_value = VECTOR_MAX
	spin_x.step = 1.0
	spin_x.value = current.x
	spin_x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_x.prefix = "x "
	box.add_child(spin_x)
	var spin_y := SpinBox.new()
	spin_y.custom_minimum_size = Vector2(64.0, 0.0)
	spin_y.min_value = VECTOR_MIN
	spin_y.max_value = VECTOR_MAX
	spin_y.step = 1.0
	spin_y.value = current.y
	spin_y.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_y.prefix = "y "
	box.add_child(spin_y)
	var apply := func(_value: float) -> void:
		_apply_value(section, prop_name, Vector2(spin_x.value, spin_y.value))
	spin_x.value_changed.connect(apply)
	spin_y.value_changed.connect(apply)
	return box


func _make_color_array_editor(section: Resource, prop_name: String, current: Array) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var count := mini(current.size(), MAX_COLOR_PICKERS)
	for index in count:
		var swatch := _swatch_picker(current[index] as Color, Vector2(22.0, 18.0), false, func(color: Color) -> void:
			var existing := section.get(prop_name) as Array
			var copy: Array[Color] = []
			for item: Color in existing:
				copy.append(item)
			if index < copy.size():
				copy[index] = color
			_apply_value(section, prop_name, copy)
		)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(swatch)
	return box


func _apply_value(section: Resource, prop_name: String, value: Variant) -> void:
	section.set(prop_name, value)
	_set_status("Edited. Save a preset to keep the change.")


func _add_button(parent: Control, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	UiKit.style_button(button, _ui)
	button.pressed.connect(callback)
	parent.add_child(button)


## Picks a preset in the dropdown without loading it yet. Returns false if unknown.
func select_preset(path: String) -> bool:
	_refresh_presets()
	var index := _preset_paths.find(path)
	if index < 0 or _preset_option == null:
		return false
	_preset_option.select(index)
	return true


## Loads the preset currently picked in the dropdown and swaps the profile live.
func load_selected_preset() -> void:
	_on_load_pressed()


## Resets to the shipped default profile and swaps it live.
func reset_profile() -> void:
	_on_reset_pressed()


func _refresh_presets() -> void:
	if _preset_option == null:
		return
	_preset_paths = TuningStore.list_preset_paths()
	_preset_option.clear()
	if _preset_paths.is_empty():
		_preset_option.add_item("(no presets yet)")
	else:
		for path in _preset_paths:
			_preset_option.add_item(TuningStore.preset_label(path))
		_preset_option.select(0)


func _on_save_pressed() -> void:
	var path := TuningStore.save_preset(_profile, _name_edit.text)
	if path.is_empty():
		_set_status("Could not save that preset name.")
		return
	_refresh_presets()
	var label := TuningStore.preset_label(path)
	for index in _preset_paths.size():
		if _preset_paths[index] == path:
			_preset_option.select(index)
	_set_status("Saved preset '%s'." % label)


func _on_load_pressed() -> void:
	var index := _preset_option.selected
	if index < 0 or index >= _preset_paths.size():
		_set_status("Pick a preset to load first.")
		return
	var path := _preset_paths[index]
	var loaded := TuningStore.load_profile(path)
	_replace_profile(loaded)
	_set_status("Loaded preset '%s'." % TuningStore.preset_label(path))


func _on_reset_pressed() -> void:
	_replace_profile(TuningStore.load_default())
	_set_status("Reset to the default tuning.")


func _replace_profile(new_profile: TuningProfile) -> void:
	_profile = new_profile
	_rebuild()
	_refresh_presets()
	profile_replaced.emit(new_profile)


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


func _section_title(section: Resource) -> String:
	if not section.resource_name.is_empty():
		return section.resource_name
	if section is PlayerTune:
		return "Player"
	if section is BallTune:
		return "Ball"
	if section is TargetTune:
		return "Target"
	if section is RoundTune:
		return "Round"
	if section is FeedbackTune:
		return "Feedback"
	if section is EnemyTune:
		return "Enemy"
	if section is UiTune:
		return "UI"
	return section.get_class()
