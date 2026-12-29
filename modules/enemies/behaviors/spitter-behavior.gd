class_name SpitterBehavior
extends EnemyBehavior
## Sits still and lobs slow orbs at the nearest player. One fast ball hit is
## enough, but its shots force everyone to move, block or dash.

func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, maxf(spec.accel, 100.0) * delta)
	var to_target := enemy.delta_to(enemy.target_position)
	enemy.face(to_target.x)
	enemy.shot_cooldown -= delta
	if enemy.shot_cooldown <= 0.0 and to_target.length_squared() > 1.0:
		enemy.shot_cooldown = spec.shot_interval * enemy.fire_scale * enemy.random_float(0.85, 1.15)
		enemy.shot_requested.emit(enemy, enemy.global_position, to_target.normalized())
	enemy.move_grounded(delta)
