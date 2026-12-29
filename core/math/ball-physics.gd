class_name BallPhysics
extends RefCounted
## Pure physics helpers for the ball. No nodes, no state, easy to test.

const _MIN_DIRECTION_SQ := 0.000001


## Reflects the ball off a surface. Slow contacts become rolling contacts instead
## of tiny bounces, and tangential friction only applies on real impacts.
static func bounce(
	velocity: Vector2,
	normal: Vector2,
	restitution: float,
	tangent_friction: float,
	min_bounce_speed: float
) -> Vector2:
	var normal_speed := velocity.dot(normal)
	if normal_speed >= 0.0:
		return velocity
	var tangent := velocity - normal * normal_speed
	var outgoing := -normal_speed * restitution
	if outgoing < min_bounce_speed:
		return tangent
	tangent *= maxf(0.0, 1.0 - tangent_friction)
	return tangent + normal * outgoing


## Velocity after the ball bounces off a player's body. Adds the player's own
## momentum so running or jumping into the ball passes it on naturally.
static func bump_velocity(
	ball_velocity: Vector2,
	ball_position: Vector2,
	bump_origin: Vector2,
	source_velocity: Vector2,
	push: float,
	inherit: float,
	restitution: float
) -> Vector2:
	var dir := _direction_between(bump_origin, ball_position)
	var approach := ball_velocity.dot(dir)
	var bounced := ball_velocity
	if approach < 0.0:
		bounced = ball_velocity - dir * approach * (1.0 + restitution)
	return bounced + source_velocity * inherit + dir * push


## Velocity after the ball bounces off a player's round body. The ball reflects
## its closing speed relative to the moving body (like a ball off a paddle),
## then takes the body's push along the contact normal.
static func body_bounce_velocity(
	ball_velocity: Vector2,
	normal: Vector2,
	body_velocity: Vector2,
	push: float,
	restitution: float
) -> Vector2:
	var approach := (ball_velocity - body_velocity).dot(normal)
	var bounced := ball_velocity
	if approach < 0.0:
		bounced = ball_velocity - normal * approach * (1.0 + restitution)
	return bounced + normal * push


## Velocity after a slime swats the ball away.
static func deflect_velocity(
	ball_velocity: Vector2,
	ball_position: Vector2,
	source_position: Vector2,
	push_speed: float,
	retain: float,
	upward: float
) -> Vector2:
	var dir := _direction_between(source_position, ball_position)
	var kept := ball_velocity * retain
	var approach := kept.dot(dir)
	if approach < 0.0:
		kept -= dir * approach
	return kept + dir * push_speed + Vector2.UP * upward


static func _direction_between(from: Vector2, to: Vector2) -> Vector2:
	var dir := to - from
	if dir.length_squared() < _MIN_DIRECTION_SQ:
		return Vector2.UP
	return dir.normalized()
