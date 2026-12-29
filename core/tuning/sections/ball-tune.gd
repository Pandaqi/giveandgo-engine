class_name BallTune
extends Resource
## Tuning for the shared ball: custom physics, bounce surfaces, pass growth,
## throw curve assist and look. One ball is one tile wide (GameSizes.BALL_RADIUS).


@export_group("Physics")
@export_range(4.0, 64.0, 0.5) var radius: float = GameSizes.BALL_RADIUS
@export_range(100.0, 6000.0, 10.0) var gravity: float = 1000.0
@export_range(0.0, 3.0, 0.01) var gravity_scale: float = 1.0
@export_range(100.0, 4000.0, 10.0) var max_fall_speed: float = 720.0
@export_range(100.0, 3000.0, 10.0) var max_speed: float = 800.0
@export_range(0.0, 1.2, 0.01) var restitution: float = 0.74
@export_range(0.0, 0.5, 0.005) var wall_friction: float = 0.04
@export_range(0.0, 0.5, 0.005) var floor_friction: float = 0.1
@export_range(0.0, 4000.0, 10.0) var roll_friction: float = 420.0
@export_range(0.0, 4.0, 0.01) var air_drag: float = 0.12
@export_range(0.0, 300.0, 1.0) var min_bounce_speed: float = 75.0
@export_range(0.0, 300.0, 1.0) var bounce_sound_min_speed: float = 70.0
@export_range(1, 8, 1) var max_collisions_per_frame: int = 4

@export_group("Bouncy Pads")
@export_range(1.0, 2.0, 0.01) var pad_restitution: float = 1.04
@export_range(100.0, 2000.0, 10.0) var pad_ball_boost: float = 680.0
@export_range(100.0, 2000.0, 10.0) var pad_player_boost: float = 560.0

@export_group("Interaction")
@export_range(0.0, 1.0, 0.01) var kick_lockout_time: float = 0.32
@export_range(0.0, 500.0, 5.0) var slime_deflect_speed: float = 180.0
@export_range(0.0, 1.0, 0.01) var slime_deflect_retain: float = 0.45
@export_range(0.0, 600.0, 5.0) var slime_deflect_upward: float = 90.0

@export_group("Pass Growth")
## Radius multiplier per growth level (5 sprite frames: small to big).
@export var size_scales: Array[float] = [0.62, 0.78, 1.0, 1.16, 1.32]
## Seconds between touches by two different players that still count as a pass.
@export_range(0.5, 10.0, 0.1) var pass_window: float = 4.0
## Seconds a free ball must stay untouched before it starts to shrink.
@export_range(0.5, 20.0, 0.1) var shrink_grace: float = 5.0
## Seconds per step down while untouched.
@export_range(0.2, 10.0, 0.1) var shrink_interval: float = 2.0
## Extra launch speed per growth level (0.05 = +5% per step).
@export_range(0.0, 0.3, 0.01) var launch_bonus_per_level: float = 0.05

@export_group("Throw Assist")
## Seconds after a throw that the ball hunts gently along a curve toward a target.
@export_range(0.0, 3.0, 0.05) var hunt_time: float = 0.9
@export_range(0.0, 800.0, 10.0) var hunt_range: float = 360.0
## Half-angle of the hunting cone around the ball's flight path (degrees).
@export_range(0.0, 60.0, 0.5) var hunt_degrees: float = 26.0
## Max turn rate while hunting at full aim-assist strength (degrees per second).
@export_range(0.0, 900.0, 5.0) var hunt_turn_rate: float = 300.0
## Seconds after a throw that a corner clip may slide around the edge instead of bouncing.
@export_range(0.0, 0.5, 0.01) var corner_assist_time: float = 0.22
## Farthest the ball may slide sideways to clear a clipped corner (px).
@export_range(0.0, 48.0, 1.0) var corner_assist_reach: float = 22.0

@export_group("Look")
@export var trail_color: Color = Color(1.0, 1.0, 1.0, 0.85)
@export var trail_hot_color: Color = Color(1.0, 0.82, 0.4, 0.95)
@export_range(2, 40, 1) var trail_length: int = 16
@export_range(2.0, 40.0, 0.5) var trail_width: float = 10.0


## Growth level for `level`, clamped to the defined size tiers.
func tier_level(level: int) -> int:
	return clampi(level, 0, maxi(size_scales.size() - 1, 0))


func size_scale(level: int) -> float:
	if size_scales.is_empty():
		return 1.0
	return size_scales[tier_level(level)]


func max_level() -> int:
	return maxi(size_scales.size() - 1, 0)
