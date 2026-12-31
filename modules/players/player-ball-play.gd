class_name PlayerBallPlay
extends RefCounted
## Ball interaction for one player: 360 degree aiming, hold-to-aim /
## release-to-throw, swept dash-catch (with a short grace window after the
## dash ends), the GRAB button and the automatic body kick. A player can hold
## up to PlayerTune.max_held_balls balls: the newest sits in front and is
## thrown next, older balls stack behind. Split out of Player to keep both
## files small; reads the player's tune, intent and visuals.

const KICK_SLOP := 0.5

var player: Player
## Current unit aim direction (also used for dashes).
var aim_direction: Vector2 = Vector2.RIGHT
## True while the throw button is held with a ball: aiming mode.
var aiming: bool = false
## True when movement keys currently steer the aim instead of moving.
var move_locked: bool = false
## Settings screen: press throw once to aim, press again to throw (no hold).
var toggle_aim_enabled: bool = false
var _toggled_aim: bool = false
## Set by a dash that started empty-handed: the still-held DASH button in the
## two-button setup must be released before it can aim/throw (no insta-throw
## right after a dash-catch).
var _throw_needs_release: bool = false
## Smoothed raw aim before aim assist (keyboard 8-way keys sweep through angles).
var _raw_aim: Vector2 = Vector2.RIGHT
## Skill-tempo timers: perfect catch and pass reception throw boosts.
var _tempo: PlayerTempo = PlayerTempo.new()
## Buffered GRAB press: retried while it is live, so a ball arriving right
## after the press is still caught.
var _grab_buffer_left: float = 0.0
## Buffered THROW press (separate throw button): a catch landing while it is
## live throws at once.
var _throw_buffer_left: float = 0.0


func _init(owner_player: Player) -> void:
	player = owner_player


