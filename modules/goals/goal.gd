class_name Goal
extends Node2D
## An optional bonus gate. A free ball that passes through it while it is lit
## triggers the boon and puts the goal on cooldown. Drawn purely with shapes,
## inside one map tile: a circle or a square outline around a compact emblem.
## Placed on a cell centre by the level (grid-aligned, tile-sized).

signal triggered(goal: Goal, spec: GoalSpec, slot: int)

const COOLDOWN_ALPHA := 0.28
const EMBLEM_SCALE := 0.72
const TRIGGER_MARGIN := 8.0
const DEFAULT_RADIUS := 16.0
const SPARK_COUNT := 4

var spec: GoalSpec
var enabled: bool = false
var cooldown_left: float = 0.0
var _pulse: float = 0.0
var _flash: float = 0.0


func setup(goal_spec: GoalSpec) -> void:
	spec = goal_spec


func place(world_position: Vector2) -> void:
	global_position = world_position


func set_enabled(value: bool) -> void:
	enabled = value
	visible = value
	queue_redraw()


func reset_cooldown() -> void:
	cooldown_left = 0.0
	_flash = 0.0


func can_trigger() -> bool:
	return enabled and spec != null and cooldown_left <= 0.0


func trigger(slot: int) -> void:
	if spec == null:
		return
	cooldown_left = spec.cooldown
	_flash = 0.35
	triggered.emit(self, spec, slot)


func cooldown_fraction() -> float:
	if spec == null or spec.cooldown <= 0.0:
		return 0.0
	return clampf(cooldown_left / spec.cooldown, 0.0, 1.0)


func trigger_radius() -> float:
	return (spec.radius if spec != null else DEFAULT_RADIUS) + TRIGGER_MARGIN


func is_square() -> bool:
	return spec != null and spec.shape == GoalSpec.Shape.SQUARE


func debug_circles() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if spec != null and enabled:
		list.append({"pos": global_position, "radius": trigger_radius(), "color": Color(spec.color.r, spec.color.g, spec.color.b, 0.6), "width": 2.0})
	return list


func _process(delta: float) -> void:
	if not enabled or spec == null:
		return
	_pulse += delta
	cooldown_left = maxf(0.0, cooldown_left - delta)
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _draw() -> void:
	if spec == null:
		return
	var color := spec.color
	var charged := cooldown_left <= 0.0
	var alpha := 1.0 if charged else COOLDOWN_ALPHA
	var size := spec.radius
	if _flash > 0.0:
		alpha = 1.0
		size *= 1.0 + _flash * 0.3
	var pulse := 1.0 + 0.03 * sin(_pulse * 4.0)
	var soft := Color(color.r, color.g, color.b, alpha)
	var half := floorf(size * pulse * 0.88)
	# soft glow inside the tile
	if is_square():
		draw_rect(Rect2(Vector2(-size, -size), Vector2(size * 2.0, size * 2.0)), Color(color.r, color.g, color.b, 0.1 * alpha))
		draw_rect(Rect2(Vector2(-half, -half), Vector2(half * 2.0, half * 2.0)), soft, false, 3.0)
		draw_rect(Rect2(Vector2(-half + 4.0, -half + 4.0), Vector2((half - 4.0) * 2.0, (half - 4.0) * 2.0)), Color(0.06, 0.07, 0.15, 0.75 * alpha + 0.1))
	else:
		draw_circle(Vector2.ZERO, size * pulse, Color(color.r, color.g, color.b, 0.1 * alpha))
		draw_arc(Vector2.ZERO, half, 0.0, TAU, 32, soft, 3.0, true)
		draw_circle(Vector2.ZERO, half - 4.0, Color(0.06, 0.07, 0.15, 0.75 * alpha + 0.1))
	# cooldown sweep around the rim
	var fraction := cooldown_fraction()
	if fraction > 0.0:
		draw_arc(Vector2.ZERO, size * 0.98, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - fraction), 32, Color(color.r, color.g, color.b, 0.8), 2.0, true)
	# orbiting sparks when ready, kept inside the tile corners
	if charged:
		for index in SPARK_COUNT:
			var angle := _pulse * 1.8 + float(index) * TAU / float(SPARK_COUNT)
			var spark := Vector2(cos(angle), sin(angle)) * half * (0.86 if not is_square() else 0.62)
			draw_rect(Rect2(spark - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(color.r, color.g, color.b, 0.9))
	_draw_emblem(Color(color.r, color.g, color.b, alpha), charged)


func _draw_emblem(color: Color, charged: bool) -> void:
	var line_color := Color(color.r, color.g, color.b, 0.95 if charged else 0.5)
	var k := EMBLEM_SCALE
	match spec.boon:
		GoalSpec.Boon.SPEED:
			var bolt := PackedVector2Array([
				Vector2(2.0, -10.0) * k, Vector2(-5.0, 1.0) * k, Vector2(-0.5, 1.0) * k,
				Vector2(-2.0, 10.0) * k, Vector2(5.0, -1.0) * k, Vector2(0.5, -1.0) * k,
			])
			draw_colored_polygon(bolt, line_color)
		GoalSpec.Boon.SHIELD:
			var shield := PackedVector2Array([
				Vector2(0.0, -10.0) * k, Vector2(8.0, -6.5) * k, Vector2(8.0, 1.0) * k,
				Vector2(0.0, 10.0) * k, Vector2(-8.0, 1.0) * k, Vector2(-8.0, -6.5) * k,
			])
			draw_colored_polygon(shield, line_color)
			draw_line(Vector2(0.0, -6.0) * k, Vector2(0.0, 6.0) * k, Color(0.06, 0.07, 0.15, 0.8), 2.0)
		GoalSpec.Boon.EXTRA_BALL:
			draw_arc(Vector2(-1.5, 0.5) * k, 7.5 * k, 0.0, TAU, 20, line_color, 2.4, true)
			draw_line(Vector2(4.0, -8.0) * k, Vector2(11.0, -8.0) * k, line_color, 2.4)
			draw_line(Vector2(7.5, -11.5) * k, Vector2(7.5, -4.5) * k, line_color, 2.4)
		_:
			draw_arc(Vector2.ZERO, 7.5 * k, 0.0, TAU, 20, line_color, 2.4, true)
