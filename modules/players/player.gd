class_name Player
extends Node2D
## A player character: platforming on tile arenas (double jump, wall cling,
## wall jump, 360 degree aim dash, dash-jump cancel, fast fall), body kicks,
## dash-catch, a stack of held balls and hold-to-aim throws. Driven only by
## PlayerIntent so any device or network can steer it.

signal jumped(slot: int, position: Vector2, kind: StringName)
@warning_ignore("unused_signal") signal landed(slot: int, impact_speed: float, position: Vector2)
@warning_ignore("unused_signal") signal kicked_ball(slot: int, position: Vector2)
@warning_ignore("unused_signal") signal caught_ball(slot: int, position: Vector2)
@warning_ignore("unused_signal") signal threw_ball(slot: int, position: Vector2)
@warning_ignore("unused_signal") signal pad_bounced(slot: int, position: Vector2)
signal dashed(slot: int, position: Vector2, direction: Vector2)

const GROUP := &"players"
const DIRECTION_DEADZONE := 0.15
const MAX_HOLD_SLOTS := 3
## Extra anchor offsets for the second and third held ball (behind the first).
const HOLD_STACK_OFFSETS: Array[Vector2] = [Vector2(-16.0, 11.0), Vector2(16.0, 11.0)]

var slot: int = 0
var tune: PlayerTune
var ball_tune: BallTune
var intent: PlayerIntent = PlayerIntent.new()
var facing: float = 1.0
var grid: ArenaGrid
var balls: Array[Ball] = []
var downed: bool = false
var respawning: bool = false
var shield: int = 0
var boost_left: float = 0.0
## Frozen players ignore input (held on the login screen and the world map).
var frozen: bool = false
## Skin picked on the login screen: character row and tint colour.
var character: int = 0
var skin_color: Color = Color(0.0, 0.0, 0.0, 0.0)
## Aim-helper strength for this player (0 = none, 1 = full), set by the stage.
var aim_assist: float = 0.0
## Target points the aim helper may pull toward, refreshed by the stage.
var aim_targets: Array[Vector2] = []
var invulnerable_left: float = 0.0
var dash_invulnerable_left: float = 0.0
var velocity: Vector2 = Vector2.ZERO
## Tutorial flags: set once the player performs the move, cleared each round.
var did_move: bool = false
var did_jump: bool = false
var did_double_jump: bool = false
var did_wall_jump: bool = false
var did_dash: bool = false
var did_kick: bool = false
var did_catch: bool = false
var did_aim: bool = false
var did_throw: bool = false
var did_stomp: bool = false

var _visuals: PlayerVisuals
var _ball_play: PlayerBallPlay
var _respawn: PlayerRespawn
var _hold_anchor: Node2D
var _hold_anchors: Array[Node2D] = []
var _aim_indicator: PlayerAimIndicator
## Held balls, oldest first; the last entry is the one thrown next.
var _held_balls: Array[Ball] = []
var _holding: bool = false
var _on_floor: bool = false
var _wall_dir: int = 0
var _air_jumps_left: int = 0
var _dashes_left: int = 0
var _aim_direction: Vector2 = Vector2.RIGHT
var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _jump_cut_available: bool = false
var _dash_left: float = 0.0
var _air_cancel_left: float = 0.0
var _dash_cd_left: float = 0.0
var _dash_grace_left: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _wall_stick_left: float = 0.0
var _blink_delta: float = 0.0
var _prev_position: Vector2 = Vector2.ZERO
func setup(player_slot: int, player_tune: PlayerTune, ball_physics_tune: BallTune) -> void:
	slot = player_slot
	tune = player_tune
	ball_tune = ball_physics_tune
	if not is_in_group(GROUP):
		add_to_group(GROUP)
	z_index = 3
	_visuals = PlayerVisuals.new()
	_visuals.set_color(color_for_display())
	_visuals.set_character(character)
	add_child(_visuals)
	for index in MAX_HOLD_SLOTS:
		var anchor := Node2D.new()
		anchor.name = "HoldAnchor" if index == 0 else "HoldAnchor%d" % (index + 1)
		anchor.position = tune.hold_offset if tune != null else Vector2.ZERO
		add_child(anchor)
		_hold_anchors.append(anchor)
	_hold_anchor = _hold_anchors[0]
	_aim_indicator = PlayerAimIndicator.new()
	_aim_indicator.name = "AimIndicator"
	_aim_indicator.z_index = 2
	add_child(_aim_indicator)
	_ball_play = PlayerBallPlay.new(self)
	_respawn = PlayerRespawn.new(self)
	_visuals.on_spawn()
	apply_tune(player_tune, ball_physics_tune)

