class_name TargetTune
extends Resource
## Tuning for the floating targets that the ball must hit.


@export_range(8.0, 80.0, 1.0) var hit_radius: float = 27.0
@export_range(0.0, 1200.0, 10.0) var min_hit_speed: float = 120.0
@export_range(0.0, 3.0, 0.05) var bob_amplitude: float = 7.0
@export_range(0.0, 12.0, 0.1) var bob_speed: float = 2.4
@export_range(0.5, 2.0, 0.01) var pop_in_scale: float = 1.15
@export_range(0.05, 1.0, 0.01) var pop_time: float = 0.22
@export_range(0.05, 2.0, 0.01) var animate_fps: float = 8.0
@export var color: Color = Color(1.0, 1.0, 1.0, 1.0)