## Runs before the player moves: resolves the aim, enters/leaves aim mode,
## throws on release and grabs on a GRAB press. `delta` drives the keyboard
## aim smoothing (0 = no smoothing step, e.g. in tests).
func begin_tick(delta: float = 0.0) -> void:
	var tune := player.tune
	if tune == null or player.ball_tune == null:
		return
	var intent := player.intent
	_prune_held()
	_tempo.tick(delta)
	_grab_buffer_left = maxf(0.0, _grab_buffer_left - delta)
	_throw_buffer_left = maxf(0.0, _throw_buffer_left - delta)
	# 360 degree aim: pointer (mouse), right stick (gamepad), 8-way movement
	# keys, or the last aim direction when there is no aim input at all.
	var stick_active := intent.has_aim_stick and intent.stick_vector().length() >= AimMath.STICK_DEADZONE
	var keyboard_aim := not intent.pointer_aim and not intent.has_aim_stick
	if keyboard_aim and player._holding and tune.key_aim_turn_rate > 0.0 and delta > 0.0:
		# Keyboard keys sweep the aim through the angles between the 8
		# directions: release at the right moment to aim in between them.
		var key := AimMath.key_axis(intent.move_vector())
		if key != Vector2.ZERO:
			var from := _raw_aim if _raw_aim.length_squared() > 0.001 else player._aim_direction
			_raw_aim = AimMath.smooth_toward(from, key, deg_to_rad(tune.key_aim_turn_rate) * delta)
		else:
			_raw_aim = player._aim_direction
		aim_direction = _raw_aim
	else:
		aim_direction = AimMath.resolve(
			intent.move_vector(), intent.stick_vector(), intent.has_aim_stick,
			intent.pointer_aim, intent.pointer_vector, player._aim_direction
		)
		_raw_aim = aim_direction
	if player._holding:
		aim_direction = assisted(aim_direction, false)
	player._aim_direction = aim_direction
	# GRAB button (3- and 4-button setups): pick up a free ball in reach. It
	# also works while holding, adding another ball to the stack. A press that
	# found nothing is buffered for `throw_buffer_time` and retried each tick.
	if intent.grab_pressed:
		if not _try_grab(tune):
			_grab_buffer_left = tune.throw_buffer_time
	elif not player._holding and _grab_buffer_left > 0.0:
		if _try_grab(tune):
			_grab_buffer_left = 0.0
	if not player._holding:
		var empty_press := intent.dash_pressed if intent.dash_is_throw else intent.throw_pressed
		if empty_press:
			_recall_out_boomerangs()
		# Buffer a separate THROW press made just before the catch lands.
		if intent.throw_pressed and not intent.dash_is_throw and tune.throw_buffer_time > 0.0:
			_throw_buffer_left = tune.throw_buffer_time
		aiming = false
		move_locked = false
		_toggled_aim = false
		player.place_hold_anchors(aim_direction, tune.hold_aim_shift)
		return
	# Hold the throw button to aim; releasing it throws. In the two-button
	# setup DASH is the throw button.
	var press := intent.throw_pressed
	var held_now := intent.throw_held
	var released := intent.throw_released or not intent.throw_held
	if intent.dash_is_throw:
		press = intent.dash_pressed
		held_now = intent.dash_held
		released = not intent.dash_held
		if _throw_needs_release:
			# The DASH button was pressed before (or during) an empty-handed
			# dash: the ball caught by it does not aim or throw until the
			# button is let go and pressed again.
			if not held_now:
				_throw_needs_release = false
			press = false
			held_now = false
			released = false
	if toggle_aim_enabled:
		if not aiming and press:
			aiming = true
			_toggled_aim = true
		elif aiming and _toggled_aim and press:
			aiming = false
			_toggled_aim = false
			throw_held()
		elif aiming and not _toggled_aim and released:
			aiming = false
			throw_held()
	elif not aiming and (press or held_now):
		aiming = true
	elif aiming and released:
		aiming = false
		throw_held()
	# Movement keys steer the aim only while aiming in keyboard-only setups;
	# with a mouse or a right stick the player keeps moving while aiming, and
	# carrying a ball never roots the player.
	move_locked = aiming and player._holding and not intent.pointer_aim and not stick_active
	var shift := tune.hold_aim_shift + (tune.aim_hold_shift if aiming else 0.0)
	player.place_hold_anchors(aim_direction, shift)
	if aiming and player._holding:
		player.did_aim = true


## Empty-hand THROW press: any of this player's free balls that can return
## (boomerang behavior) starts homing now.
func _recall_out_boomerangs() -> void:
	for ball in player.balls:
		if ball != null and ball.is_free() and ball.return_owner == player and ball.behavior != null:
			ball.behavior.recall(ball)


## Runs after the player moved: carries the held balls, catches with the dash
## window (even while holding) or kicks a ball with the body.
func end_tick() -> void:
	if player.ball_tune == null:
		return
	var tune := player.tune
	if player._holding:
		_carry_held()
	if player.in_dash_window():
		_try_dash_catch(tune)
	else:
		_body_kick(tune)


## STOPS aiming (player downed, frozen or removed).
func cancel_aim() -> void:
	aiming = false
	move_locked = false
	_toggled_aim = false
	_throw_needs_release = false
	_tempo.reset()
	_grab_buffer_left = 0.0
	_throw_buffer_left = 0.0


## Called when a dash starts. If the dash began empty-handed, releasing the
## DASH button will not throw a ball caught during the dash; the player must
## release first and press again. A dash begun while holding a ball keeps
## normal aim.
func on_dash_started() -> void:
	_throw_needs_release = not player._holding


## Applies the aim helper to `direction`: a gentle pull while aiming, a
## tighter snap on release. Returns `direction` unchanged when the helper is
## off, switched off in tuning or there are no targets.
func assisted(direction: Vector2, release: bool) -> Vector2:
	var tune := player.tune
	if player.aim_assist <= 0.0 or tune == null or not tune.aim_assist_enabled or player.aim_targets.is_empty():
		return direction
	var grid := player.grid
	var size := grid.size() if grid != null else Vector2.ZERO
	var wrap_x := grid != null and grid.wrap_x
	var wrap_y := grid != null and grid.wrap_y
	if release:
		return AimAssist.release_adjust(player.global_position, direction, player.aim_targets, player.aim_assist, tune, size, wrap_x, wrap_y)
	return AimAssist.adjust(player.global_position, direction, player.aim_targets, player.aim_assist, tune, size, wrap_x, wrap_y)


