class_name DebugShapes
extends Node2D
## Draws interaction radii and vectors when feedback.debug_draw_reach is on.
## Targets are any objects with a debug_circles() method returning dictionaries
## {pos, radius, color, width, velocity}.

const ARC_SEGMENTS := 40
const VELOCITY_PREVIEW := 0.15
const BALL_COLOR := Color(1.0, 1.0, 1.0, 0.7)
const VELOCITY_COLOR := Color(1.0, 0.85, 0.3, 0.85)

var _feedback: FeedbackTune
var _targets: Array = []


func _init() -> void:
	z_index = 10


func setup(feedback: FeedbackTune) -> void:
	_feedback = feedback


func bind(targets: Array) -> void:
	_targets = targets.duplicate()


func _process(_delta: float) -> void:
	var should_show := _feedback != null and _feedback.debug_draw_reach
	visible = should_show
	if should_show:
		queue_redraw()


func _draw() -> void:
	for item: Variant in _targets:
		if item == null or not is_instance_valid(item):
			continue
		var circles: Array = item.call("debug_circles")
		for entry: Variant in circles:
			if not (entry is Dictionary):
				continue
			var circle: Dictionary = entry
			var center: Vector2 = circle.get("pos", Vector2.ZERO)
			var radius: float = float(circle.get("radius", 0.0))
			var color: Color = circle.get("color", BALL_COLOR)
			var width: float = float(circle.get("width", 1.5))
			_draw_circle(center, radius, color, width)
			var velocity: Vector2 = circle.get("velocity", Vector2.ZERO)
			if velocity.length_squared() > 1.0:
				draw_line(center, center + velocity * VELOCITY_PREVIEW, VELOCITY_COLOR, 2.5)


func _draw_circle(center: Vector2, radius: float, color: Color, width: float) -> void:
	if radius <= 0.0:
		return
	draw_arc(center, radius, 0.0, TAU, ARC_SEGMENTS, color, width, true)
