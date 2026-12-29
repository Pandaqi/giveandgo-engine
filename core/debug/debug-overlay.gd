class_name DebugOverlay
extends Control
## Toggleable text overlay with live gameplay numbers (F1 by default).

const PANEL_POS := Vector2(14.0, 108.0)
const PANEL_WIDTH := 360.0

var _catalog: InputCatalog
var _panel: PanelContainer
var _label: Label
var _key_was_down: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func setup(catalog: InputCatalog, ui: UiTune, panel_position: Vector2 = PANEL_POS) -> void:
	_catalog = catalog
	UiKit.apply_theme(self, ui)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(ui, Color(0.0, 0.0, 0.0, 0.0), 0.86))
	_panel.position = panel_position
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_label = UiKit.label("", maxi(ui.small_size - 2, 10), ui.text)
	_label.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_panel.add_child(_label)


func show_overlay() -> void:
	visible = true


func hide_overlay() -> void:
	visible = false


func is_overlay_visible() -> bool:
	return visible


func set_lines(lines: PackedStringArray) -> void:
	if _label != null:
		_label.text = "\n".join(lines)


func _process(_delta: float) -> void:
	if _catalog == null:
		return
	var down := Input.is_key_pressed(_catalog.debug_overlay_key)
	if down and not _key_was_down:
		visible = not visible
	_key_was_down = down