func apply_tune(player_tune: PlayerTune, ball_physics_tune: BallTune) -> void:
	tune = player_tune
	ball_tune = ball_physics_tune
	if tune == null:
		return
	place_hold_anchors(_aim_direction, tune.hold_aim_shift)
	if _visuals != null:
		_visuals.set_look(tune.look, tune.body_size)
		_visuals.set_color(color_for_display())
		_visuals.set_shadow_tune(
			tune.shadow_near_scale, tune.shadow_far_scale,
			tune.shadow_near_alpha, tune.shadow_far_alpha, tune.shadow_fade_distance
		)

## Moves the hold anchors to the aiming side; stacked balls sit behind the top.
func place_hold_anchors(aim: Vector2, shift: float) -> void:
	if tune == null:
		return
	var base := tune.hold_offset + aim * shift
	for index in _hold_anchors.size():
		var offset := Vector2.ZERO
		if index > 0:
			offset = HOLD_STACK_OFFSETS[mini(index - 1, HOLD_STACK_OFFSETS.size() - 1)]
		_hold_anchors[index].position = base + offset

## Applies the picked character row and tint colour (select screen).
func apply_skin(character_index: int, color: Color) -> void:
	character = character_index
	skin_color = color
	if _visuals != null:
		_visuals.set_character(character)
		_visuals.set_color(color_for_display())

## Tint used for this player: the picked colour, else the slot colour.
func color_for_display() -> Color:
	if skin_color.a > 0.0:
		return skin_color
	return tune.color_for_slot(slot) if tune != null else Color.WHITE

func bind_arena(arena_grid: ArenaGrid) -> void:
	grid = arena_grid
func set_balls(ball_list: Array[Ball]) -> void:
	balls = ball_list
## Takes a free ball straight into the player's hands (tests, powerups).
func take_ball(ball: Ball) -> bool:
	return _ball_play.catch_ball(ball)
## Clean pass received: refills the dash and boosts the next throw.
func grant_pass_tempo() -> void:
	if _ball_play != null:
		_ball_play.on_pass_received()
func half_extents() -> Vector2:
	if tune == null:
		return GameSizes.PLAYER_SIZE * 0.5
	return tune.body_size * 0.5
## Secret hurtbox half extents: the body box inset by PlayerTune.hurt_inset.
func hurt_half_extents() -> Vector2:
	var half := half_extents()
	var inset := tune.hurt_inset if tune != null else 0.0
	return Vector2(maxf(half.x - inset, 2.0), maxf(half.y - inset, 2.0))

## The ball thrown next: the newest held ball (top of the stack).
func get_held_ball() -> Ball:
	return _held_balls.back() if _holding and not _held_balls.is_empty() else null

func get_held_balls() -> Array[Ball]:
	return _held_balls
func held_count() -> int:
	return _held_balls.size()
func has_room_for_ball() -> bool:
	var limit := tune.max_held_balls if tune != null else MAX_HOLD_SLOTS
	return _held_balls.size() < clampi(limit, 1, MAX_HOLD_SLOTS)
func is_holding() -> bool:
	return _holding
func sync_holding() -> void:
	_holding = not _held_balls.is_empty()
## Hold anchor for stack position `index` (0 = front/top ball).
func hold_anchor_for(index: int) -> Node2D:
	return _hold_anchors[clampi(index, 0, _hold_anchors.size() - 1)]
## True while the throw button is held with a ball: aiming mode.
func is_aiming() -> bool:
	return _holding and _ball_play != null and _ball_play.aiming
func is_on_floor_state() -> bool:
	return _on_floor
func is_downed() -> bool:
	return downed
## True during a dash and the short grace window right after it.
func in_dash_window() -> bool:
	return _dash_left > 0.0 or _dash_grace_left > 0.0
