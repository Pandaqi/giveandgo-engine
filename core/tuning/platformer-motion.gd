class_name PlatformerMotion
extends RefCounted
## Shared platformer movement rules for every dimension. The same PlayerTune
## numbers that drive the 2D players (Kickback!) drive 3D fighters (Boomerang)
## through this class, so run, jump, double jump, coyote time, jump buffer,
## jump cut, wall cling, wall jump, air dash, dash-jump cancel, fast fall and
## corner correction feel the same everywhere.
##
## The state is split into a planar `horizontal` velocity (2D: x only, 3D:
## ground x/z) and a vertical `rise` speed (positive = up). `unit_scale`
## converts tune pixels into world units: 1.0 for 2D pixel games, 1/48 for 3D
## metres. Seconds never scale.
##
## Order of a tick (same as the 2D Player):
##   motion.begin_tick(delta, on_floor, jump_pressed)   # timers, coyote, buffer
##   motion.move_input = ...; motion.dash_pressed = ... # set the inputs
##   motion.step(delta)                                 # physics before a move
##   ... move the body, then feed collisions back:
##   motion.wall_normal = ...; motion.horizontal = ...; motion.rise = ...
##   motion.end_dash()                                  # dash hit a wall/floor

var tune: PlayerTune
var unit_scale: float = 1.0

## Planar velocity (x, z). 2D games keep z at zero.
var horizontal: Vector2 = Vector2.ZERO
## Vertical speed; positive is up. 2D velocity.y is -rise.
var rise: float = 0.0

## Surface state from the last collision pass.
var grounded: bool = false
## Unit normal of the wall last touched, pointing away from the wall (zero =
## no wall). 2D: (-wall_dir, 0). 3D: planar side normal.
var wall_normal: Vector2 = Vector2.ZERO

# Inputs for the next step() call.
var move_input: Vector2 = Vector2.ZERO
var fast_fall: bool = false
var jump_held: bool = false
var dash_pressed: bool = false
## True when the dash button means throw this tick (two-button setups).
var dash_blocked: bool = false
## Planar and vertical parts of the dash direction. 2D sets vertical to
## -aim.y so diagonal dashes work; 3D dashes are always horizontal.
var dash_aim: Vector2 = Vector2.RIGHT
var dash_aim_rise: float = 0.0
var holding: bool = false
var boosted: bool = false

# Timers and counters.
var dash_cd_left: float = 0.0
var dash_grace_left: float = 0.0
var air_cancel_left: float = 0.0
var wall_stick_left: float = 0.0
var coyote_left: float = 0.0
var jump_buffer_left: float = 0.0
var jump_cut_available: bool = false
var air_jumps_left: int = 0
var dashes_left: int = 0
var dash_left: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var dash_rise_dir: float = 0.0
var clinging: bool = false

# Outputs of the last step() call (reset at the start of every step).
var jumped_kind: StringName = &""
var started_dash: bool = false
var started_dash_dir: Vector2 = Vector2.ZERO
var started_dash_rise: float = 0.0
var dash_just_ended: bool = false


func _init(motion_tune: PlayerTune = null, motion_scale: float = 1.0) -> void:
	tune = motion_tune
	unit_scale = motion_scale
	reset()


## Converts a tuned pixel value (speed, acceleration, length) to world units.
func scaled(value: float) -> float:
	return value * unit_scale


## Clears every timer, velocity and counter and refills jumps and dashes.
func reset() -> void:
	horizontal = Vector2.ZERO
	rise = 0.0
	grounded = false
	wall_normal = Vector2.ZERO
	coyote_left = 0.0
	jump_buffer_left = 0.0
	jump_cut_available = false
	dash_left = 0.0
	dash_cd_left = 0.0
	dash_grace_left = 0.0
	air_cancel_left = 0.0
	wall_stick_left = 0.0
	dash_rise_dir = 0.0
	clinging = false
	jumped_kind = &""
	started_dash = false
	started_dash_dir = Vector2.ZERO
	started_dash_rise = 0.0
	dash_just_ended = false
	air_jumps_left = tune.air_jumps if tune != null else 0
	dashes_left = tune.max_air_dashes if tune != null else 0