## Updates the big pixel aim arrow: shown while aiming, starting just past the
## held ball and clamped to the first wall.
func refresh_indicator() -> void:
	var indicator := player._aim_indicator
	if indicator == null:
		return
	if not aiming or not player._holding or player.tune == null or player.grid == null:
		indicator.set_aim(false, Vector2.RIGHT, 0.0, 0.0, 1.0, Color.WHITE)
		return
	var tune := player.tune
	var dir := player._aim_direction
	var held := player.get_held_ball()
	var ball_radius := held.radius() if held != null else (player.ball_tune.radius if player.ball_tune != null else 12.0)
	var hold_dist := dir.dot(tune.hold_offset) + tune.hold_aim_shift + tune.aim_hold_shift
	var start := hold_dist + ball_radius + 6.0
	var origin_world := TileMover.wrap_point(player.grid, player.global_position + dir * (hold_dist + ball_radius + 2.0))
	# Clamp to the first wall, but never shorter than ~2/3 length so the arrow
	# stays big and readable in tight rooms.
	var room := player.grid.ray_distance(origin_world, dir, tune.aim_indicator_length + 40.0) - 10.0
	var length := clampf(room, tune.aim_indicator_length * 0.65, tune.aim_indicator_length)
	indicator.set_aim(true, dir, start, length, tune.aim_indicator_width, player.color_for_display())


## GRAB button (3- and 4-button setups): takes the nearest free ball in reach.
## Uses a short look-ahead so fast balls are caught instead of kicked.
func _try_grab(tune: PlayerTune) -> bool:
	if not player.has_room_for_ball():
		return false
	var lead: float = tune.grab_lead_time
	var best: Ball = null
	var best_distance := INF
	for ball in player.balls:
		if not _is_catchable(ball):
			continue
		var reach: float = tune.body_radius + ball.radius() + tune.grab_slack
		var offset: Vector2 = player.grid.nearest_delta(player.global_position, ball.global_position)
		var distance: float = (offset + ball.velocity * lead).length()
		if distance > reach:
			continue
		if distance < best_distance:
			best = ball
			best_distance = distance
	if best == null:
		return false
	return catch_ball(best)


## One dash catches at most one ball: the nearest free ball the player's
## swept path touched this tick (or touches during the post-dash grace),
## with a short look-ahead so fast same-direction balls are caught too. A
## catch in the final part of the grace window is a perfect catch (arms a
## faster next throw). A fast ball (volley_min_speed or more) is volleyed
## instead: redirected with the player's momentum and left free.
func _try_dash_catch(tune: PlayerTune) -> bool:
	var grid := player.grid
	var lead: float = tune.grab_lead_time
	var move: Vector2 = grid.nearest_delta(player._prev_position, player.global_position)
	var late_grace := player.motion.dash_left <= 0.0 and player.motion.dash_grace_left > 0.0 and tune.dash_catch_grace > 0.0 \
		and player.motion.dash_grace_left <= tune.dash_catch_grace * tune.perfect_catch_fraction
	var can_catch := player.has_room_for_ball()
	var best: Ball = null
	var best_distance := INF
	var volleyed := false
	for ball in player.balls:
		if ball == null or not is_instance_valid(ball) or ball.tune == null or not ball.is_free():
			continue
		var reach: float = tune.body_radius + ball.radius() + tune.catch_slack
		var to_ball: Vector2 = grid.nearest_delta(player._prev_position, ball.global_position) + ball.velocity * lead
		var distance: float = SegmentMath.wrapped_sweep_distance(move, to_ball)
		if distance > reach:
			continue
		if _is_volley(ball, tune):
			if _do_volley(ball, tune, reach):
				volleyed = true
			continue
		if not can_catch or not _is_catchable(ball):
			continue
		if distance < best_distance:
			best = ball
			best_distance = distance
	if best != null:
		if late_grace:
			_tempo.on_perfect_catch(tune)
		return catch_ball(best)
	return volleyed


