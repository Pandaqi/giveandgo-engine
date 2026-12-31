class_name BallSpec
extends Resource
## Data for one kind of ball. The same Ball system reads these values, so a
## new ball type is just another BallSpec resource.

@export var id: StringName = &"match-ball"
@export var display_name: String = "Match Ball"
@export var description: String = "Balanced all-rounder."
@export var color: Color = Color(1.0, 0.97, 0.9, 1.0)
@export var trail_color: Color = Color(1.0, 1.0, 1.0, 0.85)
## Optional custom sprite (full-colour, drawn instead of the tinted ball
## sheet, e.g. a dish or ingredient). Empty uses the shared ball sheet.
@export var sprite: Texture2D
## Extra size multiplier for the custom sprite (1 = one 32 px frame per 32 px
## of ball diameter).
@export_range(0.5, 2.0, 0.05) var sprite_scale: float = 1.0
@export_range(1, 5, 1) var damage: int = 1
@export_range(0.5, 2.0, 0.01) var radius_scale: float = 1.0
@export_range(0.5, 2.0, 0.01) var speed_scale: float = 1.0
@export_range(0.5, 2.0, 0.01) var gravity_scale: float = 1.0
## Added to the ball tune restitution (-0.5..0.5).
@export_range(-0.5, 0.5, 0.01) var restitution_add: float = 0.0
## Multiplies the final restitution: 0 = thud (no bounce), 1 = standard,
## above 1 = extra bouncy (pizza discs, tarts).
@export_range(0.0, 1.5, 0.01) var restitution_scale: float = 1.0
@export_range(0.5, 2.0, 0.01) var kick_scale: float = 1.0
## How hard this ball shoves monsters when a hit turns into a nudge.
@export_range(0.0, 2.0, 0.05) var nudge_multiplier: float = 1.0
## Behavior id (see BallBehaviors): "standard", "boomerang" or "sticky".
@export var behavior: StringName = &"standard"
## Bright halo colour outside the ink rim (PixelOutline.important_material).
@export var outline_color: Color = Color(1.0, 0.86, 0.48, 0.9)
@export_group("Behavior")
## Boomerang: seconds of flight before the ball homes back to its thrower.
@export var return_delay: float = 0.9
## Boomerang: how fast the homing speed builds up (px/s²).
@export var return_accel: float = 1800.0


func radius(tune: BallTune) -> float:
	var base := tune.radius if tune != null else 16.0
	return base * radius_scale


func gravity(tune: BallTune) -> float:
	var base := tune.gravity if tune != null else 1500.0
	return base * gravity_scale * (tune.gravity_scale if tune != null else 1.0)


func max_speed(tune: BallTune) -> float:
	var base := tune.max_speed if tune != null else 1150.0
	return base * speed_scale


func restitution(tune: BallTune) -> float:
	var base := tune.restitution if tune != null else 0.74
	return clampf((base + restitution_add) * restitution_scale, 0.0, 1.2)


func bounce_retain(tune: BallTune) -> float:
	return maxf(tune.splat_ball_retain, 0.0) if tune != null else 0.9
