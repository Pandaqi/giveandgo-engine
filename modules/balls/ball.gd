class_name Ball
extends Node2D
## One ball in play. Custom tile physics driven by BallTune + BallSpec, with
## wrap support. try_body_bounce kicks on contact; try_attach / try_release
## catch and throw. Any number of balls can exist at once. BallFlight owns
## pass growth tiers, the throw-curve assist and the corner slide.

signal bounced(normal: Vector2, impact_speed: float, surface: int, position: Vector2)
signal ground_touched(impact_speed: float)
signal pad_boosted(position: Vector2)
signal size_changed(level: int)
## A clean pass: the ball travelled from one player to another player without
## coming to rest in between. `from_slot` threw or kicked it, `to_slot` caught
## or touched it.
signal pass_made(from_slot: int, to_slot: int, position: Vector2)

enum State { FREE, HELD }

const GROUP := &"balls"
const MAX_SLOTS := 8
const POSITION_CORRECTION_MAX := 10.0
## Minimum impact speed (px/s) for a surface hit to count as a real bounce
## (a bank); rolling or resting contact stays below it.
const BANK_MIN_IMPACT := 150.0
const CORNER_STEP := 2.0
## A free ball slower than this on the ground, or stuck to a wall, has come to
## rest: a later touch by another player is then not a pass.
const PASS_STILL_SPEED := 24.0

var tune: BallTune
var spec: BallSpec
var state: State = State.FREE
## Growth tier: 0 = smallest start size, up to tune.max_level().
var grow_level: int = 0
## Slot of the player who currently owns the live pass (held or in flight),
## or -1 when the ball is at rest / dropped so no pass can count.
var clean_pass_from: int = -1
## Clean passes this ball has received since it last reset.
var clean_passes: int = 0
## Slot of the player who sent the last clean pass (-1 = none yet).
var last_pass_from: int = -1
var last_touch_slot: int = -1
## Slot that last kicked or threw the ball. Survives the catch, so a player
## catching their own ball back can be told apart from a teammate's ball.
var last_throw_slot: int = -1
var is_grounded: bool = false
var grid: ArenaGrid
## Position at the start of this tick (contacts sweep from here to now).
var previous_position: Vector2 = Vector2.ZERO
## Shot credit: who last kicked or threw the ball and bounced since.
var throw_slot: int = -1
var throw_origin: Vector2 = Vector2.ZERO
var bounce_count: int = 0
var hits_this_throw: int = 0
var hit_targets_this_throw: Dictionary = {}
var return_owner: Node2D
var behavior: BallBehavior
var velocity: Vector2 = Vector2.ZERO

var _anchor: Node2D
var _ignore_slot: int = -1
var _ignore_left: float = 0.0
var _bump_cooldown: PackedFloat32Array = PackedFloat32Array()
var _visuals: BallVisuals
var _flight: BallFlight
func setup(ball_tune: BallTune, ball_spec: BallSpec = null, arena_grid: ArenaGrid = null) -> void:
	tune = ball_tune
	spec = ball_spec if ball_spec != null else BallSpec.new()
	grid = arena_grid
	add_to_group(GROUP)
	z_index = 5
	_bump_cooldown.resize(MAX_SLOTS)
	_bump_cooldown.fill(0.0)
	_flight = BallFlight.new(self)
	_visuals = BallVisuals.new()
	_visuals.setup(tune, spec)
	_visuals.set_size_level(grow_level)
	add_child(_visuals)
	_bind_behavior()
func apply_tune(ball_tune: BallTune) -> void:
	tune = ball_tune
	grow_level = clampi(grow_level, 0, max_grow_level())
	if _visuals != null:
		_visuals.setup(tune, spec)
		_visuals.set_size_level(grow_level)
func apply_spec(ball_spec: BallSpec) -> void:
	spec = ball_spec
	if _visuals != null:
		_visuals.setup(tune, spec)
		_visuals.set_size_level(grow_level)
	_bind_behavior()
func bind_arena(arena_grid: ArenaGrid) -> void:
	grid = arena_grid