func get_aim_origin() -> Vector2:
	return global_position
func get_aim_direction() -> Vector2:
	return _aim_direction
func can_be_hurt() -> bool:
	return not downed and not respawning and invulnerable_left <= 0.0 and dash_invulnerable_left <= 0.0

func start_invulnerability(seconds: float) -> void:
	invulnerable_left = maxf(invulnerable_left, seconds)

func grant_shield(charges: int) -> void:
	shield = mini(shield + maxi(charges, 0), 3)
	if _visuals != null:
		_visuals.set_shield(shield)

func try_absorb_hit() -> bool:
	if shield <= 0:
		return false
	shield = maxi(shield - 1, 0)
	if _visuals != null:
		_visuals.set_shield(shield)
	return true

func grant_speed_boost(duration: float) -> void:
	boost_left = maxf(boost_left, duration)

func knockback_from(source_position: Vector2) -> void:
	_respawn.apply_knockback(source_position)
func reset_for_round(spawn_position: Vector2) -> void:
	_respawn.reset_for_round(spawn_position)
func begin_respawn() -> void:
	_respawn.begin_respawn()
func set_downed() -> void:
	_respawn.set_downed()
func revive_at(spawn_position: Vector2, invulnerability: float) -> void:
	_respawn.revive_at(spawn_position, invulnerability)
func drop_held_ball() -> void:
	_respawn.drop_held_ball()
func cheer() -> void:
	if _visuals != null:
		_visuals.on_cheer()
func bounce_from_stomp() -> void:
	_respawn.bounce_from_stomp()
func debug_circles() -> Array[Dictionary]:
	return _ball_play.debug_circles()

func _physics_process(delta: float) -> void:
	if tune == null or grid == null or downed or respawning or frozen:
		if _ball_play != null:
			_ball_play.cancel_aim()
			_ball_play.refresh_indicator()
		return
	_blink_delta = delta
	_prev_position = global_position
	_tick_timers(delta)
	var on_floor_start := _on_floor
	if _on_floor:
		_coyote_left = tune.coyote_time
		_air_jumps_left = tune.air_jumps
		_dashes_left = tune.max_air_dashes
	else:
		_coyote_left = maxf(0.0, _coyote_left - delta)
	if intent.jump_pressed:
		_jump_buffer_left = tune.jump_buffer_time
	else:
		_jump_buffer_left = maxf(0.0, _jump_buffer_left - delta)
	# Aim + hold/throw/grab inputs come first: they decide whether movement
	# keys are free this tick and in which direction a dash or throw goes.
	_ball_play.begin_tick(delta)
	_update_facing()

	if _dash_left > 0.0 and _try_dash_jump_cancel():
		pass
	elif _dash_left > 0.0:
		_dash_left = maxf(0.0, _dash_left - delta)
		velocity = _dash_dir * tune.dash_speed
		if _dash_left <= 0.0:
			_dash_grace_left = tune.dash_catch_grace
			velocity = _dash_dir * tune.dash_speed * tune.dash_end_retain
	else:
		_apply_horizontal_movement(delta, on_floor_start)
		_apply_gravity(delta)
		# In the two-button setup, DASH while holding aims instead of dashing.
		var throw_blocked := _holding and intent.dash_is_throw
		if not throw_blocked and _try_start_dash():
			pass
		else:
			_try_jump()
		_apply_jump_cut()

	var clinging := _can_wall_cling()
	if clinging and _dash_left <= 0.0:
		velocity.y = minf(velocity.y, tune.wall_slide_speed)

	var fall_speed_before := velocity.y
	var had_velocity := velocity
	var before_move := global_position
	# Spikes are solid from the side; landing on top still hurts (ThreatSweep).
	var result := TileMover.move(grid, global_position, half_extents(), velocity, delta, true)
	global_position = result.position
	if grid != null and SegmentMath.wrap_jumped(before_move, global_position, grid.size(), grid.wrap_x, grid.wrap_y):
		WrapSnap.reset(self)
	velocity = result.velocity
	_on_floor = result.hit_y > 0
	if result.hit_x != 0:
		_wall_dir = result.hit_x
		if _dash_left > 0.0:
			_end_dash()
	else:
		_wall_dir = 0
	if _dash_left > 0.0 and result.hit_y != 0:
		_end_dash()
	if result.hit_y < 0 and _dash_left <= 0.0 and had_velocity.y < -50.0:
		_apply_corner_correction(had_velocity.y)
	_respawn.handle_floor_contact(on_floor_start, fall_speed_before, result)
	_ball_play.end_tick()
	_refresh_visuals(clinging)