func _is_catchable(ball: Ball) -> bool:
	if ball == null or not is_instance_valid(ball) or ball.tune == null or not ball.is_free():
		return false
	return ball.can_be_caught_by(player.slot)


## Takes a free ball into this player's hands (grab, dash catch, tests).
func catch_ball(ball: Ball) -> bool:
	if not player.has_room_for_ball():
		return false
	var passer := ball.pass_source_for(player.slot)
	var anchor := player.hold_anchor_for(0)
	if not ball.try_attach(anchor, player.slot):
		return false
	player._held_balls.append(ball)
	_place_held_balls()
	player.sync_holding()
	ball.global_position = TileMover.wrap_point(player.grid, anchor.global_position)
	WrapSnap.reset(ball)
	ball.previous_position = ball.global_position
	player.did_catch = true
	if player._visuals != null:
		player._visuals.on_catch()
	player.caught_ball.emit(player.slot, ball.global_position)
	if passer >= 0:
		on_pass_received()
	# A THROW press buffered just before the catch fires straight away.
	if _throw_buffer_left > 0.0:
		_throw_buffer_left = 0.0
		throw_held()
	return true


## Clean pass received from a teammate: refill the dash and arm the pass
## throw boost (PlayerTune Tempo group).
func on_pass_received() -> void:
	var tune := player.tune
	if tune == null:
		return
	_tempo.on_pass_received(tune)
	player.motion.dash_cd_left = 0.0
	player.motion.dashes_left = maxi(player.motion.dashes_left, tune.max_air_dashes)


## Automatic kick: every free ball whose circle touches the player body (or
## whose swept path did this tick) is bounced away from it.
func _body_kick(tune: PlayerTune) -> void:
	var grid := player.grid
	var move := grid.nearest_delta(player._prev_position, player.global_position)
	for ball in player.balls:
		if ball == null or not is_instance_valid(ball) or ball.tune == null or not ball.is_free():
			continue
		var reach := tune.body_radius + ball.radius()
		var to_ball := grid.nearest_delta(player._prev_position, ball.global_position)
		if SegmentMath.wrapped_sweep_distance(move, to_ball) > reach + KICK_SLOP:
			continue
		var ball_position := ball.global_position
		var ball_speed := ball.velocity.length()
		var bounced := ball.try_body_bounce(
			player.global_position, player.velocity, player.slot, reach,
			tune.body_kick_push, tune.body_kick_restitution, tune.body_kick_cooldown
		)
		if bounced:
			# Airborne volley: a fast ball is redirected harder off the body.
			if _can_volley_speed(ball_speed, tune) and not player.is_on_floor_state():
				_apply_volley_boost(ball, tune)
			player.did_kick = true
			if player._visuals != null:
				player._visuals.on_kick(player.facing, 0.6)
			player.kicked_ball.emit(player.slot, ball_position)


func _can_volley_speed(speed: float, tune: PlayerTune) -> bool:
	return tune.volley_min_speed > 0.0 and speed >= tune.volley_min_speed


## A fast free ball touched while dashing or airborne is a volley, not a
## catch or a plain body kick.
func _is_volley(ball: Ball, tune: PlayerTune) -> bool:
	if not _can_volley_speed(ball.velocity.length(), tune):
		return false
	return player.in_dash_window() or not player.is_on_floor_state()