func radius() -> float:
	if spec == null or tune == null:
		return GameSizes.BALL_RADIUS
	return spec.radius(tune) * tune.size_scale(grow_level)
func half_extents() -> Vector2:
	var r := radius()
	return Vector2(r, r)
func max_grow_level() -> int:
	return tune.max_level() if tune != null else 4

## Moves the ball to a growth tier (clamped) and updates art + physics radius.
func set_grow_level(level: int, announce: bool = true) -> void:
	var next := tune.tier_level(level) if tune != null else maxi(level, 0)
	if next == grow_level:
		return
	grow_level = next
	if _visuals != null:
		_visuals.set_size_level(grow_level)
	if announce:
		size_changed.emit(grow_level)
func grow() -> void:
	set_grow_level(grow_level + 1)
func wrapped(point: Vector2) -> Vector2:
	return _wrapped(point)
func set_heat(chain_multiplier: int) -> void:
	if _visuals != null:
		_visuals.set_heat(chain_multiplier)
func speed() -> float:
	return velocity.length()
func is_free() -> bool:
	return state == State.FREE
func is_held() -> bool:
	return state == State.HELD
func is_stuck() -> bool:
	return behavior != null and behavior.is_stuck()
func anchor_node() -> Node2D:
	return _anchor
func is_held_by(anchor: Node2D) -> bool:
	return state == State.HELD and _anchor == anchor

## Moves a held ball to another hold anchor (multi-ball stacks re-seat balls).
func reanchor(anchor: Node2D) -> void:
	if state == State.HELD: _anchor = anchor
func can_be_caught_by(slot: int) -> bool:
	return state == State.FREE and not (_ignore_slot == slot and _ignore_left > 0.0)
func power_scale() -> float:
	var bonus := tune.launch_bonus_per_level * float(grow_level) if tune != null else 0.0
	return spec.kick_scale * (1.0 + bonus)
func launch_velocity(impulse: Vector2) -> Vector2:
	return impulse * power_scale()
func try_kick(impulse: Vector2, slot: int, lockout_time: float) -> bool:
	if state != State.FREE:
		return false
	velocity = impulse * power_scale()
	last_touch_slot = slot
	_note_touch(slot)
	_begin_shot(slot, null)
	_ignore_slot = slot
	_ignore_left = lockout_time
	_set_bump_cooldown(slot, maxf(lockout_time, 0.1))
	is_grounded = false
	_visuals.on_kick(impulse)
	return true
func try_attach(anchor: Node2D, slot: int) -> bool:
	if not can_be_caught_by(slot):
		return false
	state = State.HELD
	_anchor = anchor
	velocity = Vector2.ZERO
	is_grounded = false
	last_touch_slot = slot
	_note_touch(slot)
	_clear_shot()
	global_position = _wrapped(anchor.global_position)
	WrapSnap.reset(self)
	previous_position = global_position
	_visuals.on_catch()
	return true
func try_release(anchor: Node2D, launch: Vector2, slot: int, lockout_time: float, thrower: Node2D = null, assist: float = 0.0, targets: Array[Vector2] = []) -> bool:
	if state != State.HELD or _anchor != anchor:
		return false
	state = State.FREE
	_anchor = null
	global_position = _wrapped(anchor.global_position)
	WrapSnap.reset(self)
	previous_position = global_position
	velocity = launch
	last_touch_slot = slot
	_begin_shot(slot, thrower if thrower != null else anchor)
	_ignore_slot = slot
	_ignore_left = lockout_time
	_set_bump_cooldown(slot, maxf(lockout_time, 0.1))
	is_grounded = false
	_flight.on_release(assist, targets)
	_visuals.on_kick(launch)
	return true

## Releases the ball without a throw (player downed or removed).
func force_release(anchor: Node2D, launch: Vector2 = Vector2.ZERO) -> void:
	if state != State.HELD or _anchor != anchor:
		return
	state = State.FREE
	_anchor = null
	global_position = _wrapped(anchor.global_position)
	WrapSnap.reset(self)
	previous_position = global_position
	velocity = launch
	_ignore_slot = -1
	_ignore_left = 0.0
	_clear_shot()
	drop_pass()
	is_grounded = false

