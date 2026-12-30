extends Node
## Demo bot used by tools/dev/capture.gd for tours and devlog clips.
## It plays with the same inputs as a person and only two buttons: it walks,
## jumps and dashes. It kicks by running into the ball (automatic body kick),
## catches by dashing through a free ball, and throws by holding the throw
## button (DASH in the two-button setup) with the 8-way movement keys as aim,
## then releasing it. To reach targets on other tiers it follows a
## route over the arena's 2x2 air graph (tools/dev/bot-nav.gd), which uses the
## same connectivity the arena gates check, wrap passages included.
## With `assist` on it keeps players invulnerable so a tour can show later
## waves; with `cheat` on it teleports a player stuck for 1.2 s to the next
## route waypoint (a jump we know is valid from the arena math). It never
## moves balls or removes monsters.

const BotNav := preload("res://giveandgo-engine/tools/dev/bot-nav.gd")
const THROW_RANGE := 270.0
const THROW_MAX_DY := 130.0
const CATCH_SLACK := 3.0
const FLEE_DISTANCE := 96.0
const DASH_FLEE_DISTANCE := 74.0

var stage: GameStage
var goal_provider: Callable = Callable()
var assist := false
var cheat := false
var _rng := RandomNumberGenerator.new()
var _jump_cd := 0.0
var _dash_cd := 0.0
var _hold_jump := 0.0
## Bot throw: aim keys to keep while the throw button is held, and for how long.
var _throw_hold := 0.0
## How long the bot keeps the throw button held (aim mode) before releasing.
var throw_hold_time := 0.1
## Human-like timing: randomized aim delay, hold time and the gap before the
## throw button is pressed again after a release, plus keeping DASH held
## through a dash-catch. The latch in PlayerBallPlay makes the release after
## that catch harmless, so a bot that holds through the catch must still press
## the button again to aim and throw. Turn off for frame-exact scripted runs.
var humanize := true
var _throw_aim := Vector2.ZERO
var _button_gap: Dictionary = {}
var _aim_delay: Dictionary = {}
var _aim_armed: Dictionary = {}
var _dash_hold: Dictionary = {}
var _intents: Dictionary = {}
var _stuck: Dictionary = {}
var _detour_left: Dictionary = {}
var _detour_dir: Dictionary = {}
var _air_jumped: Dictionary = {}
var _route: Dictionary = {}
var _route_time: Dictionary = {}
var _route_key: Dictionary = {}
var _last_pos: Dictionary = {}


func _ready() -> void:
	process_physics_priority = -20
	_rng.seed = 20251226


func _physics_process(delta: float) -> void:
	if stage == null:
		return
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_hold_jump = maxf(0.0, _hold_jump - delta)
	_throw_hold = maxf(0.0, _throw_hold - delta)
	var goals := _goals()
	for slot: int in stage.players.keys():
		var player := stage.players[slot] as Player
		if player == null or not is_instance_valid(player) or player.downed or player.respawning or player.frozen:
			continue
		if assist:
			player.invulnerable_left = maxf(player.invulnerable_left, 2.0)
		_drive(player, goals, _pilot_intent(int(slot)), delta)


func _goals() -> Array[Vector2]:
	if goal_provider.is_valid():
		var listed := goal_provider.call() as Array
		if listed != null:
			var points: Array[Vector2] = []
			for item: Variant in listed:
				points.append(item as Vector2)
			return points
	return []


func _pilot_intent(slot: int) -> PlayerIntent:
	if not _intents.has(slot):
		var created := PlayerIntent.new()
		created.slot = slot
		_intents[slot] = created
		if stage.input_hub != null:
			stage.input_hub.debug_set_intent_override(slot, created, true)
	return _intents[slot] as PlayerIntent


func _nearest_point(origin: Vector2, points: Array[Vector2], reach: float) -> Dictionary:
	var best := reach
	var found := Vector2.ZERO
	for point in points:
		var d := point - origin
		var distance := d.length()
		if distance < best:
			best = distance
			found = d
	return {"has": best < reach, "dist": best, "delta": found}


func _nearest_goal(origin: Vector2, goals: Array[Vector2]) -> Dictionary:
	return _nearest_point(origin, goals, INF)


func _nearest_free_ball(origin: Vector2) -> Dictionary:
	var points: Array[Vector2] = []
	for ball in stage.balls:
		if ball != null and is_instance_valid(ball) and ball.is_free():
			points.append(ball.global_position)
	return _nearest_point(origin, points, INF)