func _tick_timers(delta: float) -> void:
	_dash_cd_left = maxf(0.0, _dash_cd_left - delta)
	_dash_grace_left = maxf(0.0, _dash_grace_left - delta)
	_air_cancel_left = maxf(0.0, _air_cancel_left - delta)
	_wall_stick_left = maxf(0.0, _wall_stick_left - delta)
	invulnerable_left = maxf(0.0, invulnerable_left - delta)
	dash_invulnerable_left = maxf(0.0, dash_invulnerable_left - delta)
	boost_left = maxf(0.0, boost_left - delta)

## Movement keys while aiming on keyboard steer the aim instead of moving.
func _move_input_x() -> float:
	if _ball_play != null and _ball_play.move_locked:
		return 0.0
	return intent.move_x

func _move_input_y() -> float:
	if _ball_play != null and _ball_play.move_locked:
		return 0.0
	return intent.move_y

func _update_facing() -> void:
	if _ball_play != null and _ball_play.move_locked:
		if absf(_aim_direction.x) > 0.3:
			facing = signf(_aim_direction.x)
		return
	if absf(intent.move_x) > DIRECTION_DEADZONE:
		facing = signf(intent.move_x)

func _speed_multiplier() -> float:
	var multiplier := tune.boost_speed_multiplier if boost_left > 0.0 else 1.0
	if _holding:
		multiplier *= tune.hold_speed_multiplier
	return multiplier

func _apply_horizontal_movement(delta: float, on_floor: bool) -> void:
	var input_x := _move_input_x()
	var target_speed := input_x * tune.max_speed * _speed_multiplier()
	if absf(input_x) > DIRECTION_DEADZONE:
		did_move = true
	var has_input := absf(target_speed) > 0.01
	var same_direction := absf(velocity.x) < 0.01 or signf(target_speed) == signf(velocity.x)
	var accelerating := has_input and same_direction
	var rate := 0.0
	if on_floor:
		rate = tune.ground_accel if accelerating else tune.ground_decel
	elif _air_cancel_left > 0.0:
		# Right after a dash-jump cancel: full air control, turn at once.
		rate = tune.air_accel * tune.dash_cancel_accel_scale
	else:
		rate = tune.air_accel if accelerating else tune.air_decel
	velocity.x = move_toward(velocity.x, target_speed, rate * delta)

func _apply_gravity(delta: float) -> void:
	# Gravity applies every tick (floor collision cancels the step on the
	# ground, keeping ledge walks and pad launches honest). DOWN fast-falls.
	var gravity := tune.gravity
	var max_fall := tune.max_fall_speed
	if tune.fast_fall_enabled and not _on_floor and _move_input_y() > 0.5:
		gravity *= tune.fast_fall_gravity_scale
		max_fall = maxf(max_fall, tune.fast_fall_max_speed)
	velocity.y = minf(velocity.y + gravity * delta, max_fall)

func _can_wall_cling() -> bool:
	if not tune.wall_cling_enabled or _on_floor or _wall_dir == 0:
		return false
	if _wall_stick_left > 0.0 or velocity.y < 0.0:
		return false
	return _move_input_x() * float(_wall_dir) > 0.1

func _try_start_dash() -> bool:
	if not intent.dash_pressed or not tune.air_dash_enabled:
		return false
	if _dash_cd_left > 0.0 or _dashes_left <= 0:
		return false
	var direction := _aim_direction
	if direction.length_squared() < 0.01:
		direction = Vector2(facing, 0.0)
	direction = direction.normalized()
	_dash_dir = direction
	_dash_left = tune.dash_time
	_dash_cd_left = tune.dash_cooldown
	_dashes_left -= 1
	_dash_grace_left = 0.0
	dash_invulnerable_left = tune.dash_invulnerability_time
	_jump_cut_available = false
	did_dash = true
	_ball_play.on_dash_started()
	velocity = direction * tune.dash_speed
	if _visuals != null:
		_visuals.on_dash()
		_visuals.on_kick(direction.x, 0.7)
	dashed.emit(slot, global_position, direction)
	return true

