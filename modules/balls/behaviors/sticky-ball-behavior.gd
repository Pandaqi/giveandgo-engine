class_name StickyBallBehavior
extends BallBehavior
## Sticky ball: the first solid wall or floor hit past MIN_STICK_IMPACT glues
## the ball in place (zero velocity, no gravity pull). It keeps the spot until
## a player picks it up or kicks it: catching, throwing and deflecting all
## restart the flight and clear the sticky state through on_flight_started().
## Foodball uses this for dough, cheese, honey and poison so the arena does
## not turn into a pinball table.

const MIN_STICK_IMPACT := 55.0

var _stuck: bool = false


func on_flight_started(_ball: Ball) -> void:
	_stuck = false


func on_surface_hit(ball: Ball, _normal: Vector2, impact: float, _surface: int) -> void:
	if ball == null or _stuck or impact < MIN_STICK_IMPACT:
		return
	_stuck = true
	ball.velocity = Vector2.ZERO


func tick(ball: Ball, _delta: float) -> void:
	if not _stuck or ball == null or ball.state != Ball.State.FREE:
		return
	# Gravity was added before tick(); wipe it so the ball stays glued on the
	# wall or floor instead of sliding down or sinking in.
	ball.velocity = Vector2.ZERO


func is_stuck() -> bool:
	return _stuck
