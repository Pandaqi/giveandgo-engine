class_name GrubBehavior
extends EnemyBehavior
## Bramble Grub: a low, fast ground crawler. It keeps moving in its patrol
## direction, falls with gravity and turns at walls. When it sees a nearby
## player it spits a slow bramble thorn at them while still crawling. One
## fast ball splats it; a weak ball is swatted away.

var _dir: float = 1.0
var _deflect_left: float = 0.0
var _calm_left: float = 0.0


func setup(enemy: Enemy) -> void:
	_dir = signf(enemy.patrol_dir) if enemy.patrol_dir != 0.0 else (1.0 if enemy.random_float(0.0, 1.0) < 0.5 else -1.0)
	_deflect_left = 0.0
	_calm_left = 0.0


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_deflect_left = maxf(0.0, _deflect_left - delta)
	_calm_left = maxf(0.0, _calm_left - delta)
	var wall := enemy.hit_wall()
	if wall != 0 and _deflect_left <= 0.0:
		_dir = -float(wall)
		_calm_left = 0.45
	if _calm_left <= 0.0 and enemy.sees_target(spec.aggro_range, spec.aggro_height):
		var dx := enemy.delta_to(enemy.target_position).x
		if absf(dx) > 4.0:
			_dir = signf(dx)
	enemy.velocity.x = move_toward(enemy.velocity.x, _dir * spec.move_speed * enemy.speed_scale, spec.accel * delta)
	enemy.face(_dir)
	if _calm_left <= 0.0 and spec.shot_speed > 0.0:
		enemy.shot_cooldown -= delta
		if enemy.shot_cooldown <= 0.0 and enemy.sees_target(spec.aggro_range * 1.25, spec.aggro_height):
			var aim := enemy.delta_to(enemy.target_position)
			if aim.length_squared() > 1.0:
				enemy.shot_cooldown = spec.shot_interval * enemy.fire_scale * enemy.random_float(0.85, 1.15)
				enemy.shot_requested.emit(enemy, enemy.global_position, aim.normalized())
	enemy.move_grounded(delta)


func on_slow_ball(enemy: Enemy, ball: Ball, reach: float) -> bool:
	if _deflect_left > 0.0 or enemy.spec == null:
		return false
	var spec := enemy.spec
	ball.apply_deflection(enemy.global_position, spec.deflect_speed, spec.deflect_retain, spec.deflect_upward, reach)
	_deflect_left = spec.deflect_cooldown
	var away := signf(enemy.delta_to(ball.global_position).x)
	if away == 0.0:
		away = 1.0
	enemy.velocity.x = away * spec.move_speed * 1.6 * enemy.speed_scale
	enemy.deflect_lock = spec.deflect_cooldown
	enemy.emit_deflected()
	return true
