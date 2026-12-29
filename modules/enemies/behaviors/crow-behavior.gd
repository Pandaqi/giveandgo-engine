class_name CrowBehavior
extends EnemyBehavior
## Storm Crow: flies toward the nearest player. When a player is in sight it
## makes lunge_count quick dashes in a row at them, re-aiming in a short gap
## between dashes, then rests on lunge_cooldown. One solid ball pops it; a
## weak hit knocks it across the room.

const DASH_GAP := 0.16

var _phase: float = 0.0
var _dash_left: float = 0.0
var _dash_gap: float = 0.0
var _burst_left: int = 0
var _cooldown: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT


func setup(enemy: Enemy) -> void:
	_phase = enemy.random_float(0.0, TAU)
	_dash_left = 0.0
	_dash_gap = 0.0
	_burst_left = 0
	_cooldown = 0.0
	_dash_dir = Vector2.RIGHT


func flying() -> bool:
	return true


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_cooldown = maxf(0.0, _cooldown - delta)
	if _dash_left > 0.0:
		_dash_left = maxf(0.0, _dash_left - delta)
		enemy.velocity = _dash_dir * spec.lunge_speed * enemy.speed_scale
		if _dash_left <= 0.0 and _burst_left > 0:
			_dash_gap = DASH_GAP
		enemy.face(enemy.velocity.x)
		enemy.move_free(delta)
		return
	if _dash_gap > 0.0:
		_dash_gap = maxf(0.0, _dash_gap - delta)
		enemy.velocity = enemy.velocity.move_toward(Vector2.ZERO, spec.accel * 2.0 * delta)
		if _dash_gap <= 0.0:
			_burst_left -= 1
			_dash_dir = _aim(enemy)
			_dash_left = spec.lunge_time
		enemy.move_free(delta)
		return
	_phase += delta * spec.fly_wobble_speed
	var to_target := enemy.delta_to(enemy.target_position)
	var desired := Vector2.ZERO
	if to_target.length_squared() > 1.0:
		desired = to_target.normalized() * spec.fly_speed * enemy.speed_scale
	desired.y += sin(_phase) * spec.fly_wobble
	enemy.velocity = enemy.velocity.move_toward(desired, maxf(spec.accel, 60.0) * delta)
	enemy.face(enemy.velocity.x)
	if _cooldown <= 0.0 and spec.lunge_count > 0 and spec.lunge_speed > 0.0 and to_target.length_squared() > 64.0:
		if enemy.sees_target(spec.aggro_range, spec.aggro_height):
			_cooldown = spec.lunge_cooldown * enemy.random_float(0.85, 1.15)
			_burst_left = maxi(spec.lunge_count - 1, 0)
			_dash_dir = _aim(enemy)
			_dash_left = spec.lunge_time
	enemy.move_free(delta)


func _aim(enemy: Enemy) -> Vector2:
	var to_target := enemy.delta_to(enemy.target_position)
	if to_target.length_squared() > 1.0:
		return to_target.normalized()
	return Vector2(1.0, 0.0)
