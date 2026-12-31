class_name Enemy
extends Node2D
## A monster on the arena. Shared physics and combat live here; the behavior
## script gives each type its own movement and ball response.

signal defeated(enemy: Enemy, slot: int, position: Vector2)
signal damaged(enemy: Enemy, position: Vector2)
signal deflected(enemy: Enemy, position: Vector2)
signal nudged(enemy: Enemy, position: Vector2)
@warning_ignore("unused_signal")
signal shot_requested(enemy: Enemy, origin: Vector2, direction: Vector2)

const FLASH_TIME := 0.14
const SPAWN_POP_TIME := 0.18

var spec: EnemySpec
var behavior: EnemyBehavior
var grid: ArenaGrid
var active: bool = false
var health: int = 1
var speed_scale: float = 1.0
var fire_scale: float = 1.0
var pad_boost: float = 760.0
var nudge_tune: EnemyTune
## Seconds left sliding helplessly after a shove (its own AI pauses).
var stagger_left: float = 0.0
## Short lock that stops one shove from chain-bumping back and forth.
var chain_lock: float = 0.0
## Short lock between two shoves of the same monster.
var nudge_lock: float = 0.0
## Player to credit when this shove leads to a defeat (spikes, chains).
var last_nudge_slot: int = -1
## Optional starting walk direction (-1 or 1); 0 lets the monster pick one.
var patrol_dir: float = 0.0
var target_position: Vector2 = Vector2.ZERO
## Probe-only: when true, sees_target() is always false so a simulated
## monster never chases the mobility probe's fake player.
var blind_to_target: bool = false
var velocity: Vector2 = Vector2.ZERO
## Position at the start of the last physics tick (swept relative contacts).
var previous_position: Vector2 = Vector2.ZERO
var deflect_lock: float = 0.0
var shot_cooldown: float = 0.0
## Last ball that hurt this monster and what defeated it ("ball", "stomp",
## "blast", "spikes"), so skill rewards can tell how a kill happened.
var last_hit_ball: Ball
var defeat_source: StringName = &""

var _sprite: Sprite2D
var _rng: RandomNumberGenerator
var _on_floor: bool = false
var _hit_wall: int = 0
var _anim_time: float = 0.0
var _flash_left: float = 0.0
var _tween: Tween


func _init() -> void:
	z_index = 2
	_sprite = Sprite2D.new()
	_sprite.material = PixelOutline.important_material(Color(1.0, 0.42, 0.32, 1.0))
	_sprite.visible = false
	add_child(_sprite)
	visible = false
	set_physics_process(false)


func setup(enemy_spec: EnemySpec, arena_grid: ArenaGrid, bounce_speed: float = 760.0, tune: EnemyTune = null) -> void:
	spec = enemy_spec
	grid = arena_grid
	pad_boost = bounce_speed
	nudge_tune = tune
	if spec == null:
		return
	behavior = EnemyBehaviors.create(spec.behavior)
	behavior.setup(self)
	_sprite.texture = spec.sprite
	_sprite.hframes = maxi(spec.frame_count, 1)
	_sprite.vframes = 1
	_sprite.position = spec.sprite_offset
	_sprite.modulate = spec.color


func bind_arena(arena_grid: ArenaGrid) -> void:
	grid = arena_grid


func half_extents() -> Vector2:
	if spec == null:
		return Vector2(16.0, 14.0)
	return spec.body_size * 0.5


func spawn_at(world_position: Vector2, rng: RandomNumberGenerator, enemy_speed_scale: float = 1.0, enemy_fire_scale: float = 1.0, health_bonus: int = 0) -> void:
	if spec == null or grid == null:
		return
	_rng = rng
	_kill_tween()
	global_position = TileMover.depenetrate(grid, grid.wrap_point(world_position), half_extents())
	previous_position = global_position
	WrapSnap.reset(self)
	velocity = Vector2.ZERO
	target_position = global_position
	speed_scale = maxf(enemy_speed_scale, 0.05)
	fire_scale = maxf(enemy_fire_scale, 0.05)
	health = maxi(1, spec.max_health + health_bonus)
	last_hit_ball = null
	defeat_source = &""
	_on_floor = false
	_hit_wall = 0
	deflect_lock = 0.0
	nudge_lock = 0.0
	stagger_left = 0.0
	chain_lock = 0.0
	last_nudge_slot = -1
	shot_cooldown = spec.shot_interval * fire_scale * rng.randf_range(0.45, 0.9)
	_anim_time = rng.randf() * float(maxi(spec.frame_count, 1))
	_flash_left = 0.0
	active = true
	visible = true
	_sprite.visible = true
	_sprite.modulate = spec.color
	_sprite.scale = Vector2.ONE
	modulate = Color.WHITE
	scale = Vector2(0.5, 0.5)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, SPAWN_POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	set_physics_process(true)


