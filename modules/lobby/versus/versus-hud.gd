class_name VersusHud
extends Control
## Duel scoreboard along the top edge: one card per duelist with their colour,
## one pip per remaining life, hit points and an OUT tag when eliminated.
## Rebuilt only when the duel state changes (hits, eliminations).

const LAYOUT_SIZE := Vector2(1280.0, 720.0)
const PIP_SIZE := Vector2(12.0, 14.0)

var _ui: UiTune
var _picks: PlayerPicks


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func setup(ui: UiTune, picks: PlayerPicks = null) -> void:
	_ui = ui
	_picks = picks
	UiKit.apply_theme(self, ui)


func open() -> void:
	visible = true


func close() -> void:
	visible = false


func update_board(rules: VersusRules) -> void:
	if _ui == null or rules == null:
		return
	UiKit.clear_children(self)
	PopStyle.add_finish_band(self, Vector2(0.0, 0.0), LAYOUT_SIZE.x, _ui.accent, 16.0)
	PopStyle.add_finish_band(self, Vector2(0.0, LAYOUT_SIZE.y - 16.0), LAYOUT_SIZE.x, PopStyle.POP_YELLOW, 16.0, true)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	row.position = Vector2(0.0, 12.0)
	row.size = Vector2(LAYOUT_SIZE.x, 0.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for slot in rules.order:
		row.add_child(_make_card(rules, slot))


func _make_card(rules: VersusRules, slot: int) -> Control:
	var color := _picks.color_of(slot) if _picks != null else _ui.accent
	var out := rules.is_eliminated(slot)
	var card := VBoxContainer.new()
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 2)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(UiKit.heading("P%d" % (slot + 1), _ui.heading_size - 8, color.darkened(0.28) if out else color, HORIZONTAL_ALIGNMENT_CENTER, 5))
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 4)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pips)
	if out:
		pips.add_child(UiKit.caption("OUT", _ui.small_size - 1, _ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		for _i in rules.lives_of(slot):
			var pip := ColorRect.new()
			pip.color = color
			pip.custom_minimum_size = PIP_SIZE
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips.add_child(pip)
	var score_text := "HITS %d" % rules.score_of(slot)
	pips.add_child(UiKit.caption("  " + score_text, _ui.small_size - 1, _ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER))
	return card