func _end_dash() -> void:
	if _dash_left > 0.0:
		_dash_left = 0.0
		_dash_grace_left = tune.dash_catch_grace
		velocity = _dash_dir * tune.dash_speed * tune.dash_end_retain

## Dash-jump cancel: JUMP during a dash ends it, drops dash momentum, jumps
## and grants a moment of full air control (the skill move for turning).
func _try_dash_jump_cancel() -> bool:
	if not tune.dash_jump_cancel_enabled or _jump_buffer_left <= 0.0:
		return false
	if not (_can_wall_cling() or _coyote_left > 0.0 or _air_jumps_left > 0):
		return false
	_dash_left = 0.0
	_dash_grace_left = tune.dash_catch_grace
	_air_cancel_left = tune.dash_cancel_control_time
	velocity = Vector2(_move_input_x() * tune.max_speed * _speed_multiplier(), 0.0)
	_try_jump()
	return true

func _try_jump() -> void:
	if _jump_buffer_left <= 0.0:
		return
	var hold_multiplier := tune.hold_jump_multiplier if _holding else 1.0
	var boost := 1.0 + (tune.boost_jump_bonus if boost_left > 0.0 else 0.0)
	if _can_wall_cling():
		velocity.x = -float(_wall_dir) * tune.wall_jump_push
		velocity.y = tune.wall_jump_velocity * hold_multiplier * boost
		facing = -float(_wall_dir)
		_wall_dir = 0
		_wall_stick_left = tune.wall_stick_time
		_jump_buffer_left = 0.0
		_coyote_left = 0.0
		_jump_cut_available = true
		_air_jumps_left = tune.air_jumps
		_dashes_left = tune.max_air_dashes
		_finish_jump(&"wall", true)
		return
	if _coyote_left > 0.0:
		velocity.y = tune.jump_velocity * hold_multiplier * boost
		_jump_buffer_left = 0.0
		_coyote_left = 0.0
		_jump_cut_available = true
		_finish_jump(&"jump")
		return
	if _air_jumps_left > 0:
		_air_jumps_left -= 1
		velocity.y = tune.air_jump_velocity * hold_multiplier * boost
		_jump_buffer_left = 0.0
		_jump_cut_available = true
		did_double_jump = true
		_finish_jump(&"air")


func _finish_jump(kind: StringName, wall: bool = false) -> void:
	did_jump = true
	if wall:
		did_wall_jump = true
	if _visuals != null:
		_visuals.on_jump()
	jumped.emit(slot, global_position, kind)

func _apply_jump_cut() -> void:
	if velocity.y >= 0.0:
		_jump_cut_available = false
	elif _jump_cut_available and not intent.jump_held:
		velocity.y *= tune.jump_cut_multiplier
		_jump_cut_available = false

func _apply_corner_correction(up_velocity: float) -> void:
	var preferred := facing
	var input_x := _move_input_x()
	if absf(input_x) > DIRECTION_DEADZONE:
		preferred = signf(input_x)
	var nudge := TileMover.corner_nudge(grid, global_position, half_extents(), tune.corner_correction, preferred, 2.0)
	if nudge == Vector2.ZERO:
		return
	global_position = grid.wrap_point(global_position + nudge)
	velocity.y = up_velocity
	_on_floor = false
	_jump_cut_available = false

func _refresh_visuals(clinging: bool) -> void:
	if _visuals == null:
		return
	_visuals.set_boosted(boost_left > 0.0)
	_visuals.set_invulnerable(invulnerable_left > 0.0 or dash_invulnerable_left > 0.0, _blink_delta)
	_visuals.set_motion_state(velocity, _on_floor, _holding, facing, clinging, _dash_left > 0.0)
	var size := grid.size()
	_visuals.set_wrap_ghosts(global_position, size, grid.wrap_x, grid.wrap_y, PlayerAnim.Frame.IDLE, Vector2.ONE)
	_visuals.update_shadow_from_grid(grid, global_position, half_extents().y)
	_ball_play.refresh_indicator()
