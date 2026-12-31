class_name Player
extends Node2D
## A player character: platforming, kicks, dash-catch, held balls and throws.
## The movement rules (run, jump, coyote time, wall jump, dash, ...) live in
## the shared dimension-agnostic PlatformerMotion; this node feeds it inputs,
## moves the body through the tile grid and owns visuals, balls and signals.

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
## Costume sheet override (see PlayerVisuals.set_costume); empty = standard.
var costume_id: StringName = &""
## Aim-helper strength for this player (0 = none, 1 = full), set by the stage.
var aim_assist: float = 0.0
## Target points the aim helper may pull toward, refreshed by the stage.
var aim_targets: Array[Vector2] = []
var invulnerable_left: float = 0.0
var dash_invulnerable_left: float = 0.0
## Shared movement state; `velocity` mirrors it as (horizontal.x, -rise).
var motion: PlatformerMotion = PlatformerMotion.new()
var velocity: Vector2:
	get:
		return Vector2(motion.horizontal.x, -motion.rise)
	set(value):
		motion.horizontal = Vector2(value.x, 0.0)
		motion.rise = -value.y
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
var _aim_direction: Vector2 = Vector2.RIGHT
var _blink_delta: float = 0.0
var _prev_position: Vector2 = Vector2.ZERO

func setup(player_slot: int, player_tune: PlayerTune, ball_physics_tune: BallTune) -> void:
	slot = player_slot
	tune = player_tune
	ball_tune = ball_physics_tune
	motion.tune = player_tune
	if not is_in_group(GROUP):
		add_to_group(GROUP)
	z_index = 3
	_visuals = PlayerVisuals.new()
	_visuals.set_color(color_for_display())
	_visuals.set_character(character)
	_visuals.set_costume(costume_id)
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
	motion.tune = player_tune
	if tune == null:
		return
	place_hold_anchors(_aim_direction, tune.hold_aim_shift)
	if _visuals != null:
		_visuals.set_body_size(tune.body_size)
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

## Applies the picked character row, tint colour and optional costume sheet.
func apply_skin(character_index: int, color: Color, costume: StringName = &"") -> void:
	character = character_index
	skin_color = color
	costume_id = costume
	if _visuals != null:
		_visuals.set_character(character)
		_visuals.set_color(color_for_display())
		_visuals.set_costume(costume_id)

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
	return motion.in_dash_window()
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
	# Shared platformer rules: timers, coyote time, jump buffer.
	motion.begin_tick(delta, _on_floor, intent.jump_pressed)
	# Aim + hold/throw/grab inputs come first: they decide whether movement
	# keys are free this tick and in which direction a dash or throw goes.
	_ball_play.begin_tick(delta)
	_update_facing()
	_feed_motion_inputs()
	motion.step(delta)
	_emit_motion_events()
	var clinging := motion.clinging
	var had_rise := motion.rise
	var before_move := global_position
	# Spikes are solid from the side; landing on top still hurts (ThreatSweep).
	var result := TileMover.move(grid, global_position, half_extents(), velocity, delta, true)
	global_position = result.position
	if grid != null and SegmentMath.wrap_jumped(before_move, global_position, grid.size(), grid.wrap_x, grid.wrap_y):
		WrapSnap.reset(self)
	_on_floor = result.hit_y > 0
	if result.hit_x != 0:
		_wall_dir = result.hit_x
	else:
		_wall_dir = 0
	motion.wall_normal = Vector2(-float(_wall_dir), 0.0)
	# Feed the collision-resolved velocity back into the shared motion.
	motion.horizontal = Vector2(result.velocity.x, 0.0)
	motion.rise = -result.velocity.y
	if motion.in_dash() and result.hit_x != 0:
		motion.end_dash()
	if motion.in_dash() and result.hit_y != 0:
		motion.end_dash()
	if result.hit_y < 0 and not motion.in_dash() and had_rise > motion.scaled(50.0):
		_apply_corner_correction(had_rise)
		_on_floor = false
	_respawn.handle_floor_contact(on_floor_start, -had_rise, result)
	_ball_play.end_tick()
	_refresh_visuals(clinging)

## Hands this tick's intent to the shared PlatformerMotion.
func _feed_motion_inputs() -> void:
	motion.boosted = boost_left > 0.0
	motion.holding = _holding
	motion.move_input = Vector2(_move_input_x(), 0.0)
	motion.fast_fall = _move_input_y() > 0.5
	motion.jump_held = intent.jump_held
	motion.dash_pressed = intent.dash_pressed
	motion.dash_blocked = _holding and intent.dash_is_throw
	# The dash follows the 2D aim, including its vertical part.
	var aim_dir := _aim_direction if _aim_direction.length_squared() > 0.01 else Vector2(facing, 0.0)
	motion.dash_aim = Vector2(aim_dir.x, 0.0)
	motion.dash_aim_rise = -aim_dir.y

## Turns the motion's step results into the player's signals and flags.
func _emit_motion_events() -> void:
	if motion.started_dash:
		did_dash = true
		dash_invulnerable_left = tune.dash_invulnerability_time
		_ball_play.on_dash_started()
		if _visuals != null:
			_visuals.on_dash()
			_visuals.on_kick(motion.started_dash_dir.x, 0.7)
		dashed.emit(slot, global_position, Vector2(motion.started_dash_dir.x, -motion.started_dash_rise))
	if motion.jumped_kind == &"wall":
		if absf(motion.wall_normal.x) > 0.01:
			facing = signf(motion.wall_normal.x)
		motion.clear_wall()
		_wall_dir = 0
	if motion.jumped_kind != &"":
		if motion.jumped_kind == &"air":
			did_double_jump = true
		_finish_jump(motion.jumped_kind, motion.jumped_kind == &"wall")

func _tick_timers(delta: float) -> void:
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

func _finish_jump(kind: StringName, wall: bool = false) -> void:
	did_jump = true
	if wall:
		did_wall_jump = true
	if _visuals != null:
		_visuals.on_jump()
	jumped.emit(slot, global_position, kind)

func _apply_corner_correction(up_rise: float) -> void:
	var preferred := facing
	var input_x := _move_input_x()
	if absf(input_x) > DIRECTION_DEADZONE:
		preferred = signf(input_x)
	var nudge := TileMover.corner_nudge(grid, global_position, half_extents(), tune.corner_correction, preferred, 2.0)
	if nudge == Vector2.ZERO:
		return
	global_position = grid.wrap_point(global_position + nudge)
	motion.rise = up_rise
	motion.jump_cut_available = false
	_on_floor = false

func _refresh_visuals(clinging: bool) -> void:
	if _visuals == null:
		return
	_visuals.set_boosted(boost_left > 0.0)
	_visuals.set_invulnerable(invulnerable_left > 0.0 or dash_invulnerable_left > 0.0, _blink_delta)
	_visuals.set_motion_state(velocity, _on_floor, _holding, facing, clinging, motion.in_dash())
	var size := grid.size()
	_visuals.set_wrap_ghosts(global_position, size, grid.wrap_x, grid.wrap_y, PlayerAnim.Frame.IDLE, Vector2.ONE)
	_visuals.update_shadow_from_grid(grid, global_position, half_extents().y)
	_ball_play.refresh_indicator()