## True when a monster sits within `radius` of `point` (plain distance).
func _threat_near(point: Vector2, radius: float) -> bool:
	for enemy in stage.enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.active:
			continue
		if enemy.global_position.distance_to(point) <= radius:
			return true
	return false


func _nearest_threat(player: Player) -> Dictionary:
	var points: Array[Vector2] = []
	for enemy in stage.enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.active and enemy.spec != null:
			# Monsters on another tier (behind a ledge or a wall) cannot touch
			# us right now: do not let them trigger fleeing or a panic throw.
			if absf(enemy.global_position.y - player.global_position.y) > 50.0:
				continue
			points.append(enemy.global_position)
	# Shots in flight count too, pulled 22 px closer (they travel toward us).
	for shot in stage.shots:
		if shot == null or not is_instance_valid(shot) or not shot.active:
			continue
		var offset := player.global_position - shot.global_position
		if offset.length() > 0.01:
			points.append(shot.global_position + offset.normalized() * 22.0)
	return _nearest_point(player.global_position, points, INF)


## 8-way dash direction input toward `delta` (for dashes and catches).
func _dash_inputs(delta: Vector2) -> Vector2:
	var x := signf(delta.x) if absf(delta.x) > 8.0 else 0.0
	var y := signf(delta.y) if absf(delta.y) > 14.0 else 0.0
	if x == 0.0 and y == 0.0:
		x = 1.0 if delta.x >= 0.0 else -1.0
	return Vector2(x, y)


## 8-way throw aim toward `delta`: flat for close and level targets, straight
## up or diagonal up for targets above, down only for clearly lower foes.
func _aim_inputs(delta: Vector2) -> Vector2:
	var x := signf(delta.x) if absf(delta.x) > 12.0 else 0.0
	var y := 0.0
	if delta.y < -22.0:
		y = -1.0
		if absf(delta.x) <= 22.0:
			x = 0.0
	elif delta.y > 100.0:
		y = 1.0
	elif absf(delta.x) > 150.0:
		y = -1.0
	if x == 0.0 and y == 0.0:
		x = signf(delta.x) if absf(delta.x) > 0.01 else 1.0
	return Vector2(x, y)


## Next waypoint of the planned route toward `target`, cached for 0.4 s.
func _route_waypoint(player: Player, target: Vector2, delta: float) -> Vector2:
	if stage.arena_spec == null or stage.grid == null:
		return Vector2.INF
	var slot := player.slot
	_route_time[slot] = maxf(0.0, float(_route_time.get(slot, 0.0)) - delta)
	var key := Vector2i(int(target.x / 32.0), int(target.y / 32.0))
	var list: Array = []
	if float(_route_time.get(slot, 0.0)) > 0.0 and _route_key.get(slot, Vector2i(-99, -99)) == key:
		list = _route.get(slot, []) as Array
	else:
		list = []
		for point in BotNav.route(stage.arena_spec, stage.grid, player.global_position, target):
			list.append(point)
		_route[slot] = list
		_route_key[slot] = key
		_route_time[slot] = 0.4
	while list.size() > 1 and player.global_position.distance_to(list[0] as Vector2) < 18.0:
		list.pop_front()
		_route[slot] = list
	if list.is_empty():
		return Vector2.INF
	return list[0] as Vector2


## Steering toward the next route waypoint: (x steer, vertical flag).
func _climb_want(player: Player, target: Vector2, delta: float) -> Vector2:
	var origin := player.global_position
	var wp := _route_waypoint(player, target, delta)
	if wp == Vector2.INF:
		return Vector2(target.x - origin.x, 1.0)
	return Vector2(wp.x - origin.x, -1.0 if wp.y < origin.y - 10.0 else 0.0)


func _human_range(low: float, high: float) -> float:
	return _rng.randf_range(low, high) if humanize else low


## True when the throw button may be pressed this tick. With `humanize` on,
## the first tick the bot could press starts a short random reaction delay and
## returns false; once the delay has run out the press goes through.
func _throw_ready(slot: int, timers: Dictionary) -> bool:
	if not bool(timers.get("can_press", false)):
		_aim_armed[slot] = false
		return false
	if not humanize:
		return true
	if not bool(_aim_armed.get(slot, false)):
		_aim_armed[slot] = true
		_aim_delay[slot] = _rng.randf_range(0.03, 0.12)
		return false
	return float(_aim_delay.get(slot, 0.0)) <= 0.0


