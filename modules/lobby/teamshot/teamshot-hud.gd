class_name TeamshotHud
extends Control
## Teamshot HUD: shared clock, team score, shared lives and the live team
## chain on the left; one portrait row per teammate with their points on the
## right. Pops and banners mirror ArcadeHud so every mode reads the same.

const LAYOUT_SIZE := Vector2(1280.0, 720.0)
const VIEW_ZOOM := 1.25
const DEFAULT_VIEW_CENTER := Vector2(512.0, 288.0)
const TOP_LEFT_POS := Vector2(16.0, 12.0)
const TEAM_WIDTH := 232.0
const POPUP_WIDTH := 280.0
const POPUP_HEIGHT := 40.0

var _ui: UiTune
var _feedback: FeedbackTune
var _popup_layer: Control
var _time_label: Label
var _time_bar: ProgressBar
var _score_label: Label
var _lives_row: HBoxContainer
var _chain_label: Label
var _chain_title: String = "PASS CHAIN"
var _weekly_label: Label
var _team_box: VBoxContainer
var _member_rows: Dictionary = {}
var _member_signature: String = ""
var _lives_signature: String = ""
var _view_center: Vector2 = DEFAULT_VIEW_CENTER
var _view_zoom: float = VIEW_ZOOM


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func setup(ui: UiTune, feedback: FeedbackTune) -> void:
	_ui = ui
	_feedback = feedback
	_rebuild()


func apply_ui(ui: UiTune, feedback: FeedbackTune) -> void:
	_ui = ui
	_feedback = feedback
	_rebuild()


func set_view_center(center: Vector2) -> void:
	_view_center = center


func set_view_zoom(zoom: float) -> void:
	_view_zoom = maxf(zoom, 0.1)


func open() -> void:
	visible = true


func close() -> void:
	visible = false


## Chain caption for the active ruleset ("PASS CHAIN" or "BOOMERANG CHAIN").
func set_chain_title(title: String) -> void:
	_chain_title = title if not title.is_empty() else "PASS CHAIN"


## Weekly mode line under the chain (empty hides it).
func set_weekly(text: String) -> void:
	if _weekly_label == null:
		return
	_weekly_label.text = text
	_weekly_label.visible = not text.is_empty()


## `members` is one dictionary per teammate: slot, color, character, points, passes.
func update_stats(score: int, time_left: float, max_time: float, lives_left: int, max_lives: int,
		multiplier: int, passes: int, members: Array) -> void:
	if _ui == null:
		return
	var seconds := maxi(int(ceil(time_left)), 0)
	_time_label.text = "TIME  %d:%02d" % [floori(float(seconds) / 60.0), seconds % 60]
	_time_label.add_theme_color_override("font_color", _ui.bad if seconds <= 10 else _ui.accent)
	_time_bar.max_value = maxf(max_time, 1.0)
	_time_bar.value = clampf(time_left, 0.0, maxf(max_time, 1.0))
	_score_label.text = "TEAM SCORE  %s" % UiKit.format_number(score)
	_chain_label.text = "%s  x%d%s  ·  %d PASSES" % [_chain_title, multiplier, "  HOT!" if multiplier >= 3 else "", passes]
	_chain_label.add_theme_color_override("font_color", _ui.accent if multiplier >= 3 else _ui.text_dim)
	_update_lives(lives_left, max_lives)
	_update_members(members)


func show_popup(world_position: Vector2, text: String, color: Color) -> void:
	if _ui == null or _popup_layer == null:
		return
	var label := UiKit.label_as(text, "bold", _ui.popup_size - 8, color, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.add_outline(label, 8)
	UiKit.add_shadow(label, Vector2(2.0, 2.0))
	label.size = Vector2(POPUP_WIDTH, POPUP_HEIGHT)
	label.pivot_offset = label.size * 0.5
	label.position = (world_position - _view_center) * _view_zoom + LAYOUT_SIZE * 0.5 - label.size * 0.5
	_popup_layer.add_child(label)
	label.scale = Vector2(0.6, 0.6)
	var scale_time := _feedback.popup_scale_time if _feedback != null else 0.14
	var fade_time := _feedback.popup_fade_time if _feedback != null else 0.85
	var rise := _feedback.popup_rise if _feedback != null else 46.0
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, scale_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "position:y", label.position.y - rise, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, fade_time * 0.45).set_delay(fade_time * 0.55)
	tween.chain().tween_callback(label.queue_free)


func show_banner(text: String, color: Color) -> void:
	if _ui == null or _popup_layer == null:
		return
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(1000.0, 130.0)
	holder.position = Vector2((LAYOUT_SIZE.x - holder.size.x) * 0.5, 190.0)
	_popup_layer.add_child(holder)
	var title := UiKit.heading(text, _ui.title_size - 6, color, HORIZONTAL_ALIGNMENT_CENTER, 12)
	holder.add_child(title)
	var in_time := _feedback.banner_in_time if _feedback != null else 0.22
	var hold_time := _feedback.banner_hold_time if _feedback != null else 0.6
	var out_time := _feedback.banner_out_time if _feedback != null else 0.25
	holder.modulate.a = 0.0
	var tween := holder.create_tween()
	tween.tween_property(holder, "modulate:a", 1.0, in_time * 0.6)
	tween.tween_interval(hold_time)
	tween.tween_property(holder, "modulate:a", 0.0, out_time)
	tween.chain().tween_callback(holder.queue_free)