## Automatic body kick: a free ball touching a player's round body bounces
## off along the contact normal. `reach` is body radius + ball radius. It
## never locks the player out of catching their own ball.
func try_body_bounce(
	body_origin: Vector2,
	body_velocity: Vector2,
	slot: int,
	reach: float,
	push: float,
	restitution: float,
	cooldown: float
) -> bool:
	if state != State.FREE or slot < 0 or slot >= MAX_SLOTS:
		return false
	if _bump_cooldown[slot] > 0.0:
		return false
	if behavior != null and behavior.homing() and _returning_to_slot(slot):
		return false
	var offset := global_position - body_origin
	if grid != null:
		offset = grid.nearest_delta(body_origin, global_position)
	var distance := offset.length()
	if distance > reach:
		return false
	var normal := offset / distance if distance > 0.001 else Vector2.UP
	velocity = BallPhysics.body_bounce_velocity(velocity, normal, body_velocity, push, restitution) * power_scale()
	var correction := normal * minf(maxf(0.0, reach - distance) + 0.5, POSITION_CORRECTION_MAX)
	global_position = _wrapped(global_position + correction)
	# A ball squeezed between the body and a wall must stay on this side of
	# the wall: push it out of any tile the correction buried it in.
	if grid != null:
		global_position = _wrapped(TileMover.depenetrate(grid, global_position, half_extents(), true))
	_set_bump_cooldown(slot, cooldown)
	last_touch_slot = slot
	_note_touch(slot)
	_begin_shot(slot, null)
	is_grounded = false
	_visuals.on_kick(velocity)
	return true

## Enemy swat: pushes the ball away without giving the swatter credit.
func apply_deflection(source_position: Vector2, push_speed: float, retain: float, upward: float, min_separate_distance: float) -> void:
	if state != State.FREE:
		return
	var offset := global_position - source_position
	var distance := offset.length()
	velocity = BallPhysics.deflect_velocity(velocity, global_position, source_position, push_speed, retain, upward)
	var direction := offset
	if direction.length_squared() < 0.0001:
		direction = Vector2.UP
	var overlap := minf(maxf(0.0, min_separate_distance - distance), POSITION_CORRECTION_MAX)
	global_position = _wrapped(global_position + direction.normalized() * overlap)
	if grid != null:
		global_position = _wrapped(TileMover.depenetrate(grid, global_position, half_extents(), true))
	_clear_shot()
	drop_pass()
	is_grounded = false
	_visuals.on_bounce(push_speed)
	_visuals.on_kick(velocity)
func reset_at(at: Vector2) -> void:
	state = State.FREE
	_anchor = null
	_ignore_slot = -1
	_ignore_left = 0.0
	_bump_cooldown.fill(0.0)
	global_position = _wrapped(at)
	WrapSnap.reset(self)
	previous_position = global_position
	velocity = Vector2.ZERO
	last_touch_slot = -1
	clean_pass_from = -1
	clean_passes = 0
	last_pass_from = -1
	grow_level = 0
	_flight.reset()
	_clear_shot()
	is_grounded = false
	if _visuals != null:
		_visuals.set_size_level(grow_level)
		_visuals.on_pop()
func _bind_behavior() -> void:
	behavior = BallBehaviors.create(spec.behavior if spec != null else &"standard")
	behavior.setup(self)

## Ends the live pass and its chain: the ball came to rest, stuck to a wall,
## was dropped or deflected. A later touch by another player is no pass and
## the clean pass count starts again from zero.
func drop_pass() -> void:
	clean_pass_from = -1
	clean_passes = 0

## Slot that sent a live pass to `slot`, or -1 when this touch is no pass.
func pass_source_for(slot: int) -> int:
	if clean_pass_from >= 0 and clean_pass_from != slot:
		return clean_pass_from
	return -1

