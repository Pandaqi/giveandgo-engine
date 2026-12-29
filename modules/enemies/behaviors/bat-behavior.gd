class_name BatBehavior
extends EnemyBehavior
## A fluttery flyer that drifts toward the nearest player and ignores gravity
## and walls. One solid ball hit pops it.

var _phase: float = 0.0


func setup(enemy: Enemy) -> void:
	_phase = enemy.random_float(0.0, TAU)


func flying() -> bool:
	return true


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_phase += delta * spec.fly_wobble_speed
	var to_target := enemy.delta_to(enemy.target_position)
	var direction := Vector2.ZERO
	if to_target.length_squared() > 1.0:
		direction = to_target.normalized()
	var desired := direction * spec.fly_speed * enemy.speed_scale
	desired.y += sin(_phase) * spec.fly_wobble
	enemy.velocity = enemy.velocity.move_toward(desired, maxf(spec.accel, 60.0) * delta)
	enemy.face(enemy.velocity.x)
	enemy.move_free(delta)