func _update_lives(lives_left: int, max_lives: int) -> void:
	var signature := "%d/%d" % [lives_left, max_lives]
	if signature == _lives_signature:
		return
	_lives_signature = signature
	UiKit.clear_children(_lives_row)
	var caption := _stat_label("TEAM LIVES", _ui.text_dim)
	_lives_row.add_child(caption)
	for index in maxi(max_lives, 0):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(10.0, 14.0)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.color = _ui.bad if index < lives_left else Color(0.2, 0.2, 0.3, 0.75)
		_lives_row.add_child(pip)


func _update_members(members: Array) -> void:
	var signature := ""
	for member: Dictionary in members:
		signature += "%d:%d:%s|" % [int(member.get("slot", 0)), int(member.get("character", 0)), (member.get("color", Color.WHITE) as Color).to_html()]
	if signature != _member_signature:
		_member_signature = signature
		_rebuild_members(members)
	for member: Dictionary in members:
		var row: Dictionary = _member_rows.get(int(member.get("slot", -1)), {})
		var points_label := row.get("points") as Label
		if points_label != null:
			points_label.text = "%s PTS" % UiKit.format_number(int(member.get("points", 0)))


func _rebuild_members(members: Array) -> void:
	UiKit.clear_children(_team_box)
	_member_rows = {}
	for member: Dictionary in members:
		var slot := int(member.get("slot", 0))
		var color: Color = member.get("color", Color.WHITE)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 7)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.texture = PlayerPortrait.texture(int(member.get("character", 0)), color)
		icon.custom_minimum_size = Vector2(30.0, 30.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var name_label := _stat_label("P%d" % (slot + 1), color)
		row.add_child(name_label)
		var points_label := _stat_label("0 PTS", _ui.text)
		points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		points_label.custom_minimum_size = Vector2(86.0, 0.0)
		row.add_child(points_label)
		_team_box.add_child(row)
		_member_rows[slot] = {"points": points_label}


func _stat_label(text: String, color: Color) -> Label:
	var label := UiKit.label_as(text, "bold", _ui.body_size - 3, color)
	UiKit.add_outline(label, 5)
	UiKit.add_shadow(label, Vector2(1.5, 2.0))
	return label


func _rebuild() -> void:
	if _ui == null:
		return
	UiKit.clear_children(self)
	UiKit.apply_theme(self, _ui)
	PopStyle.add_finish_band(self, Vector2(0.0, 0.0), LAYOUT_SIZE.x, _ui.accent, 16.0)
	PopStyle.add_finish_band(self, Vector2(0.0, LAYOUT_SIZE.y - 16.0), LAYOUT_SIZE.x, PopStyle.POP_YELLOW, 16.0, true)
	_popup_layer = Control.new()
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_popup_layer)
	_member_signature = ""
	_lives_signature = ""

	# No HUD box: hard outlines and shadows keep the stats readable on any tile.
	var column := VBoxContainer.new()
	column.position = TOP_LEFT_POS
	column.add_theme_constant_override("separation", 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_time_label = UiKit.heading("TIME  0:00", _ui.heading_size + 2, _ui.accent, HORIZONTAL_ALIGNMENT_LEFT, 8)
	column.add_child(_time_label)
	_time_bar = ProgressBar.new()
	_time_bar.show_percentage = false
	_time_bar.custom_minimum_size = Vector2(300.0, 10.0)
	_time_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.style_bar(_time_bar, _ui.accent)
	column.add_child(_time_bar)
	_score_label = _stat_label("TEAM SCORE  0", _ui.text)
	column.add_child(_score_label)
	_lives_row = HBoxContainer.new()
	_lives_row.add_theme_constant_override("separation", 5)
	_lives_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_lives_row)
	_chain_label = _stat_label("%s  x1" % _chain_title, _ui.text_dim)
	column.add_child(_chain_label)
	_weekly_label = _stat_label("", _ui.accent)
	_weekly_label.visible = false
	column.add_child(_weekly_label)

	_team_box = VBoxContainer.new()
	_team_box.position = Vector2(LAYOUT_SIZE.x - TEAM_WIDTH - 16.0, 12.0)
	_team_box.custom_minimum_size = Vector2(TEAM_WIDTH, 0.0)
	_team_box.add_theme_constant_override("separation", 4)
	_team_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_team_box)
	if _ui.show_controls_hint:
		var hint := UiKit.caption("PASS TO A TEAMMATE TO RAISE THE CHAIN — POP MONSTERS TO CASH IT IN  ·  ESC PAUSE  ·  F1 DEBUG  ·  F2 TUNING", _ui.small_size - 2, _ui.text_dim)
		add_child(hint)
		hint.position = Vector2(18.0, LAYOUT_SIZE.y - 30.0)
