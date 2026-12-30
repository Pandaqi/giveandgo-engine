class_name Scoreboard
extends Node2D
## In-map score plaque: a carved stone tablet bolted into the arena, tinted by
## the theme accent, with the run score written on it. Basic campaign levels
## have no plaque; levels that set a scoreboard cell place one here.

const SIZE := Vector2(100.0, 46.0)
const FONT_SIZE := 20
const CAPTION_SIZE := 8
const CHAMFER := 5.0
const STONE_DARK := Color(0.09, 0.08, 0.12, 0.96)
const STONE_BODY := Color(0.29, 0.26, 0.32, 0.97)
const STONE_HI := Color(0.52, 0.48, 0.54, 0.9)
const STONE_LOW := Color(0.17, 0.15, 0.2, 0.95)
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.35)

var _accent: Color = Color(1.0, 0.82, 0.35, 1.0)
var _label: Label
var _caption: Label


func _init() -> void:
	z_index = 1
	_caption = Label.new()
	_caption.text = "SCORE"
	_caption.position = Vector2(-SIZE.x * 0.5, -SIZE.y * 0.5 + 5.0)
	_caption.size = Vector2(SIZE.x, 10.0)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_override("font", UiKit.font("mono"))
	_caption.add_theme_font_size_override("font_size", CAPTION_SIZE)
	_caption.add_theme_color_override("font_color", Color(1.0, 0.93, 0.74, 0.95))
	_caption.add_theme_constant_override("outline_size", 4)
	_caption.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.09, 0.95))
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)
	_label = Label.new()
	_label.position = Vector2(-SIZE.x * 0.5, -SIZE.y * 0.5 + 11.0)
	_label.size = Vector2(SIZE.x, SIZE.y - 15.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UiKit.font("body"))
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.86, 1.0))
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func setup(accent: Color) -> void:
	_accent = accent
	_caption.add_theme_color_override("font_color", accent.lightened(0.35))
	queue_redraw()


func set_score(value: int) -> void:
	_label.text = "%d" % value


func score_text() -> String:
	return _label.text


func accent_color() -> Color:
	return _accent


func _octagon(offset: Vector2) -> PackedVector2Array:
	var hw := SIZE.x * 0.5
	var hh := SIZE.y * 0.5
	var c := CHAMFER
	return PackedVector2Array([
		Vector2(-hw + c, -hh) + offset, Vector2(hw - c, -hh) + offset, Vector2(hw, -hh + c) + offset,
		Vector2(hw, hh - c) + offset, Vector2(hw - c, hh) + offset, Vector2(-hw + c, hh) + offset,
		Vector2(-hw, hh - c) + offset, Vector2(-hw, -hh + c) + offset,
	])


func _draw() -> void:
	var hw := SIZE.x * 0.5
	var hh := SIZE.y * 0.5
	var plate := _octagon(Vector2.ZERO)
	# Drop shadow, then the dark stone rim and the lighter carved face.
	draw_colored_polygon(_octagon(Vector2(3.0, 4.0)), SHADOW_COLOR)
	draw_colored_polygon(plate, STONE_DARK)
	var inner := PackedVector2Array()
	for point in plate:
		inner.append(point * 0.9)
	draw_colored_polygon(inner, STONE_BODY)
	# Bevel: light top-left strokes, dark bottom-right strokes.
	draw_line(plate[0] + Vector2(2.0, 2.0), plate[1] + Vector2(-2.0, 2.0), STONE_HI, 1.0)
	draw_line(plate[0] + Vector2(2.0, 2.0), plate[7] + Vector2(2.0, -2.0), STONE_HI, 1.0)
	draw_line(plate[4] + Vector2(-2.0, -2.0), plate[5] + Vector2(2.0, -2.0), STONE_LOW, 2.0)
	draw_line(plate[3] + Vector2(-2.0, -2.0), plate[4] + Vector2(-2.0, 2.0), STONE_LOW, 2.0)
	# Accent inlays: a thin top rule, a bottom rule and two brass studs.
	draw_line(Vector2(-hw + 10.0, -hh + 3.0), Vector2(hw - 10.0, -hh + 3.0), _accent, 2.0)
	draw_line(Vector2(-hw + 14.0, hh - 4.0), Vector2(hw - 14.0, hh - 4.0), Color(_accent, 0.85), 2.0)
	for side: float in [-1.0, 1.0]:
		var stud := Vector2(side * (hw - 8.0), 2.0)
		draw_circle(stud, 3.0, STONE_DARK)
		draw_circle(stud, 2.0, _accent)
		draw_circle(stud + Vector2(-0.6, -0.6), 0.8, Color(1.0, 1.0, 1.0, 0.8))
	# Three small rune notches under the number.
	for index in 3:
		var x := -10.0 + float(index) * 10.0
		draw_line(Vector2(x, hh - 7.0), Vector2(x + 4.0, hh - 10.0), Color(_accent, 0.75), 1.5)
