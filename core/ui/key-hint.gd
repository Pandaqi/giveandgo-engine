class_name KeyHint
extends HBoxContainer
## A row of pixel keycaps (key or button labels) plus a one-word action, e.g.
## [SPACE] JUMP or [RB] DASH. Used by the tutorial, login, world map and menus
## so every on-screen explanation is a KEY ICON + the action it does.

var _ui: UiTune
var _font_size: int = 15


## Builds a hint row. `keys` are short keycap labels ("SPACE", "A", "RB"...).
static func make(ui: UiTune, keys: Array[String], word: String, color: Color, font_size: int = -1) -> KeyHint:
	var row := KeyHint.new()
	row.setup(ui, keys, word, color, font_size)
	return row


func setup(ui: UiTune, keys: Array[String], word: String, color: Color, font_size: int = -1) -> void:
	_ui = ui
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font_size = font_size if font_size > 0 else maxi(ui.small_size + 1, 12)
	for key_text: String in keys:
		add_child(_make_keycap(key_text))
	if not word.is_empty():
		var text := UiKit.label_as(word, "bold", _font_size, color)
		text.add_theme_constant_override("outline_size", 4)
		text.add_theme_color_override("font_outline_color", UiTheme.OUTLINE)
		UiKit.add_shadow(text, Vector2(1.5, 2.0))
		add_child(text)


func _make_keycap(text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", UiKit.keycap_style(_ui))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_size := maxi(_font_size - 3, 9)
	var estimated := float(text.length()) * float(key_size) * 0.72 + 14.0
	cap.custom_minimum_size = Vector2(maxf(estimated, float(key_size) + 14.0), 0.0)
	var label := UiKit.label_as(text, "bold", key_size, _ui.text, HORIZONTAL_ALIGNMENT_CENTER)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cap.add_child(label)
	return cap


## Short display label for a keyboard key ("Space" -> "SPACE", arrows -> glyphs).
static func key_label(keycode: int) -> String:
	var text := OS.get_keycode_string(keycode as Key)
	if text.length() == 1:
		return text.to_upper()
	match keycode:
		KEY_SPACE:
			return "SPACE"
		KEY_SHIFT:
			return "SHIFT"
		KEY_LEFT:
			return "←"
		KEY_RIGHT:
			return "→"
		KEY_UP:
			return "↑"
		KEY_DOWN:
			return "↓"
		KEY_ENTER, KEY_KP_ENTER:
			return "ENTER"
		KEY_ESCAPE:
			return "ESC"
		KEY_BACKSPACE:
			return "BACK"
		KEY_PERIOD:
			return "."
		KEY_COMMA:
			return ","
		KEY_SLASH:
			return "/"
	return text.to_upper()


static func mouse_label(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT:
			return "LMB"
		MOUSE_BUTTON_RIGHT:
			return "RMB"
		MOUSE_BUTTON_MIDDLE:
			return "MMB"
	return "MB"


## Short button label for a gamepad button (Xbox layout names).
static func gamepad_label(button: int) -> String:
	match button:
		JOY_BUTTON_A:
			return "A"
		JOY_BUTTON_B:
			return "B"
		JOY_BUTTON_X:
			return "X"
		JOY_BUTTON_Y:
			return "Y"
		JOY_BUTTON_LEFT_SHOULDER:
			return "LB"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "RB"
		JOY_BUTTON_LEFT_STICK:
			return "L3"
		JOY_BUTTON_RIGHT_STICK:
			return "R3"
		JOY_BUTTON_START:
			return "START"
		JOY_BUTTON_BACK:
			return "BACK"
		JOY_BUTTON_DPAD_UP:
			return "↑"
		JOY_BUTTON_DPAD_DOWN:
			return "↓"
		JOY_BUTTON_DPAD_LEFT:
			return "←"
		JOY_BUTTON_DPAD_RIGHT:
			return "→"
	return "%d" % button
