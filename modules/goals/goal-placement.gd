class_name GoalPlacement
extends Resource
## Where a goal sits in an arena and from which wave on it appears.

@export var spec: GoalSpec
@export var position: Vector2 = Vector2(640.0, 300.0)
@export_range(1, 99, 1) var from_wave: int = 1
