class_name JoinCards
extends VBoxContainer
## Compact join status: one open seat tile per player slot with a Leave link for
## joined players, plus a hint line listing free devices. Rebuilt on each
## join/leave. No boxes: bold seat labels in the player colour sit straight on
## the backdrop.

signal leave_requested(slot: int)

const SEAT_MIN_SIZE := Vector2(190.0, 0.0)
const STATUS_WIDTH := 178.0


func setup(ui: UiTune, hub: InputHub, player_tune: PlayerTune) -> void:
	UiKit.apply_theme(self, ui)
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for slot in hub.max_players():
		row.add_child(_make_seat(ui, hub, player_tune, slot))
	var hint := UiKit.caption(_hint_text(hub), ui.small_size - 1, ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)


func _make_seat(ui: UiTune, hub: InputHub, player_tune: PlayerTune, slot: int) -> Control:
	var scheme := hub.scheme_for_slot(slot)
	var slot_color := player_tune.color_for_slot(slot) if player_tune != null else ui.text
	var joined := scheme != null
	var column := VBoxContainer.new()
	column.custom_minimum_size = SEAT_MIN_SIZE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 1)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	var name_label := UiKit.heading("P%d" % (slot + 1), ui.heading_size - 6, slot_color if joined else ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER, 5)
	top.add_child(name_label)
	if joined:
		var leave := Button.new()
		leave.text = "Leave"
		UiKit.style_menu_button(leave, ui, maxi(ui.small_size - 3, 10))
		leave.add_theme_color_override("font_color", ui.text_dim)
		leave.pressed.connect(func() -> void: leave_requested.emit(slot))
		top.add_child(leave)
	var status_text := scheme.label if joined else "press any button"
	var status := UiKit.caption(status_text, ui.small_size - 2, ui.text if joined else ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(STATUS_WIDTH, 0.0)
	column.add_child(status)
	return column


func _hint_text(hub: InputHub) -> String:
	if not hub.has_free_slot():
		return "All %d seats are in. Ready when you are!" % hub.max_players()
	var schemes := hub.unassigned_schemes()
	if schemes.is_empty():
		return "All connected devices are in. Plug in a gamepad any time!"
	var parts: Array[String] = []
	for scheme in schemes:
		parts.append("%s: %s" % [scheme.label, scheme.hint])
	return "   ·   ".join(parts)