## Records a player touch for pass tracking: a touch by another player while
## `slot` still owns a live pass is a clean pass (emitted once, grows the
## ball one tier and starts a new flight from the receiver).
func _note_touch(slot: int) -> void:
	if slot < 0:
		clean_pass_from = -1
		return
	if clean_pass_from >= 0 and clean_pass_from != slot:
		var from_slot := clean_pass_from
		clean_passes += 1
		last_pass_from = from_slot
		_flight.register_pass()
		pass_made.emit(from_slot, slot, global_position)
	clean_pass_from = slot

## Records a target hit for the current throw. One hit per target per throw:
## returns false when `target_id` was already hit in this throw.
func register_hit(target_id: int) -> bool:
	if hit_targets_this_throw.has(target_id):
		return false
	hit_targets_this_throw[target_id] = true
	hits_this_throw += 1
	return true

## Starts a new shot credit for `slot` from the ball's current position.
func _begin_shot(slot: int, owner_node: Node2D) -> void:
	clean_pass_from = slot
	throw_slot = slot
	last_throw_slot = slot
	throw_origin = global_position
	bounce_count = 0
	hits_this_throw = 0
	hit_targets_this_throw.clear()
	return_owner = owner_node
	if behavior != null:
		behavior.on_flight_started(self)

## Hands a returning ball (boomerang) back to its owner. A Player with room
## catches it; a downed, respawning or frozen owner lets it go; full hands
## leave it orbiting. Other owner nodes just hold it via try_attach().
func return_to_owner() -> bool:
	var owner_node := return_owner
	if owner_node == null or not is_instance_valid(owner_node):
		return false
	if owner_node.has_method(&"take_ball"):
		if bool(owner_node.get(&"downed")) or bool(owner_node.get(&"respawning")) or bool(owner_node.get(&"frozen")):
			return_owner = null
			return false
		if owner_node.has_method(&"has_room_for_ball") and not bool(owner_node.call(&"has_room_for_ball")):
			return false
		return bool(owner_node.call(&"take_ball", self))
	return try_attach(owner_node, maxi(throw_slot, 0))

## True when `slot` is the player this shot is returning to: their body must
## not kick the ball away from its own catch.
func _returning_to_slot(slot: int) -> bool:
	if return_owner == null or not is_instance_valid(return_owner):
		return false
	if not return_owner.has_method(&"take_ball"):
		return false
	return int(return_owner.get(&"slot")) == slot

## Drops the shot credit (caught, swatted or reset).
func _clear_shot() -> void:
	throw_slot = -1
	throw_origin = global_position
	bounce_count = 0
	return_owner = null
	_flight.clear_shot()
	if behavior != null:
		behavior.on_flight_started(self)

func _wrapped(point: Vector2) -> Vector2:
	if grid == null:
		return point
	return grid.wrap_point(point)

## True when moving from `before` to `after` crossed a wrap seam (a jump of
## more than half the arena on a wrapping axis).
func wrap_jumped(before: Vector2, after: Vector2) -> bool:
	return grid != null and SegmentMath.wrap_jumped(before, after, grid.size(), grid.wrap_x, grid.wrap_y)

func _physics_process(delta: float) -> void:
	if tune == null or spec == null:
		return
	previous_position = global_position
	_tick_timers(delta)
	if state == State.HELD:
		_flight.touch_still()
		if is_instance_valid(_anchor):
			var before_hold := global_position
			global_position = _wrapped(_anchor.global_position)
			if wrap_jumped(before_hold, global_position):
				WrapSnap.reset(self)
			previous_position = global_position
		else:
			state = State.FREE
			_anchor = null
			velocity = Vector2.ZERO
			is_grounded = false
		_visuals.tick(global_position, Vector2.ZERO, true, delta)
		return
	_flight.tick_free(delta)
	if clean_pass_from >= 0 and (is_stuck() or (is_grounded and velocity.length() <= PASS_STILL_SPEED)):
		# A ball lying still (or glued to a wall) can no longer be passed:
		# the flight from the last player ended before the next touch.
		drop_pass()
	velocity.y = minf(velocity.y + spec.gravity(tune) * delta, tune.max_fall_speed)
	if is_grounded:
		velocity.x = move_toward(velocity.x, 0.0, tune.roll_friction * delta)
	else:
		velocity *= maxf(0.0, 1.0 - tune.air_drag * delta)
	var current_speed := velocity.length()
	var top_speed := spec.max_speed(tune)
	if current_speed > top_speed:
		velocity *= top_speed / current_speed
	if behavior != null:
		behavior.tick(self, delta)
	_flight.hunt_velocity(delta)
	_move_and_bounce(delta)
	var wrap_size := grid.size() if grid != null else Vector2.ZERO
	var wrap_x := grid != null and grid.wrap_x
	var wrap_y := grid != null and grid.wrap_y
	_visuals.tick(global_position, velocity, false, delta, wrap_size, wrap_x, wrap_y)

