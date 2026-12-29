class_name ShellbackBehavior
extends EnemyBehavior
## Slow armoured crawler with the same simple patrol rules as the slime: it
## walks in its current direction and turns at walls. It also turns at ledge
## edges, so it never falls off its platform, and it turns toward a nearby
## player it can see while keeping to that platform. Fast balls chip its
## armour (several hits unless the ball is heavy); slow balls clank off it.

var _dir: float = 1.0
var _calm_left: float = 0.0


func setup(enemy: Enemy) -> void:
	_dir = signf(enemy.patrol_dir) if enemy.patrol_dir != 0.0 else (1.0 if enemy.random_float(0.0, 1.0) < 0.5 else -1.0)
	_calm_left = 0.0


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_calm_left = maxf(0.0, _calm_left - delta)
	var wall := enemy.hit_wall()
	if wall != 0:
		_dir = -float(wall)
		_calm_left = 0.4
	var chasing := _calm_left <= 0.0 and enemy.sees_target(spec.aggro_range, spec.aggro_height)
	if chasing:
		var dx := enemy.delta_to(enemy.target_position).x
		if absf(dx) > 6.0:
			_dir = signf(dx)
	if enemy.on_floor() and not ledge_clear_ahead(enemy, _dir):
		_dir = -_dir
		if chasing:
			_calm_left = 0.4
	enemy.velocity.x = move_toward(enemy.velocity.x, _dir * spec.move_speed * enemy.speed_scale, spec.accel * delta)
	enemy.face(_dir)
	enemy.move_grounded(delta)


## True when there is floor in front of the crawler at foot level.
static func ledge_clear_ahead(enemy: Enemy, dir: float) -> bool:
	if enemy.grid == null:
		return true
	var grid := enemy.grid
	var ts := float(grid.tile_size)
	var foot_y := enemy.global_position.y + enemy.half_extents().y + 6.0
	var ahead_x := enemy.global_position.x + dir * (enemy.half_extents().x + 6.0)
	var col := int(floor(ahead_x / ts))
	var row := int(floor(foot_y / ts))
	if col < 0 or col >= grid.columns:
		if not grid.wrap_x:
			return false
		col = posmod(col, grid.columns)
	if row < 0 or row >= grid.rows:
		if not grid.wrap_y:
			return false
		row = posmod(row, grid.rows)
	var kind := grid.cell_kind(col, row)
	return kind == TileKind.Kind.SOLID or kind == TileKind.Kind.BOUNCY


func on_slow_ball(enemy: Enemy, ball: Ball, reach: float) -> bool:
	if enemy.spec == null or enemy.deflect_lock > 0.0:
		return false
	var spec := enemy.spec
	ball.apply_deflection(enemy.global_position, spec.deflect_speed, spec.deflect_retain, spec.deflect_upward, reach)
	enemy.deflect_lock = spec.deflect_cooldown
	enemy.emit_deflected()
	return true
