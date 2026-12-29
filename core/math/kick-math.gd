class_name KickMath
extends RefCounted
## Pure functions that turn an aim direction plus player momentum into launch velocity.


## Slightly lifts sideways shots so flat kicks arc instead of scraping the floor.
static func aimed_direction(aim: Vector2, up_bias: float) -> Vector2:
	var dir := Vector2.RIGHT
	if aim.length_squared() > 0.000001:
		dir = aim.normalized()
	if absf(dir.x) > 0.05 and dir.y > -0.95:
		dir.y -= up_bias * absf(dir.x)
	if dir.length_squared() < 0.000001:
		return Vector2.RIGHT
	return dir.normalized()


static func launch_velocity(
	aim: Vector2,
	up_bias: float,
	speed: float,
	source_velocity: Vector2,
	velocity_inherit: float
) -> Vector2:
	return aimed_direction(aim, up_bias) * speed + source_velocity * velocity_inherit
