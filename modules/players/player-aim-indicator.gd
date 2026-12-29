class_name PlayerAimIndicator
extends Node2D
## Big pixel aim arrow drawn while the player holds a ball and aims (aim mode).
## Drawn in the player's local space, starting just past the held ball: dashed
## blocks along the aim direction, a solid arrowhead, a dark outline and the
## player's colour so every player can read it at a glance. The player clamps
## the length to the first wall through `set_aim`.

const DASH := 14.0
const GAP := 6.0
const OUTLINE := 3.0
const HEAD_LENGTH_SCALE := 2.7
const HEAD_HALF_SCALE := 2.1

var _active: bool = false
var _direction: Vector2 = Vector2.RIGHT
var _start: float = 30.0
var _length: float = 110.0
var _width: float = 6.0
var _color: Color = Color(1.0, 0.95, 0.55, 1.0)
var _time: float = 0.0


func set_aim(active: bool, direction: Vector2, start: float, length: float, width: float, tint: Color) -> void:
	var changed := active != _active or direction != _direction or not is_equal_approx(start, _start) \
		or not is_equal_approx(length, _length) or not is_equal_approx(width, _width) or tint != _color
	_active = active
	if direction.length_squared() > 0.000001:
		_direction = direction.normalized()
	_start = start
	_length = length
	_width = maxf(width, 1.5)
	# Brighten the player tint so the arrow reads on any arena background.
	_color = Color(
		lerpf(tint.r, 1.0, 0.35), lerpf(tint.g, 1.0, 0.3), lerpf(tint.b, 0.95, 0.25), 1.0
	)
	if changed:
		queue_redraw()


func is_shown() -> bool:
	return _active


func aim_length() -> float:
	return _length


func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if not _active or _length <= 1.0:
		return
	var dir := _direction
	var perp := Vector2(-dir.y, dir.x)
	var pulse := 0.82 + 0.18 * sin(_time * 11.0)
	var fill := Color(_color.r, _color.g, _color.b, pulse)
	var dark := Color(0.07, 0.07, 0.14, 0.85)
	var half := _width * 0.5
	var head_len := _width * HEAD_LENGTH_SCALE
	var head_half := _width * HEAD_HALF_SCALE
	var shaft_end := _start + maxf(_length - head_len, 0.0)

	# Outline pass first (slightly fatter, dark), then the bright fill.
	_draw_shaft(perp, half + OUTLINE * 0.5, dark, shaft_end)
	_draw_head(dir, perp, shaft_end, head_len, head_half + OUTLINE * 0.5, dark)
	_draw_shaft(perp, half, fill, shaft_end)
	_draw_head(dir, perp, shaft_end, head_len, head_half, fill)
	# Bright core stripe for a crisp pixel highlight.
	_draw_head(dir, perp, shaft_end, head_len * 0.72, head_half * 0.42, Color(1.0, 1.0, 1.0, 0.85 * pulse))


func _draw_shaft(perp: Vector2, half_width: float, color: Color, end: float) -> void:
	var cursor := _start
	while cursor < end:
		var block_end := minf(cursor + DASH, end)
		var a := _direction * cursor
		var b := _direction * block_end
		var quad := PackedVector2Array([
			a + perp * half_width, b + perp * half_width, b - perp * half_width, a - perp * half_width,
		])
		draw_colored_polygon(quad, color)
		cursor = block_end + GAP


func _draw_head(dir: Vector2, perp: Vector2, shaft_end: float, head_len: float, head_half: float, color: Color) -> void:
	var tip := dir * (shaft_end + head_len)
	var base := dir * shaft_end
	var triangle := PackedVector2Array([tip, base + perp * head_half, base - perp * head_half])
	draw_colored_polygon(triangle, color)