## Advances the humanized button timers of one slot: how long DASH stays held
## after a catch dash, the pause before it may be pressed again and the
## reaction delay before a throw press. Returns {"holding_button", "can_press"}.
func _tick_human_timers(slot: int, delta: float) -> Dictionary:
	var gap := float(_button_gap.get(slot, 0.0))
	var aim := float(_aim_delay.get(slot, 0.0))
	var hold_before := float(_dash_hold.get(slot, 0.0))
	var hold_left := maxf(0.0, hold_before - delta)
	_dash_hold[slot] = hold_left
	var released_now := hold_before > 0.0 and hold_left <= 0.0
	if released_now:
		# Let go of DASH after the catch dash, then keep it up for a moment.
		_button_gap[slot] = _human_range(0.05, 0.15)
	else:
		gap = maxf(0.0, gap - delta)
		_button_gap[slot] = gap
		_aim_delay[slot] = maxf(0.0, aim - delta)
	return {
		"holding_button": hold_left > 0.0,
		"can_press": not released_now and gap <= 0.0 and hold_left <= 0.0,
	}


func _drive(player: Player, goals: Array[Vector2], intent: PlayerIntent, delta: float) -> void:
	intent.clear()
	intent.jump_held = _hold_jump > 0.0
	var slot := player.slot
	var timers := _tick_human_timers(slot, delta)
	if bool(timers.get("holding_button", false)):
		# Finger still on DASH after a catch dash: the button stays down.
		intent.dash_held = true
	if not player.is_holding() and _throw_aim == Vector2.ZERO:
		_aim_armed[slot] = false
	if player.is_holding() and _throw_aim != Vector2.ZERO:
		# Aim phase of a bot throw: keep the aim keys and hold the button,
		# then release it on the tick the hold timer runs out.
		intent.move_x = _throw_aim.x
		intent.move_y = _throw_aim.y
		if _throw_hold > 0.0:
			intent.dash_held = true
		else:
			_throw_aim = Vector2.ZERO
			_button_gap[slot] = _human_range(0.05, 0.15)
		return
	var escape := BotNav.shaft_escape(stage.grid, stage.arena_spec != null and stage.arena_spec.wrap_vertical, player)
	if escape != 0.0:
		# Falling down a wrapping shaft: steer to the closest column with ground.
		intent.move_x = escape
		if _dash_cd <= 0.0 and not player.is_on_floor_state():
			intent.dash_pressed = true
			_dash_cd = 1.0
		return
	var origin := player.global_position
	var tune := player.tune
	var holding := player.is_holding()
	var goal := _nearest_goal(origin, goals)
	var ball := _nearest_free_ball(origin)
	var have_goal := bool(goal.get("has", false))
	var goal_delta: Vector2 = goal.get("delta", Vector2.ZERO)
	var best := float(goal.get("dist", INF))
	var ball_delta: Vector2 = ball.get("delta", Vector2.ZERO)
	var ball_dist := float(ball.get("dist", INF))
	var threat := _nearest_threat(player)
	var threat_dist := float(threat.get("dist", INF))
	var threat_delta: Vector2 = threat.get("delta", Vector2.ZERO)
	var ball_radius := player.ball_tune.radius if player.ball_tune != null else 16.0
	var catch_reach := tune.body_radius + ball_radius + tune.catch_slack
	var want_x := 0.0
	var want_up := false
	var hop_over := false
	if holding:
		# Walk toward the nearest target and throw once it is in range; if a
		# monster is about to touch us, throw at it right away.
		if have_goal:
			want_x = goal_delta.x
			if goal_delta.y < -30.0:
				var climb := _climb_want(player, origin + goal_delta, delta)
				want_x = climb.x
				want_up = climb.y < 0.0 or absf(want_x) < 26.0
			var aim_target := goal_delta
			var aim_dist := best
			if threat_dist <= 125.0 and threat_dist < best:
				aim_target = threat_delta
				aim_dist = threat_dist
			if _dash_cd <= 0.0 and aim_dist <= THROW_RANGE and absf(aim_target.y) <= THROW_MAX_DY and _throw_ready(slot, timers):
				var aim := _aim_inputs(aim_target)
				if aim.y < -0.5 and aim.x != 0.0 and aim_dist > 56.0:
					# An up-diagonal throw from standing cannot reach a ledge three
					# rows up: hop first and release the throw at the jump start,
					# when the carried speed lifts the ball high enough.
					intent.move_x = aim.x
					intent.aim_y = aim.y
					if player.is_on_floor_state():
						if _jump_cd <= 0.0:
							intent.jump_pressed = true
							intent.jump_held = true
							_hold_jump = 0.46
							_jump_cd = 0.2
						return
					if player.velocity.y > -300.0:
						return
				intent.move_x = aim.x
				intent.move_y = aim.y
				intent.dash_pressed = true
				intent.dash_held = true
				_throw_aim = aim
				_throw_hold = _rng.randf_range(0.07, maxf(throw_hold_time * 2.2, 0.16)) if humanize else throw_hold_time
				_dash_cd = 0.36
				_aim_armed[slot] = false
				return
		if have_goal and threat_dist > 125.0 and goal_delta.y > THROW_MAX_DY and absf(goal_delta.x) < 56.0:
			# Target sits almost straight below (we are on a ledge over it):
			# walk off the ledge so a throw can reach it.
			want_x = BotNav.drop_dir(stage.grid, player, origin.x + goal_delta.x) * 240.0
			want_up = false
		# Cannot dash while carrying: finish with normal movement and jumps.
	elif ball_dist < INF:
		if ball_dist <= catch_reach + CATCH_SLACK and _dash_cd <= 0.0 and threat_dist > FLEE_DISTANCE and not _threat_near(origin + ball_delta, 70.0):
			# Dash through the free ball to catch it. Like a person, keep DASH
			# held through the catch for a moment, then let go and pause
			# before pressing it again to aim.
			if bool(timers.get("can_press", true)):
				var dash := _dash_inputs(ball_delta)
				intent.move_x = dash.x
				intent.move_y = dash.y
				intent.dash_pressed = true
				intent.dash_held = true
				_dash_hold[slot] = _human_range(0.06, 0.16)
				_aim_armed[slot] = false
				_dash_cd = 0.34
				return
		# Run at the ball from the side facing away from the target, so the
		# automatic body kick sends the ball toward the target.
		var side := 0.0
		if have_goal and absf(ball_delta.x) >= 30.0:
			side = 1.0 if ball_delta.x >= goal_delta.x else -1.0
		want_x = ball_delta.x + 22.0 * side
		if ball_delta.y < -26.0:
			var ball_climb := _climb_want(player, origin + ball_delta, delta)
			want_x = ball_climb.x
			want_up = ball_climb.y < 0.0 or absf(want_x) < 26.0
		if not want_up and ball_delta.y > 64.0 and absf(want_x) < 44.0:
			want_x = BotNav.drop_dir(stage.grid, player, origin.x + want_x) * 240.0
		if not want_up and have_goal and absf(ball_delta.y) < 44.0 and absf(ball_delta.x) < 92.0 and signf(ball_delta.x) == signf(ball_delta.x - goal_delta.x):
			# On the wrong side (between ball and target): hop over the ball.
			hop_over = true
	else:
		# No free ball (everyone is carrying one): move toward the target.
		want_x = goal_delta.x if have_goal else 0.0
		if have_goal and goal_delta.y < -30.0:
			var free_climb := _climb_want(player, origin + goal_delta, delta)
			want_x = free_climb.x
			want_up = free_climb.y < 0.0 or absf(want_x) < 26.0
	# Target almost straight below (we stand on a ledge over the ball or goal):
	# walk off the ledge instead of waiting.
	if not holding and absf(want_x) < 42.0:
		var below_delta := goal_delta if ball_dist >= INF else ball_delta
		var below_target := have_goal if ball_dist >= INF else true
		if below_target and below_delta.y > 64.0:
			want_x = BotNav.drop_dir(stage.grid, player, origin.x + want_x) * 240.0
			want_up = false
	# Flee a monster that is about to touch us.
	if threat_dist < FLEE_DISTANCE:
		var flee_dir := -signf(threat_delta.x)
		if absf(threat_delta.x) < 10.0:
			flee_dir = 1.0 if player.slot % 2 == 0 else -1.0
		if not holding and _dash_cd <= 0.0 and threat_dist < DASH_FLEE_DISTANCE:
			intent.move_x = flee_dir
			intent.move_y = -0.5
			intent.dash_pressed = true
			_dash_cd = 0.4
			return
		want_x = flee_dir * 260.0
		# Hop over the monster when it is on our level and we stand on a floor.
		want_up = player.is_on_floor_state() and absf(threat_delta.y) < 50.0
	var target_dx := goal_delta.x if (holding or ball_dist >= INF) else ball_delta.x
	var detour := float(_detour_left.get(player.slot, 0.0))
	if want_up and not player.is_on_floor_state() and absf(player.velocity.y) < 0.01 and detour <= 0.0:
		# Head bump under a ledge: keep going toward the target's column so we
		# come up beside the ledge; step toward the centre if straight below.
		var bump_dir := signf(target_dx) if absf(target_dx) > 24.0 else signf(512.0 - origin.x)
		if bump_dir == 0.0:
			bump_dir = 1.0 if player.slot % 2 == 0 else -1.0
		_detour_dir[player.slot] = bump_dir
		detour = 0.55
		_detour_left[player.slot] = detour
	elif detour > 0.0:
		detour = maxf(0.0, detour - delta)
		_detour_left[player.slot] = detour
	if detour > 0.0 and want_up:
		want_x = float(_detour_dir.get(player.slot, 1.0)) * 260.0
	intent.move_x = clampf(want_x / 26.0, -1.0, 1.0)
	# Jumping: hop toward targets above, clear obstacles, and keep moving.
	var last := _last_pos.get(player.slot, origin) as Vector2
	var moved := origin.distance_to(last)
	_last_pos[player.slot] = origin
	var blocked := moved < 0.6 and absf(intent.move_x) > 0.25
	var stuck := float(_stuck.get(player.slot, 0.0))
	stuck = stuck + delta if blocked else maxf(0.0, stuck - delta * 2.0)
	_stuck[player.slot] = stuck
	# Stuck or cheating: follow the planned route; with `cheat` a player stuck
	# for 1.2 s teleports to the next waypoint (a jump the arena math allows).
	var route_target := Vector2.INF
	if have_goal or ball_dist < INF:
		route_target = origin + (goal_delta if (holding or ball_dist >= INF) else ball_delta)
	if route_target != Vector2.INF and (stuck > 0.35 or (cheat and stuck > 0.0)):
		var wp := _route_waypoint(player, route_target, delta)
		if wp != Vector2.INF and cheat and stuck > 1.2:
			player.global_position = stage.grid.wrap_point(wp)
			player.velocity = Vector2.ZERO
			_stuck[player.slot] = 0.0
			_route_time[player.slot] = 0.0
			return
		if wp != Vector2.INF and stuck > 0.35:
			want_x = wp.x - origin.x
			want_up = wp.y < origin.y - 6.0
			intent.move_x = clampf(want_x / 26.0, -1.0, 1.0)
	if player.is_on_floor_state():
		_air_jumped[player.slot] = false
	elif want_up and _jump_cd <= 0.0 and player.velocity.y > -40.0 and not bool(_air_jumped.get(player.slot, false)):
		# Climbing: jump again near the top of the jump to reach the ledge.
		_air_jumped[player.slot] = true
		intent.jump_pressed = true
		intent.jump_held = true
		_hold_jump = 0.46
		_jump_cd = 0.3
	if hop_over and _jump_cd <= 0.0 and player.is_on_floor_state():
		intent.jump_pressed = true
		intent.jump_held = true
		_hold_jump = 0.46
		_jump_cd = 0.6
	if _jump_cd <= 0.0:
		var dir := signf(intent.move_x)
		var hop := dir != 0.0 and player.is_on_floor_state() and (BotNav.spike_ahead(stage.grid, player, dir) or BotNav.ledge_ahead(stage.grid, player, dir))
		if want_up or (blocked and stuck > 0.12) or hop:
			# Hold on the same tick as the press: a jump is cut short when
			# jump_held is still false on the tick it starts.
			intent.jump_pressed = true
			intent.jump_held = true
			_hold_jump = 0.46
			_jump_cd = 0.36 if (want_up or blocked) else 0.55
	if not holding and not want_up and _dash_cd <= 0.0 and absf(want_x) > 190.0 and not player.is_on_floor_state() and blocked:
		# Blocked in the air: dash sideways to get around the obstacle.
		intent.move_x = signf(want_x)
		intent.move_y = 0.0
		intent.dash_pressed = true
		_dash_cd = 0.8