func _move_and_bounce(delta: float) -> void:
	if grid == null:
		global_position += velocity * delta
		return
	var pre := velocity
	var was_grounded := is_grounded
	var before_move := global_position
	var result := TileMover.move(grid, global_position, half_extents(), velocity, delta, true)
	global_position = result.position
	if wrap_jumped(before_move, global_position):
		WrapSnap.reset(self)
	if (result.hit_x != 0 or result.hit_y != 0) and _flight.try_corner_slide(global_position, pre):
		return
	velocity = result.velocity
	var rest := spec.restitution(tune)
	var max_impact := 0.0
	var hit_normal := Vector2.ZERO
	var hit_surface := TileKind.Kind.SOLID
	if result.hit_x != 0:
		var normal_x := Vector2(-float(result.hit_x), 0.0)
		var incoming_x := Vector2(pre.x, 0.0)
		var out_x := BallPhysics.bounce(incoming_x, normal_x, rest, tune.wall_friction, tune.min_bounce_speed)
		velocity.x = out_x.x
		var impact_x := maxf(0.0, -incoming_x.dot(normal_x))
		if impact_x > max_impact:
			max_impact = impact_x
			hit_normal = normal_x
			hit_surface = TileKind.Kind.SOLID
	if result.hit_y != 0:
		var normal_y := Vector2(0.0, -float(result.hit_y))
		var incoming_y := Vector2(velocity.x, pre.y)
		var out_y := BallPhysics.bounce(incoming_y, normal_y, rest, tune.floor_friction if result.hit_y > 0 else tune.wall_friction, tune.min_bounce_speed)
		velocity.y = out_y.y
		if result.hit_y > 0:
			velocity.x = out_y.x
		var impact_y := maxf(0.0, -incoming_y.dot(normal_y))
		if impact_y > max_impact:
			max_impact = impact_y
			hit_normal = normal_y
			hit_surface = result.surface as TileKind.Kind
		if result.hit_y > 0 and result.surface == TileKind.Kind.BOUNCY:
			velocity.y = -maxf(absf(velocity.y) * tune.pad_restitution, tune.pad_ball_boost)
			pad_boosted.emit(global_position)
			_visuals.on_bounce(impact_y)
	if max_impact >= BANK_MIN_IMPACT:
		bounce_count += 1
	if max_impact > 0.0 and behavior != null: behavior.on_surface_hit(self, hit_normal, max_impact, hit_surface)
	is_grounded = result.hit_y > 0
	if max_impact >= tune.bounce_sound_min_speed:
		_visuals.on_bounce(max_impact)
		bounced.emit(hit_normal, max_impact, hit_surface, global_position)
	if is_grounded and not was_grounded:
		ground_touched.emit(max_impact)

func _tick_timers(delta: float) -> void:
	_ignore_left = maxf(0.0, _ignore_left - delta)
	if _ignore_left <= 0.0:
		_ignore_slot = -1
	for index in MAX_SLOTS:
		_bump_cooldown[index] = maxf(0.0, _bump_cooldown[index] - delta)

func _set_bump_cooldown(slot: int, amount: float) -> void:
	if slot >= 0 and slot < MAX_SLOTS: _bump_cooldown[slot] = maxf(_bump_cooldown[slot], amount)

func debug_circles() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if tune == null:
		return list
	var entry := {"pos": global_position, "radius": radius(), "color": Color(1.0, 1.0, 1.0, 0.7), "width": 1.5}
	if is_free(): entry["velocity"] = velocity
	list.append(entry)
	return list
