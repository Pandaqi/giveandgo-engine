class_name SlimeBehavior
extends EnemyBehavior
## Towerfall-style patrol hopper. It keeps moving in its current direction,
## falls with gravity and turns around when it bumps a wall. When a player
## comes close and it can see them, it moves and hops toward them instead.
## A fast ball splats it; a slow ball is swatted away.
## Never-stuck help: repeated floor bumps in one small area make the slime
## keep pushing toward the obstacle and perform one big escape hop, so it can
## climb out of a valley instead of bouncing there forever.

const ESCAPE_AREA := 192.0
const ESCAPE_LOCK := 0.38

var _dir: float = 1.0
var _hop_left: float = 1.0
var _deflect_left: float = 0.0
var _calm_left: float = 0.0
## Floor bumps inside one small area since the last wrap or escape hop.
var _bumps: int = 0
var _bump_anchor: Vector2 = Vector2.ZERO
## Short window after an escape hop where wall bumps are ignored so the
## slime can rise past the obstacle it is hopping against.
var _escaping_left: float = 0.0


func setup(enemy: Enemy) -> void:
	if enemy.spec != null:
		_hop_left = enemy.random_float(enemy.spec.hop_interval_min, enemy.spec.hop_interval_max)
	_dir = signf(enemy.patrol_dir) if enemy.patrol_dir != 0.0 else (1.0 if enemy.random_float(0.0, 1.0) < 0.5 else -1.0)
	_deflect_left = 0.0
	_calm_left = 0.0
	_bumps = 0
	_bump_anchor = Vector2.ZERO
	_escaping_left = 0.0


## Wrapping resets the stuck counter so only a truly boxed-in slime hops out.
func on_wrapped(_enemy: Enemy) -> void:
	_bumps = 0


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_deflect_left = maxf(0.0, _deflect_left - delta)
	_calm_left = maxf(0.0, _calm_left - delta)
	_escaping_left = maxf(0.0, _escaping_left - delta)
	var wall := enemy.hit_wall()
	if wall != 0 and _deflect_left <= 0.0 and _escaping_left <= 0.0:
		if enemy.on_floor():
			_register_bump(enemy, spec, wall)
		else:
			# Hit a wall in the air: just turn around.
			_dir = -float(wall)
			_calm_left = 0.5
	var chasing := _calm_left <= 0.0 and enemy.sees_target(spec.aggro_range, spec.aggro_height)
	var want := _dir
	if chasing:
		var dx := enemy.delta_to(enemy.target_position).x
		if absf(dx) > 4.0:
			_dir = signf(dx)
			want = _dir
	if _deflect_left <= 0.0:
		enemy.velocity.x = move_toward(enemy.velocity.x, want * spec.move_speed * enemy.speed_scale, spec.accel * delta)
	enemy.face(_dir)
	if enemy.on_floor():
		_hop_left -= delta
		if chasing and _hop_left > 0.45:
			_hop_left = 0.45
		if _hop_left <= 0.0 and _deflect_left <= 0.0:
			enemy.velocity.y = spec.hop_velocity
			_hop_left = enemy.random_float(spec.hop_interval_min, spec.hop_interval_max)
	enemy.move_grounded(delta)


## Counts a floor bump. Bumps far apart start a new count; enough bumps in
## one area trigger the escape hop while keeping the push toward the wall.
func _register_bump(enemy: Enemy, spec: EnemySpec, wall: int) -> void:
	if _bumps == 0 or enemy.global_position.distance_to(_bump_anchor) > ESCAPE_AREA:
		_bumps = 1
		_bump_anchor = enemy.global_position
	else:
		_bumps += 1
	if spec.escape_after_bumps > 0 and _bumps >= spec.escape_after_bumps:
		enemy.velocity.y = spec.escape_hop_velocity
		_calm_left = 0.25
		_hop_left = enemy.random_float(spec.hop_interval_min, spec.hop_interval_max)
		_escaping_left = ESCAPE_LOCK
		_bumps = 0
		_bump_anchor = enemy.global_position
		return
	_dir = -float(wall)
	_calm_left = 0.5


func on_slow_ball(enemy: Enemy, ball: Ball, reach: float) -> bool:
	if _deflect_left > 0.0 or enemy.spec == null:
		return false
	var spec := enemy.spec
	ball.apply_deflection(enemy.global_position, spec.deflect_speed, spec.deflect_retain, spec.deflect_upward, reach)
	_deflect_left = spec.deflect_cooldown
	var away := signf(enemy.delta_to(ball.global_position).x)
	if away == 0.0:
		away = 1.0
	enemy.velocity.x = away * spec.move_speed * 2.2 * enemy.speed_scale
	enemy.velocity.y = spec.hop_velocity * 0.5
	enemy.deflect_lock = spec.deflect_cooldown
	enemy.emit_deflected()
	return true
