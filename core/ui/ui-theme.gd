class_name UiTheme
extends RefCounted
## One pixel theme for the whole project, built from UiTune: Pixeloid fonts
## (bold for buttons/headings, body for text, mono for small labels), the
## crafted nine-patch panel and button styles, pixel checkbox, spinner and
## scrollbar styles, outline colour and text sizes. UiKit.apply_theme()
## assigns it to each UI root so the whole game speaks one visual language.

const OUTLINE := Color(0.05, 0.05, 0.12, 0.95)

static var _cache: Theme
static var _cache_key: String = ""


static func build(ui: UiTune) -> Theme:
	if ui == null:
		ui = UiTune.new()
	var key := "%s|%s|%s|%s|%d|%d|%d|%d|%.2f" % [
		ui.text, ui.text_dim, ui.panel_border, ui.accent,
		ui.title_size, ui.heading_size, ui.body_size, ui.small_size, UiKit.text_scale,
	]
	if _cache != null and key == _cache_key:
		return _cache
	var theme := Theme.new()
	var body := UiKit.font(UiKit.FONT_BODY)
	var bold := UiKit.font(UiKit.FONT_BOLD)
	theme.default_font = body
	theme.default_font_size = UiKit.scaled(ui.body_size)

	theme.set_font("font", "Label", body)
	theme.set_font_size("font_size", "Label", UiKit.scaled(ui.body_size))
	theme.set_color("font_color", "Label", ui.text)
	theme.set_color("font_outline_color", "Label", OUTLINE)

	for type_name: String in ["Button", "OptionButton"]:
		theme.set_font("font", type_name, bold)
		theme.set_font_size("font_size", type_name, UiKit.scaled(ui.body_size))
	theme.set_color("font_color", "Button", ui.text)
	theme.set_color("font_hover_color", "Button", ui.accent)
	theme.set_color("font_pressed_color", "Button", ui.accent)
	theme.set_color("font_focus_color", "Button", ui.accent)
	theme.set_color("font_disabled_color", "Button", ui.text_dim)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "Button", UiKit.button_box(state, ui))
	theme.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	theme.set_color("font_color", "OptionButton", ui.text)
	theme.set_color("font_hover_color", "OptionButton", ui.accent)
	theme.set_color("font_pressed_color", "OptionButton", ui.accent)
	theme.set_color("font_focus_color", "OptionButton", ui.accent)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "OptionButton", UiKit.button_box(state, ui))

	theme.set_font("font", "CheckBox", body)
	theme.set_font_size("font_size", "CheckBox", UiKit.scaled(ui.small_size))
	theme.set_color("font_color", "CheckBox", ui.text)
	theme.set_color("font_hover_color", "CheckBox", ui.accent)
	theme.set_color("font_pressed_color", "CheckBox", ui.accent)
	theme.set_color("font_focus_color", "CheckBox", ui.accent)
	var check_on := UiKit.texture(UiKit.CHECK_ON_PATH)
	var check_off := UiKit.texture(UiKit.CHECK_OFF_PATH)
	if check_on != null and check_off != null:
		for name: String in ["checked", "checked_disabled"]:
			theme.set_icon(name, "CheckBox", check_on)
		for name: String in ["unchecked", "unchecked_disabled"]:
			theme.set_icon(name, "CheckBox", check_off)
	theme.set_constant("h_separation", "CheckBox", 8)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())

	var updown := UiKit.texture(UiKit.SPIN_PATH)
	if updown != null:
		theme.set_icon("updown", "SpinBox", updown)
		theme.set_icon("updown_disabled", "SpinBox", updown)

	for bar_name: String in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", bar_name, UiKit.scroll_style(ui, "scroll"))
		theme.set_stylebox("scroll_focus", bar_name, UiKit.scroll_style(ui, "scroll"))
		theme.set_stylebox("grabber", bar_name, UiKit.scroll_style(ui, "grabber"))
		theme.set_stylebox("grabber_highlight", bar_name, UiKit.scroll_style(ui, "grabber_highlight"))
		theme.set_stylebox("grabber_pressed", bar_name, UiKit.scroll_style(ui, "grabber_pressed"))

	theme.set_stylebox("panel", "PopupMenu", UiKit.panel_style(ui, ui.accent, 1.0))
	theme.set_stylebox("hover", "PopupMenu", UiKit.button_box("hover", ui))
	theme.set_font("font", "PopupMenu", body)
	theme.set_font_size("font_size", "PopupMenu", UiKit.scaled(ui.small_size))
	theme.set_color("font_color", "PopupMenu", ui.text)
	theme.set_color("font_hover_color", "PopupMenu", ui.accent)
	theme.set_color("font_disabled_color", "PopupMenu", ui.text_dim)
	theme.set_constant("v_separation", "PopupMenu", 4)

	theme.set_stylebox("panel", "TooltipPanel", UiKit.panel_style(ui, ui.panel_border, 1.0))
	theme.set_font("font", "TooltipLabel", body)
	theme.set_font_size("font_size", "TooltipLabel", UiKit.scaled(ui.small_size))
	theme.set_color("font_color", "TooltipLabel", ui.text)

	theme.set_font("font", "LineEdit", body)
	theme.set_font_size("font_size", "LineEdit", UiKit.scaled(ui.small_size))
	theme.set_color("font_color", "LineEdit", ui.text)
	theme.set_color("font_placeholder_color", "LineEdit", ui.text_dim)
	theme.set_color("caret_color", "LineEdit", ui.accent)
	theme.set_stylebox("normal", "LineEdit", UiKit.field_box(ui, false))
	theme.set_stylebox("focus", "LineEdit", UiKit.field_box(ui, true))

	_cache_key = key
	_cache = theme
	return theme