## True during a dash and the short grace window right after it.
func in_dash_window() -> bool:
	return dash_left > 0.0 or dash_grace_left > 0.0


## True while a dash is active.
func in_dash() -> bool:
	return dash_left > 0.0


## True when the body is pushing into a wall and may cling / wall jump now.
func can_wall_cling() -> bool:
	if tune == null or not tune.wall_cling_enabled or grounded:
		return false
	if wall_normal.length_squared() < 0.0001 or wall_stick_left > 0.0 or rise > 0.0:
		return false
	return move_input.dot(wall_normal) < -0.1


## Start of a tick: ticks timers, refreshes coyote time on the ground, counts
## the jump buffer and keeps air jumps / dashes topped up on the ground.
func begin_tick(delta: float, on_floor: bool, jump_pressed: bool) -> void:
	grounded = on_floor
	dash_cd_left = maxf(0.0, dash_cd_left - delta)
	dash_grace_left = maxf(0.0, dash_grace_left - delta)
	air_cancel_left = maxf(0.0, air_cancel_left - delta)
	wall_stick_left = maxf(0.0, wall_stick_left - delta)
	if tune == null:
		return
	if on_floor:
		coyote_left = tune.coyote_time
		air_jumps_left = tune.air_jumps
		dashes_left = tune.max_air_dashes
	else:
		coyote_left = maxf(0.0, coyote_left - delta)
	if jump_pressed:
		jump_buffer_left = tune.jump_buffer_time
	else:
		jump_buffer_left = maxf(0.0, jump_buffer_left - delta)


## Advances the movement rules for `delta` seconds before the body moves.
## Reads the input fields; sets `jumped_kind`, `started_dash`, `clinging`
## and the new `horizontal` / `rise` velocities.
func step(delta: float) -> void:
	jumped_kind = &""
	started_dash = false
	started_dash_dir = Vector2.ZERO
	started_dash_rise = 0.0
	dash_just_ended = false
	clinging = false
	if tune == null:
		return
	if dash_left > 0.0 and _try_dash_jump_cancel():
		pass
	elif dash_left > 0.0:
		dash_left = maxf(0.0, dash_left - delta)
		horizontal = dash_dir * scaled(tune.dash_speed)
		rise = dash_rise_dir * scaled(tune.dash_speed)
		if dash_left <= 0.0:
			dash_just_ended = true
			dash_grace_left = tune.dash_catch_grace
			horizontal = dash_dir * scaled(tune.dash_speed) * tune.dash_end_retain
			rise = dash_rise_dir * scaled(tune.dash_speed) * tune.dash_end_retain
	else:
		_apply_horizontal_movement(delta)
		_apply_gravity(delta)
		if dash_blocked or not _try_start_dash():
			_try_jump()
		_apply_jump_cut()
	clinging = can_wall_cling()
	if clinging and dash_left <= 0.0:
		rise = maxf(rise, -scaled(tune.wall_slide_speed))


## Ends an active dash early (wall, floor or ceiling hit): keeps a share of
## the dash momentum and opens the post-dash catch grace window.
func end_dash() -> void:
	if dash_left > 0.0:
		dash_left = 0.0
		dash_grace_left = tune.dash_catch_grace
		var keep := scaled(tune.dash_speed) * tune.dash_end_retain
		horizontal = dash_dir * keep
		rise = dash_rise_dir * keep


## Cancels a dash without the momentum keep (respawn, stun, knockback).
func cancel_dash() -> void:
	dash_left = 0.0
	dash_grace_left = 0.0
	dash_rise_dir = 0.0


## Sets both velocity parts in one call (knockback, pads, knock-outs).
func set_velocity(planar: Vector2, vertical: float) -> void:
	horizontal = planar
	rise = vertical


## Wall jump pushes away along `wall_normal`; the caller clears the wall
## contact it was holding so the same wall cannot be jumped twice at once.
func clear_wall() -> void:
	wall_normal = Vector2.ZERO


## Multiplier on run speed from the speed boost and from carrying a ball.
func speed_multiplier() -> float:
	var multiplier := tune.boost_speed_multiplier if boosted else 1.0
	if holding:
		multiplier *= tune.hold_speed_multiplier
	return multiplier


