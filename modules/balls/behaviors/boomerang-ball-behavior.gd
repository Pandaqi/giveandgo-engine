class_name BoomerangBallBehavior
extends BallBehavior
## Boomerang ball: after `spec.return_delay` seconds of flight the ball homes
## back to its thrower (`ball.return_owner`) and asks the ball to hand itself
## back (`ball.return_to_owner()`): a player catches it into their hands, any
## other owner anchor holds it. While the owner holds another ball the
## boomerang keeps orbiting until it can be taken. Catching it, kicking it, a
## new throw or a deflection restarts the flight.

const CATCH_RADIUS := 30.0
const PERFECT_WINDOW := 0.16
const MIN_HOME_SPEED := 380.0
const MAX_HOME_SPEED := 940.0

var _flight: float = 0.0
var _home_speed: float = 0.0
var _homing: bool = false


func on_flight_started(_ball: Ball) -> void:
	_reset()


func homing() -> bool:
	return _homing


## Empty-hand throw press: start homing now instead of waiting the delay.
func recall(ball: Ball) -> void:
	if ball == null or ball.spec == null or ball.state != Ball.State.FREE or _homing:
		return
	if ball.return_owner == null or not is_instance_valid(ball.return_owner):
		return
	_homing = true
	_flight = maxf(ball.spec.return_delay, 0.0)
	_home_speed = maxf(ball.speed() * 0.6, MIN_HOME_SPEED)


## Seconds until the returning boomerang reaches its catch radius, or -1 when
## it is not homing. Modes use this to time the perfect catch.
func time_to_catch(ball: Ball) -> float:
	if not _homing or ball == null or ball.return_owner == null or not is_instance_valid(ball.return_owner):
		return -1.0
	var offset := ball.return_owner.global_position - ball.global_position
	if ball.grid != null:
		offset = ball.grid.nearest_delta(ball.global_position, ball.return_owner.global_position)
	return maxf(offset.length() - CATCH_RADIUS, 0.0) / maxf(_home_speed, 0.001)


## True while the catch would land inside the timed perfect window.
func is_perfect_catch(ball: Ball, window: float = PERFECT_WINDOW) -> bool:
	if not _homing or ball == null or ball.return_owner == null or not is_instance_valid(ball.return_owner):
		return false
	var offset := ball.return_owner.global_position - ball.global_position
	if ball.grid != null:
		offset = ball.grid.nearest_delta(ball.global_position, ball.return_owner.global_position)
	var distance := offset.length()
	return distance > CATCH_RADIUS and distance <= CATCH_RADIUS + _home_speed * maxf(window, 0.0)


func tick(ball: Ball, delta: float) -> void:
	if ball.spec == null or ball.state != Ball.State.FREE:
		return
	var owner_node := ball.return_owner
	if owner_node == null or not is_instance_valid(owner_node):
		_reset()
		return
	if not _homing:
		_flight += delta
		if _flight < maxf(ball.spec.return_delay, 0.0):
			return
		_homing = true
		_home_speed = maxf(ball.speed() * 0.6, MIN_HOME_SPEED)
	var offset := owner_node.global_position - ball.global_position
	if ball.grid != null:
		offset = ball.grid.nearest_delta(ball.global_position, owner_node.global_position)
	var distance := offset.length()
	if distance <= CATCH_RADIUS and ball.return_to_owner():
		_reset()
		return
	if ball.return_owner == null:
		# The owner could not take it (downed, frozen): behave as a normal ball.
		_reset()
		return
	_home_speed = minf(_home_speed + ball.spec.return_accel * delta, MAX_HOME_SPEED)
	ball.velocity = offset / maxf(distance, 0.001) * _home_speed


func _reset() -> void:
	_flight = 0.0
	_home_speed = 0.0
	_homing = false