## Volley: bounce the ball off the body with the player's momentum, then add
## the volley speed boost (clamped to the ball's top speed).
func _do_volley(ball: Ball, tune: PlayerTune, reach: float) -> bool:
	var ball_position := ball.global_position
	var bounced := ball.try_body_bounce(
		player.global_position, player.velocity, player.slot, reach,
		tune.body_kick_push, tune.body_kick_restitution, tune.body_kick_cooldown
	)
	if not bounced:
		return false
	_apply_volley_boost(ball, tune)
	player.did_kick = true
	if player._visuals != null:
		player._visuals.on_kick(player.facing, 0.8)
	player.kicked_ball.emit(player.slot, ball_position)
	return true


func _apply_volley_boost(ball: Ball, tune: PlayerTune) -> void:
	if ball.velocity.length_squared() < 0.01 or tune.volley_boost <= 1.0:
		return
	var boosted := ball.velocity * tune.volley_boost
	if ball.spec != null and ball.tune != null:
		boosted = boosted.limit_length(ball.spec.max_speed(ball.tune))
	ball.velocity = boosted


func _is_held(ball: Ball) -> bool:
	return ball != null and is_instance_valid(ball) and ball.is_held() \
		and player._hold_anchors.has(ball.anchor_node())


## Drops invalid entries (ball freed or re-anchored elsewhere) and keeps the
## stack anchors in order.
func _prune_held() -> void:
	if player._held_balls.is_empty():
		player.sync_holding()
		return
	var kept: Array[Ball] = []
	for ball in player._held_balls:
		if _is_held(ball):
			kept.append(ball)
	var changed := kept.size() != player._held_balls.size()
	player._held_balls.assign(kept)
	if changed:
		_place_held_balls()
	player.sync_holding()


## Carries every held ball on its own hold anchor.
func _carry_held() -> void:
	for index in player._held_balls.size():
		var ball := player._held_balls[index]
		if not _is_held(ball):
			continue
		var anchor := ball.anchor_node()
		var before := ball.global_position
		ball.global_position = TileMover.wrap_point(player.grid, anchor.global_position)
		if ball.wrap_jumped(before, ball.global_position):
			WrapSnap.reset(ball)
		ball.previous_position = ball.global_position


## Re-seats held balls on the anchors matching their stack order.
func _place_held_balls() -> void:
	# The array runs oldest -> newest and the newest ball is thrown next, so
	# the stack is seated in reverse: newest on the front anchor (0), older
	# balls behind it.
	var count := player._held_balls.size()
	for index in count:
		var ball := player._held_balls[index]
		if ball != null and is_instance_valid(ball):
			ball.reanchor(player.hold_anchor_for(count - 1 - index))


func throw_held() -> void:
	var ball := player.get_held_ball()
	if ball == null or not _is_held(ball):
		player.sync_holding()
		return
	var tune := player.tune
	var throw_dir := assisted(player._aim_direction, true)
	var throw_speed := tune.throw_speed * _tempo.throw_speed_scale(tune)
	var base_launch := KickMath.launch_velocity(throw_dir, tune.throw_up_bias, throw_speed, player.velocity, tune.throw_velocity_inherit)
	var launch := ball.launch_velocity(base_launch)
	var anchor := ball.anchor_node()
	var position := TileMover.wrap_point(player.grid, anchor.global_position)
	player._held_balls.pop_back()
	var released := ball.try_release(anchor, launch, player.slot, player.ball_tune.kick_lockout_time, player, player.aim_assist, player.aim_targets)
	player.sync_holding()
	_place_held_balls()
	if released:
		_tempo.consume_throw()
		player.did_throw = true
		if player._visuals != null:
			player._visuals.on_throw()
		player.threw_ball.emit(player.slot, position)


func debug_circles() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if player == null or player.tune == null or player.ball_tune == null:
		return list
	var tune := player.tune
	var body_reach := tune.body_radius + player.ball_tune.radius
	list.append({"pos": player.global_position, "radius": body_reach, "color": Color(1.0, 1.0, 1.0, 0.4), "width": 1.5})
	list.append({"pos": player.global_position, "radius": body_reach + tune.catch_slack, "color": Color(0.35, 0.9, 1.0, 0.6), "width": 2.0})
	return list
