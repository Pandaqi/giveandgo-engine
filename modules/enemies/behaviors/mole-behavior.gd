class_name MoleBehavior
extends EnemyBehavior
## Digger Mole: walks its platform and turns at walls. When it sees a nearby
## player on its level it curls up and rolls at them at lunge_speed for
## lunge_time, then rests on a cooldown. Two fast hits crack it; jump over
## the roll or stomp it.

var _dir: float = 1.0
var _calm_left: float = 0.0
var _roll_left: float = 0.0
var _roll_cd: float = 0.0
var _roll_dir: float = 1.0


func setup(enemy: Enemy) -> void:
	_dir = signf(enemy.patrol_dir) if enemy.patrol_dir != 0.0 else (1.0 if enemy.random_float(0.0, 1.0) < 0.5 else -1.0)
	_calm_left = 0.0
	_roll_left = 0.0
	_roll_cd = 0.0
	_roll_dir = _dir


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_calm_left = maxf(0.0, _calm_left - delta)
	_roll_cd = maxf(0.0, _roll_cd - delta)
	var wall := enemy.hit_wall()
	if wall != 0:
		_dir = -float(wall)
		_calm_left = 0.4
		_roll_left = 0.0
	if _roll_left > 0.0:
		_roll_left = maxf(0.0, _roll_left - delta)
		if enemy.sees_target(spec.aggro_range * 1.4, spec.aggro_height * 2.0):
			var dx_roll := enemy.delta_to(enemy.target_position).x
			if absf(dx_roll) > 4.0:
				_roll_dir = signf(dx_roll)
		enemy.velocity.x = move_toward(enemy.velocity.x, _roll_dir * spec.lunge_speed * enemy.speed_scale, spec.accel * 2.0 * delta)
		enemy.face(_roll_dir)
		enemy.move_grounded(delta)
		return
	if _calm_left <= 0.0 and enemy.sees_target(spec.aggro_range, spec.aggro_height):
		var dx := enemy.delta_to(enemy.target_position).x
		if absf(dx) > 6.0:
			_dir = signf(dx)
		if _roll_cd <= 0.0 and spec.lunge_speed > 0.0 and spec.lunge_time > 0.0:
			_roll_left = spec.lunge_time
			_roll_cd = spec.lunge_cooldown * enemy.random_float(0.85, 1.15)
			_roll_dir = _dir
	enemy.velocity.x = move_toward(enemy.velocity.x, _dir * spec.move_speed * enemy.speed_scale, spec.accel * delta)
	enemy.face(_dir)
	enemy.move_grounded(delta)


func on_slow_ball(enemy: Enemy, ball: Ball, reach: float) -> bool:
	if enemy.spec == null or enemy.deflect_lock > 0.0:
		return false
	var spec := enemy.spec
	ball.apply_deflection(enemy.global_position, spec.deflect_speed, spec.deflect_retain, spec.deflect_upward, reach)
	enemy.deflect_lock = spec.deflect_cooldown
	enemy.emit_deflected()
	return true