## Sets up the monster for headless simulation (EnemyStuckProbe): same state
## as spawn_at but without the pop tween or automatic physics processing.
func place_for_probe(world_position: Vector2, rng: RandomNumberGenerator, enemy_speed_scale: float = 1.0) -> void:
	if spec == null or grid == null:
		return
	_rng = rng
	global_position = TileMover.depenetrate(grid, grid.wrap_point(world_position), half_extents())
	previous_position = global_position
	velocity = Vector2.ZERO
	target_position = global_position
	speed_scale = maxf(enemy_speed_scale, 0.05)
	fire_scale = 1.0
	health = maxi(1, spec.max_health)
	last_hit_ball = null
	defeat_source = &""
	_on_floor = false
	_hit_wall = 0
	deflect_lock = 0.0
	nudge_lock = 0.0
	stagger_left = 0.0
	chain_lock = 0.0
	last_nudge_slot = -1
	shot_cooldown = spec.shot_interval
	_anim_time = 0.0
	_flash_left = 0.0
	active = true
	visible = false
	_sprite.visible = false


func deactivate() -> void:
	active = false
	_kill_tween()
	visible = false
	_sprite.visible = false
	_sprite.modulate = spec.color if spec != null else Color.WHITE
	scale = Vector2.ONE
	velocity = Vector2.ZERO
	set_physics_process(false)


func set_target(world_position: Vector2) -> void:
	target_position = world_position


func delta_to(world_position: Vector2) -> Vector2:
	if grid == null:
		return world_position - global_position
	return grid.nearest_delta(global_position, world_position)


func on_floor() -> bool:
	return _on_floor


func hit_wall() -> int:
	return _hit_wall


func random_float(minimum: float, maximum: float) -> float:
	if _rng == null:
		return (minimum + maximum) * 0.5
	return _rng.randf_range(minimum, maximum)


## True when the target (usually the nearest player) is within the monster's
## senses: close enough on both axes and in clear line of sight.
func sees_target(range_x: float, range_y: float) -> bool:
	if grid == null or range_x <= 0.0 or blind_to_target:
		return false
	var delta := delta_to(target_position)
	if absf(delta.x) > range_x or absf(delta.y) > range_y:
		return false
	var steps := int(ceil(delta.length() / (float(grid.tile_size) * 0.5)))
	for step in range(1, steps):
		var point := global_position + delta * (float(step) / float(maxi(steps, 1)))
		if grid.is_solid(int(floor(point.x / float(grid.tile_size))), int(floor(point.y / float(grid.tile_size)))):
			return false
	return true


func face(direction_x: float) -> void:
	if absf(direction_x) > 0.05:
		_sprite.flip_h = direction_x < 0.0


func emit_deflected() -> void:
	deflected.emit(self, global_position)


## Standard ground movement: gravity, tile collision, wrap and bouncy pads.
func move_grounded(delta: float) -> void:
	if spec == null or grid == null:
		return
	velocity.y = minf(velocity.y + spec.gravity * delta, spec.max_fall_speed)
	var before := global_position
	# A staggering monster is not stopped by spikes: it slides or drops onto
	# them and StageContacts.resolve_enemy_hazards finishes it.
	var result := TileMover.move(grid, global_position, half_extents(), velocity, delta, stagger_left <= 0.0)
	global_position = result.position
	_snap_if_wrapped(before, global_position)
	velocity = result.velocity
	_on_floor = result.hit_y > 0
	_hit_wall = result.hit_x
	if _on_floor and result.surface == TileKind.Kind.BOUNCY and pad_boost > 0.0:
		velocity.y = -pad_boost
		_on_floor = false


## Free flight movement (ignores solid tiles, still wraps around the arena).
func move_free(delta: float) -> void:
	if grid == null:
		global_position += velocity * delta
		return
	var before := global_position
	global_position = grid.wrap_point(before + velocity * delta)
	_snap_if_wrapped(before, global_position)
	_on_floor = false
	_hit_wall = 0