func _apply_horizontal_movement(delta: float) -> void:
	var target := move_input * scaled(tune.max_speed) * speed_multiplier()
	var has_input := target.length_squared() > 0.0001
	var same_direction := horizontal.length() < 0.01 or horizontal.normalized().dot(target.normalized()) > 0.0
	var accelerating := has_input and same_direction
	var rate := 0.0
	if grounded:
		rate = tune.ground_accel if accelerating else tune.ground_decel
	elif air_cancel_left > 0.0:
		# Right after a dash-jump cancel: full air control, turn at once.
		rate = tune.air_accel * tune.dash_cancel_accel_scale
	else:
		rate = tune.air_accel if accelerating else tune.air_decel
	horizontal = horizontal.move_toward(target, scaled(rate) * delta)


func _apply_gravity(delta: float) -> void:
	# Gravity applies every tick (floor collision cancels the step on the
	# ground, keeping ledge walks and pad launches honest). Fast fall drops.
	var gravity := scaled(tune.gravity)
	var max_fall := scaled(tune.max_fall_speed)
	if tune.fast_fall_enabled and not grounded and fast_fall:
		gravity *= tune.fast_fall_gravity_scale
		max_fall = maxf(max_fall, scaled(tune.fast_fall_max_speed))
	rise = maxf(rise - gravity * delta, -max_fall)


func _try_start_dash() -> bool:
	if not dash_pressed or not tune.air_dash_enabled:
		return false
	if dash_cd_left > 0.0 or dashes_left <= 0:
		return false
	var planar := dash_aim
	var vertical := clampf(dash_aim_rise, -1.0, 1.0)
	var length := sqrt(planar.length_squared() + vertical * vertical)
	if length < 0.01:
		planar = Vector2.RIGHT
		vertical = 0.0
		length = 1.0
	dash_dir = planar / length
	dash_rise_dir = vertical / length
	dash_left = tune.dash_time
	dash_cd_left = tune.dash_cooldown
	dashes_left -= 1
	dash_grace_left = 0.0
	jump_cut_available = false
	started_dash = true
	started_dash_dir = dash_dir
	started_dash_rise = dash_rise_dir
	horizontal = dash_dir * scaled(tune.dash_speed)
	rise = dash_rise_dir * scaled(tune.dash_speed)
	return true


## Dash-jump cancel: JUMP during a dash ends it and grants full air control.
func _try_dash_jump_cancel() -> bool:
	if not tune.dash_jump_cancel_enabled or jump_buffer_left <= 0.0:
		return false
	if not (can_wall_cling() or coyote_left > 0.0 or air_jumps_left > 0):
		return false
	dash_left = 0.0
	dash_grace_left = tune.dash_catch_grace
	air_cancel_left = tune.dash_cancel_control_time
	horizontal = move_input * scaled(tune.max_speed) * speed_multiplier()
	rise = 0.0
	_try_jump()
	return true


func _try_jump() -> void:
	if jump_buffer_left <= 0.0:
		return
	var hold_multiplier := tune.hold_jump_multiplier if holding else 1.0
	var boost := 1.0 + (tune.boost_jump_bonus if boosted else 0.0)
	if can_wall_cling():
		horizontal = wall_normal * scaled(tune.wall_jump_push)
		rise = scaled(-tune.wall_jump_velocity) * hold_multiplier * boost
		wall_stick_left = tune.wall_stick_time
		jump_buffer_left = 0.0
		coyote_left = 0.0
		jump_cut_available = true
		air_jumps_left = tune.air_jumps
		dashes_left = tune.max_air_dashes
		jumped_kind = &"wall"
		return
	if coyote_left > 0.0:
		rise = scaled(-tune.jump_velocity) * hold_multiplier * boost
		jump_buffer_left = 0.0
		coyote_left = 0.0
		jump_cut_available = true
		jumped_kind = &"jump"
		return
	if air_jumps_left > 0:
		air_jumps_left -= 1
		rise = scaled(-tune.air_jump_velocity) * hold_multiplier * boost
		jump_buffer_left = 0.0
		jump_cut_available = true
		jumped_kind = &"air"


func _apply_jump_cut() -> void:
	if rise <= 0.0:
		jump_cut_available = false
	elif jump_cut_available and not jump_held:
		rise *= tune.jump_cut_multiplier
		jump_cut_available = false
