class_name WispBehavior
extends EnemyBehavior
## Hush Wisp: floats toward the nearest player. The first strong ball that
## would hit it is dodged sideways once; it then dims while dodge_cooldown
## runs and can be hit normally. A weak ball shoves it across the room.

var _phase: float = 0.0
var _dodge_left: float = 0.0


func setup(enemy: Enemy) -> void:
	_phase = enemy.random_float(0.0, TAU)
	_dodge_left = 0.0


func flying() -> bool:
	return true


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_dodge_left = maxf(0.0, _dodge_left - delta)
	enemy.modulate = Color(1.0, 1.0, 1.0, 0.55) if _dodge_left > 0.0 else Color.WHITE
	_phase += delta * spec.fly_wobble_speed
	var to_target := enemy.delta_to(enemy.target_position)
	var desired := Vector2.ZERO
	if to_target.length_squared() > 1.0:
		desired = to_target.normalized() * spec.fly_speed * enemy.speed_scale
	desired.y += sin(_phase) * spec.fly_wobble
	enemy.velocity = enemy.velocity.move_toward(desired, maxf(spec.accel, 60.0) * delta)
	enemy.face(enemy.velocity.x)
	enemy.move_free(delta)


## Dodges the first strong ball sideways (perpendicular to its travel),
## picking the side that stays clear of solid tiles when possible.
func try_dodge(enemy: Enemy, ball: Ball, _slot: int) -> bool:
	if enemy.spec == null or _dodge_left > 0.0 or enemy.spec.dodge_distance <= 0.0:
		return false
	var travel := ball.velocity
	if travel.length_squared() < 1.0:
		travel = enemy.delta_to(ball.global_position)
	var dir := travel.normalized() if travel.length_squared() > 1.0 else Vector2.RIGHT
	var side := Vector2(-dir.y, dir.x)
	if enemy.grid != null:
		for option: Vector2 in [side, -side]:
			if _clear_spot(enemy, enemy.global_position + option * enemy.spec.dodge_distance):
				side = option
				break
	var spot := enemy.global_position + side * enemy.spec.dodge_distance
	if enemy.grid != null:
		spot = enemy.grid.wrap_point(spot)
		if TileMover.overlaps_solid(enemy.grid, spot, enemy.half_extents()):
			spot = TileMover.depenetrate(enemy.grid, spot, enemy.half_extents())
	enemy.global_position = spot
	enemy.previous_position = spot
	WrapSnap.reset(enemy)
	_dodge_left = enemy.spec.dodge_cooldown
	enemy.deflect_lock = enemy.spec.dodge_cooldown
	enemy.emit_deflected()
	return true


func _clear_spot(enemy: Enemy, spot: Vector2) -> bool:
	if enemy.grid == null:
		return true
	return not TileMover.overlaps_solid(enemy.grid, enemy.grid.wrap_point(spot), enemy.half_extents())