## Enemies have no previous_position; a jump larger than half the arena on a
## wrapping axis is a wrap seam, so physics interpolation must not smear it.
func _snap_if_wrapped(before: Vector2, after: Vector2) -> void:
	if grid != null and SegmentMath.wrap_jumped(before, after, grid.size(), grid.wrap_x, grid.wrap_y):
		WrapSnap.reset(self)


## Resolves a free-ball contact. Returns: "killed", "damaged", "nudged",
## "deflected", "ignored" or "none". Callers decide the feedback and score.
## `ball_speed` is the closing speed between ball and monster (relative
## velocity), so a resting ball hit by a falling monster still counts, and
## `relative_velocity` (ball velocity minus monster velocity) gives the hit
## direction. A hit is STRONG when a player touched the ball at some point
## (`slot` >= 0) and it is still moving faster than the monster's
## min_hit_speed; any other ball is WEAK. Depending on nudge_tune.nudge_mode
## weak or strong hits shove the monster instead of (or before) dealing
## damage; the ball bounces off a shoved monster either way.
func take_hit(ball: Ball, ball_speed: float, slot: int, relative_velocity: Vector2 = Vector2.ZERO) -> StringName:
	if not active or spec == null or ball == null:
		return &"none"
	var hit_velocity := relative_velocity if relative_velocity.length_squared() > 1.0 else ball.velocity
	var mode: EnemyTune.NudgeMode = nudge_tune.nudge_mode if nudge_tune != null else EnemyTune.NudgeMode.OFF
	var weak := slot < 0 or ball_speed < spec.min_hit_speed
	if weak or mode == EnemyTune.NudgeMode.SHOVE_ONLY:
		if mode != EnemyTune.NudgeMode.OFF and _try_nudge(ball, ball_speed, slot, hit_velocity):
			return &"nudged"
		var reach := spec.body_radius + ball.radius() + 2.0
		if behavior != null and behavior.on_slow_ball(self, ball, reach):
			return &"deflected"
		if not weak:
			_bounce_ball(ball, reach)
			return &"deflected"
		return &"ignored"
	if behavior != null and behavior.try_dodge(self, ball, slot):
		return &"dodged"
	if mode == EnemyTune.NudgeMode.EVERY_HIT:
		_try_nudge(ball, ball_speed, slot, hit_velocity)
	var damage := 1
	if ball.spec != null:
		damage = maxi(1, ball.spec.damage)
	ball.velocity *= spec.splat_ball_retain
	last_hit_ball = ball
	health -= damage
	if health <= 0:
		active = false
		defeat_source = &"ball"
		if behavior != null:
			behavior.on_defeated(self, defeat_source)
		defeated.emit(self, slot, global_position)
		_play_death()
		return &"killed"
	_flash_left = FLASH_TIME
	_sprite.modulate = Color(2.2, 2.2, 2.2, 1.0)
	damaged.emit(self, global_position)
	return &"damaged"


## Shoves this monster: `direction` is the travel direction of whatever hit
## it, `speed` the push speed, `upward` the pop, `stun` the stagger time and
## `slot` the player to credit when the shove leads to a defeat. While
## staggered the monster slides on its own (friction slows it), its behavior
## AI pauses until stagger_left runs out.
func apply_nudge(direction: Vector2, speed: float, upward: float, stun: float, slot: int) -> void:
	if not active or spec == null or speed <= 0.0:
		return
	var dir := direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT
	if behavior != null and behavior.flying():
		velocity = dir * speed + Vector2(0.0, -upward * 0.3)
	else:
		var push_x := dir.x
		if absf(push_x) < 0.3:
			push_x = 0.3 * (1.0 if push_x >= 0.0 else -1.0)
		velocity.x = push_x * speed
		velocity.y = -upward * clampf(0.6 - dir.y * 0.6, 0.15, 1.0)
	stagger_left = maxf(stagger_left, stun)
	last_nudge_slot = slot
	face(dir.x)


## A ball hit under the nudge rules: shove the monster and bounce the ball
## back. False when the monster is immovable, locked or has no nudge tune.
func _try_nudge(ball: Ball, ball_speed: float, slot: int, hit_velocity: Vector2 = Vector2.ZERO) -> bool:
	if nudge_tune == null or nudge_lock > 0.0 or spec.nudge_scale <= 0.0:
		return false
	var push_scale := spec.nudge_scale
	if ball.spec != null:
		push_scale *= ball.spec.nudge_multiplier
	if push_scale <= 0.0:
		return false
	var travel := hit_velocity if hit_velocity.length_squared() > 1.0 else ball.velocity
	var direction := travel.normalized() if travel.length_squared() > 1.0 else Vector2(signf(global_position.x - ball.global_position.x), 0.0)
	var push := minf(nudge_tune.nudge_push + ball_speed * nudge_tune.nudge_speed_transfer, nudge_tune.nudge_max_speed) * push_scale
	apply_nudge(direction, push, nudge_tune.nudge_upward * push_scale, nudge_tune.nudge_stun, slot)
	var reach := spec.body_radius + ball.radius() + 2.0
	ball.apply_deflection(global_position, spec.deflect_speed, spec.deflect_retain, spec.deflect_upward, reach)
	nudge_lock = spec.deflect_cooldown
	deflect_lock = maxf(deflect_lock, spec.deflect_cooldown)
	nudged.emit(self, global_position)
	return true


## Plain swat of a strong ball against an immovable monster (SHOVE_ONLY mode).
func _bounce_ball(ball: Ball, reach: float) -> void:
	ball.apply_deflection(global_position, spec.deflect_speed, spec.deflect_retain, spec.deflect_upward, reach)
	deflect_lock = maxf(deflect_lock, spec.deflect_cooldown)
	emit_deflected()


## A staggered monster coasts on its own momentum. Ground monsters slow with
## nudge friction and bounce softly off walls; flyers keep their new velocity
## and drag slowly to a stop.
func _tick_stagger(delta: float) -> void:
	var friction := nudge_tune.nudge_friction if nudge_tune != null else 950.0
	stagger_left = maxf(0.0, stagger_left - delta)
	if behavior != null and behavior.flying():
		move_free(delta)
		velocity = velocity.move_toward(Vector2.ZERO, friction * 0.3 * delta)
		return
	var speed_before := absf(velocity.x)
	var dir_before := signf(velocity.x)
	velocity.x = move_toward(velocity.x, 0.0, friction * delta)
	move_grounded(delta)
	if _hit_wall != 0 and stagger_left > 0.0:
		velocity.x = -dir_before * speed_before * 0.45


func _physics_process(delta: float) -> void:
	if not active or spec == null:
		return
	deflect_lock = maxf(0.0, deflect_lock - delta)
	nudge_lock = maxf(0.0, nudge_lock - delta)
	chain_lock = maxf(0.0, chain_lock - delta)
	_anim_time += delta
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_sprite.modulate = spec.color
	var before_tick := global_position
	if stagger_left > 0.0:
		_tick_stagger(delta)
	elif behavior != null:
		behavior.tick(self, delta)
	if grid != null:
		global_position = grid.wrap_point(global_position)
		if behavior != null and SegmentMath.wrap_jumped(before_tick, global_position, grid.size(), grid.wrap_x, grid.wrap_y):
			behavior.on_wrapped(self)
	previous_position = before_tick
	_sprite.frame = int(_anim_time * spec.animate_fps) % maxi(spec.frame_count, 1)


## Removes the enemy at once, ignoring health and ball speed (respawn blast,
## stomp). `source` tells skill rewards how it died: "stomp", "blast", ...
func force_defeat(slot: int = -1, source: StringName = &"") -> void:
	if not active:
		return
	active = false
	health = 0
	defeat_source = source
	if behavior != null:
		behavior.on_defeated(self, source)
	defeated.emit(self, slot, global_position)
	_play_death()


func _play_death() -> void:
	set_physics_process(false)
	_kill_tween()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "scale", Vector2(1.45, 0.25), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 0.0, 0.14)
	_tween.chain().tween_callback(_finish_death)


func _finish_death() -> void:
	visible = false
	modulate = Color.WHITE
	scale = Vector2.ONE
	if spec != null:
		_sprite.modulate = spec.color


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func debug_circles() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if spec == null:
		return list
	list.append({"pos": global_position, "radius": spec.body_radius, "color": Color(1.0, 0.55, 0.75, 0.65), "width": 2.0})
	return list
