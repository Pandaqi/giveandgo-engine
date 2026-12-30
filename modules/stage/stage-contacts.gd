class_name StageContacts
extends RefCounted
## Contact checks and goal boons for GameStage: ball vs monsters, balls vs
## bonus gates, balls vs monster shots, wrapping and enemy target updates.
## Ball contacts are swept (continuous): every check tests the path the ball
## travelled since its previous physics tick, so fast balls never tunnel
## through monsters, gates or shots.

const SHOT_BALL_REACH_BONUS := 2.0
const SHOT_BALL_SLOW_FACTOR := 0.85
const SWEEP_SLOP := 1.0
## Fallback stomp window when no player tuning is loaded (the tuning values
## PlayerTune.stomp_feet_above / _below / _min_x_overlap are used instead).
const STOMP_FEET_ABOVE := 8.0
const STOMP_FEET_BELOW := 8.0
const STOMP_MIN_X_OVERLAP := 4.0

var stage: GameStage
## Goal placements arrive on waves: _goal_from_waves[i] is the first wave of goal i.
var _goal_from_waves: PackedInt32Array = PackedInt32Array()
## Circular delivery zones (serving windows and drop-offs). A free ball that
## touches an enabled zone emits GameStage.zone_reached; the mode decides what
## happens to the ball. Adding the same id again replaces the old zone.
var zones: Array[Dictionary] = []


func _init(owner_stage: GameStage) -> void:
	stage = owner_stage


## Refreshes enemy chase targets and the aim-assist target list: every active
## monster, plus any extra points the mode provides (arcade targets, goals).
# --- Players join / leave / move through the input hub -----------------------

func hub_joined(slot: int, scheme: InputScheme) -> void:
	var player := stage.spawn_player(slot)
	if player == null:
		return
	player.reset_for_round(stage.arena_spec.player_spawn_for(slot) if stage.arena_spec != null else Vector2(640.0, 350.0))
	stage.feedback.player_joined(slot, player.global_position)
	stage.player_joined.emit(slot, scheme)


func hub_left(slot: int, scheme: InputScheme) -> void:
	stage.remove_player(slot)
	stage.player_left.emit(slot, scheme)


## Seats closed a gap: the player node moves to its new slot, keeping its
## position, held ball and state. Listeners migrate slot-keyed run data.
func hub_moved(from_slot: int, to_slot: int, scheme: InputScheme) -> void:
	var player := stage.players.get(from_slot) as Player
	if player != null and is_instance_valid(player):
		stage.players.erase(from_slot)
		stage.players[to_slot] = player
		player.slot = to_slot
		player.name = "Player%d" % (to_slot + 1)
	stage.player_moved.emit(from_slot, to_slot, scheme)


func update_targets() -> void:
	var candidates: Array[Vector2] = []
	for enemy: Enemy in stage.enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.active:
			enemy.set_target(stage.nearest_alive_player_position(enemy.global_position))
			candidates.append(enemy.global_position)
	if stage.extra_aim_targets.is_valid():
		for point: Vector2 in stage.extra_aim_targets.call() as Array:
			candidates.append(point)
	stage.aim_targets.clear()
	for point: Vector2 in candidates:
		if _aim_target_visible(point):
			stage.aim_targets.append(point)


## Aim assist only bends a throw toward a point some living player can see in
## a straight line (wrapped delta, solid tiles stop the ray), so it never pulls
## a throw into a wall. Points behind a wrap seam are left out on purpose.
func _aim_target_visible(point: Vector2) -> bool:
	var grid := stage.grid
	if grid == null:
		return true
	var origins: Array[Vector2] = []
	for slot: int in stage.players.keys():
		var player := stage.players[slot] as Player
		if player != null and is_instance_valid(player) and not player.is_downed():
			origins.append(TileMover.wrap_point(grid, player.global_position))
	if origins.is_empty():
		return true
	for origin: Vector2 in origins:
		var delta := grid.nearest_delta(origin, point)
		var distance := delta.length()
		if distance < 1.0:
			return true
		if grid.ray_distance(origin, delta / distance, distance) >= distance - 6.0:
			return true
	return false


## Monsters staggered by a nudge are at the mercy of the arena: touching a
## spike strip defeats them (credited to the player who nudged them, as
## `&"spikes"`), and two staggered monsters bumping into each other pass the
## shove on with part of its speed.
func resolve_enemy_hazards() -> void:
	if stage.enemies.is_empty() or stage.grid == null:
		return
	var grid := stage.grid
	for enemy: Enemy in stage.enemies.duplicate():
		if enemy == null or not is_instance_valid(enemy) or not enemy.active or enemy.spec == null or enemy.stagger_left <= 0.0:
			continue
		if grid.overlaps_kind(enemy.global_position, enemy.half_extents() * 0.8, TileKind.Kind.SPIKE):
			if enemy.nudge_tune != null and enemy.nudge_tune.nudge_spikes_kill:
				enemy.force_defeat(enemy.last_nudge_slot, &"spikes")
			continue
		if enemy.chain_lock > 0.0 or enemy.velocity.length_squared() < 1600.0:
			continue
		for other: Enemy in stage.enemies:
			if other == null or other == enemy or not is_instance_valid(other) or not other.active or other.spec == null or other.chain_lock > 0.0:
				continue
			var delta := grid.nearest_delta(enemy.global_position, other.global_position)
			var reach := enemy.spec.body_radius + other.spec.body_radius
			if delta.length_squared() > reach * reach:
				continue
			var tune := enemy.nudge_tune
			if tune == null or not tune.nudge_chain_bumps or other.spec.nudge_scale <= 0.0:
				continue
			var speed := minf(enemy.velocity.length() * tune.nudge_chain_retain, tune.nudge_max_speed)
			other.apply_nudge(enemy.velocity.normalized(), speed, tune.nudge_upward * tune.nudge_chain_retain,
				tune.nudge_stun * 0.75, enemy.last_nudge_slot)
			enemy.chain_lock = 0.35
			other.chain_lock = 0.35
			break


## Unwrapped move of `ball` over the last tick, from previous_position.
func _ball_move(ball: Ball, grid: ArenaGrid) -> Vector2:
	if grid == null:
		return ball.global_position - ball.previous_position
	return grid.nearest_delta(ball.previous_position, ball.global_position)


func _target_delta(from: Vector2, target: Vector2, grid: ArenaGrid) -> Vector2:
	if grid == null:
		return target - from
	return grid.nearest_delta(from, target)


## Unwrapped move of `enemy` over the last tick, from previous_position.
func _enemy_move(enemy: Enemy, grid: ArenaGrid) -> Vector2:
	if grid == null:
		return enemy.global_position - enemy.previous_position
	return grid.nearest_delta(enemy.previous_position, enemy.global_position)


func resolve_ball_enemy_contacts() -> void:
	if stage.enemies.is_empty() or stage.balls.is_empty():
		return
	var grid := stage.grid
	var bonus := stage.profile.enemy.hit_bonus if stage.profile != null and stage.profile.enemy != null else 0.0
	for enemy in stage.enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.active or enemy.spec == null:
			continue
		var enemy_move := _enemy_move(enemy, grid)
		for ball in stage.balls:
			if ball == null or not is_instance_valid(ball) or not ball.is_free():
				continue
			var reach := enemy.spec.body_radius + bonus + ball.radius() + SWEEP_SLOP
			# Relative motion: both the ball and the monster move, so a slime
			# falling onto a resting ball (or a ball shot up into a slime)
			# closes at full speed instead of the ball's own speed alone.
			var relative_move := _ball_move(ball, grid) - enemy_move
			var to_enemy := _target_delta(ball.previous_position, enemy.previous_position, grid)
			if SegmentMath.wrapped_sweep_distance(relative_move, to_enemy) > reach:
				continue
			var relative_velocity := ball.velocity - enemy.velocity
			var result := enemy.take_hit(ball, relative_velocity.length(), ball.last_touch_slot, relative_velocity)
			if result != &"ignored" and result != &"none":
				break


## Head stomp (Towerfall-style): a falling player whose feet land on top of
## a monster's head -- not on its side -- defeats it and bounces off, but only
## while holding a ball. The held balls are kept: a stomp never drops or
## slams them. The feet may sit in a forgiving band around the monster's top
## plane (PlayerTune.stomp_feet_above / stomp_feet_below) and the bodies must
## overlap horizontally by at least stomp_min_x_overlap px; anything else is
## ordinary contact and hurts the player instead. Returns how many monsters
## were stomped this tick.
func resolve_stomp_contacts() -> int:
	if stage.profile == null or not stage.profile.player.stomp_enabled or stage.grid == null:
		return 0
	var tune := stage.profile.player
	var grid := stage.grid
	var bonus := stage.profile.enemy.hit_bonus if stage.profile.enemy != null else 0.0
	var stomped := 0
	for enemy: Enemy in stage.enemies.duplicate():
		if enemy == null or not is_instance_valid(enemy) or not enemy.active:
			continue
		var enemy_half := enemy.half_extents()
		for slot: int in stage.players.keys():
			var player := stage.players[slot] as Player
			if player == null or not is_instance_valid(player) or player.downed or player.respawning:
				continue
			if not player.is_holding():
				continue
			if player.velocity.y < tune.stomp_min_speed:
				continue
			var delta := grid.nearest_delta(enemy.global_position, player.global_position)
			var half := player.half_extents()
			var feet_y := delta.y + half.y
			var enemy_top := -enemy_half.y
			if feet_y < enemy_top - tune.stomp_feet_above or feet_y > enemy_top + tune.stomp_feet_below:
				continue
			if absf(delta.x) > half.x + enemy_half.x + bonus - tune.stomp_min_x_overlap:
				continue
			enemy.force_defeat(int(slot), &"stomp")
			player.did_stomp = true
			player.bounce_from_stomp()
			stomped += 1
			break
	return stomped


func resolve_goal_contacts() -> void:
	if stage.goals.is_empty() or stage.balls.is_empty():
		return
	var grid := stage.grid
	for goal in stage.goals:
		if goal == null or not is_instance_valid(goal) or not goal.can_trigger():
			continue
		var reach := goal.trigger_radius()
		for ball in stage.balls:
			if ball == null or not is_instance_valid(ball):
				continue
			var move := _ball_move(ball, grid)
			var to_goal := _target_delta(ball.previous_position, goal.global_position, grid)
			if SegmentMath.wrapped_sweep_distance(move, to_goal) <= reach + ball.radius():
				goal.trigger(ball.last_touch_slot)
				break


# --- Delivery zones --------------------------------------------------------

func add_zone(id: StringName, position: Vector2, radius: float, enabled: bool = true) -> void:
	for zone in zones:
		if zone["id"] == id:
			zone["position"] = position
			zone["radius"] = radius
			zone["enabled"] = enabled
			return
	zones.append({"id": id, "position": position, "radius": radius, "enabled": enabled})


func set_zone_enabled(id: StringName, enabled: bool) -> void:
	for zone in zones:
		if zone["id"] == id:
			zone["enabled"] = enabled


func clear_zones() -> void:
	zones.clear()


func resolve_zone_contacts() -> void:
	if zones.is_empty() or stage.grid == null:
		return
	var grid := stage.grid
	for ball in stage.balls:
		if ball == null or not is_instance_valid(ball) or ball.tune == null or not ball.is_free():
			continue
		var move := _ball_move(ball, grid)
		for zone in zones:
			if not bool(zone["enabled"]):
				continue
			var at: Vector2 = zone["position"]
			var to_zone := _target_delta(ball.previous_position, at, grid)
			if SegmentMath.wrapped_sweep_distance(move, to_zone) <= float(zone["radius"]) + ball.radius():
				stage.zone_reached.emit(zone["id"], ball, ball.global_position)
				if not ball.is_free():
					break


# --- Goals -----------------------------------------------------------------

func set_goal_placements(placements: Array[GoalPlacement]) -> void:
	clear_goals()
	for placement in placements:
		if placement == null or placement.spec == null or stage.world == null:
			continue
		var goal := Goal.new()
		goal.setup(placement.spec)
		goal.place(placement.position)
		stage.world.add_child(goal)
		goal.set_enabled(false)
		goal.triggered.connect(on_goal_triggered)
		stage.goals.append(goal)
		_goal_from_waves.append(placement.from_wave)
	stage._debug.refresh()


func set_goal_wave(wave_number: int) -> void:
	for index in stage.goals.size():
		var goal := stage.goals[index]
		if goal == null or not is_instance_valid(goal):
			continue
		var was_enabled := goal.enabled
		goal.set_enabled(_goal_from_waves[index] <= wave_number)
		if goal.enabled and not was_enabled:
			goal.reset_cooldown()


func clear_goals() -> void:
	for goal in stage.goals:
		if is_instance_valid(goal):
			goal.queue_free()
	stage.goals.clear()
	_goal_from_waves = PackedInt32Array()


func resolve_shot_ball_contacts() -> void:
	if stage.shots.is_empty() or stage.balls.is_empty():
		return
	var grid := stage.grid
	var index := stage.shots.size() - 1
	while index >= 0:
		var shot := stage.shots[index]
		index -= 1
		if shot == null or not is_instance_valid(shot) or not shot.active:
			if shot != null and is_instance_valid(shot) and not shot.active:
				stage.shots.erase(shot)
				shot.queue_free()
			continue
		for ball in stage.balls:
			if ball == null or not is_instance_valid(ball) or not ball.is_free():
				continue
			var reach := shot.radius + ball.radius() + SHOT_BALL_REACH_BONUS
			# Relative motion: the ball moves, the shot moves.
			var relative_move := _ball_move(ball, grid) - _ball_move_shot(shot, grid)
			var to_shot := _target_delta(ball.previous_position, shot.global_position, grid)
			if SegmentMath.wrapped_sweep_distance(relative_move, to_shot) <= reach:
				ball.velocity *= SHOT_BALL_SLOW_FACTOR
				stage.feedback.shot_destroyed(shot.global_position, shot.color)
				stage.shots.erase(shot)
				shot.deactivate()
				shot.queue_free()
				break


func _ball_move_shot(shot: EnemyShot, grid: ArenaGrid) -> Vector2:
	if grid == null:
		return shot.global_position - shot.previous_position
	return grid.nearest_delta(shot.previous_position, shot.global_position)


func clamp_balls() -> void:
	if stage.arena_spec == null or stage.grid == null:
		return
	for ball in stage.balls:
		if ball == null or not is_instance_valid(ball) or not ball.is_free():
			continue
		var clamped := stage.grid.wrap_point(ball.global_position)
		if clamped.distance_squared_to(ball.global_position) > 0.01:
			ball.global_position = clamped
			WrapSnap.reset(ball)


func on_goal_triggered(goal: Goal, spec: GoalSpec, slot: int) -> void:
	stage.feedback.goal_triggered(spec, goal.global_position)
	apply_boon(spec)
	stage.feedback.boon_granted(spec, goal.global_position)
	stage.goal_triggered.emit(goal, spec, slot)
	stage.boon_granted.emit(spec.boon, spec, goal.global_position)


func apply_boon(spec: GoalSpec) -> void:
	match spec.boon:
		GoalSpec.Boon.SPEED:
			for slot: int in stage.players.keys():
				var player := stage.players[slot] as Player
				if player != null and is_instance_valid(player) and not player.is_downed():
					player.grant_speed_boost(spec.boost_duration)
		GoalSpec.Boon.SHIELD:
			for slot: int in stage.players.keys():
				var player := stage.players[slot] as Player
				if player != null and is_instance_valid(player) and not player.is_downed():
					player.grant_shield(spec.shield_charges)
		GoalSpec.Boon.EXTRA_BALL:
			var ball_spec := base_ball_spec()
			for _index in spec.extra_balls:
				stage.spawn_extra_ball(ball_spec)


func base_ball_spec() -> BallSpec:
	for ball in stage.balls:
		if ball != null and is_instance_valid(ball):
			return ball.spec
	return null


## Defeats every active monster whose body is within `radius` of `center`
## (used by the respawn blast). Returns how many monsters were removed.
func blast_enemies(center: Vector2, radius: float, slot: int = -1) -> int:
	var removed := 0
	for enemy: Enemy in stage.enemies.duplicate():
		if enemy == null or not is_instance_valid(enemy) or not enemy.active or enemy.spec == null:
			continue
		var reach: float = radius + float(enemy.spec.body_radius)
		var distance := stage.grid.nearest_distance(center, enemy.global_position) if stage.grid != null else center.distance_to(enemy.global_position)
		if distance <= reach:
			enemy.force_defeat(slot, &"blast")
			removed += 1
	return removed


## Launches a monster shot (also connected straight to Enemy.shot_requested).
func fire_shot(enemy: Enemy, origin: Vector2, direction: Vector2) -> void:
	if enemy == null or enemy.spec == null or stage.grid == null or stage.shots.size() >= GameStage.MAX_SHOTS:
		return
	var spec := enemy.spec
	var shot := EnemyShot.new()
	stage.world.add_child(shot)
	shot.launch(stage.grid, origin, direction, spec.shot_speed * enemy.speed_scale, spec.shot_radius, spec.shot_lifetime, spec.shot_color)
	stage.shots.append(shot)
	stage.feedback.enemy_shot_fired(origin)
	stage.enemy_shot_fired.emit(shot)


## Deactivates and removes one enemy shot (after it hurt someone, for example).
func remove_shot(shot: EnemyShot) -> void:
	if shot == null:
		return
	stage.shots.erase(shot)
	if is_instance_valid(shot):
		shot.deactivate()
		shot.queue_free()


## Removes every shot that went inactive or was freed by someone else.
func cleanup_dead_shots() -> void:
	for index in range(stage.shots.size() - 1, -1, -1):
		var shot := stage.shots[index]
		if shot == null or not is_instance_valid(shot) or not shot.active:
			if shot != null and is_instance_valid(shot):
				shot.queue_free()
			stage.shots.remove_at(index)


## Removes every enemy and enemy shot (arena switch).
func deactivate_all_enemies() -> void:
	for enemy: Enemy in stage.enemies:
		if is_instance_valid(enemy):
			enemy.deactivate()
			enemy.queue_free()
	stage.enemies.clear()
	for shot: EnemyShot in stage.shots:
		if is_instance_valid(shot):
			shot.queue_free()
	stage.shots.clear()


## Places (or removes, for negative cells) the in-map score plaque.
func set_scoreboard(cell: Vector2i, accent: Color = Color(1.0, 0.82, 0.35, 1.0)) -> void:
	if stage.scoreboard != null and is_instance_valid(stage.scoreboard):
		stage.world.remove_child(stage.scoreboard)
		stage.scoreboard.queue_free()
	stage.scoreboard = null
	if stage.grid == null or cell.x < 0 or cell.y < 0:
		return
	stage.scoreboard = Scoreboard.new()
	stage.scoreboard.name = "Scoreboard"
	stage.world.add_child(stage.scoreboard)
	stage.scoreboard.position = Vector2(float(cell.x) * float(stage.grid.tile_size) + float(stage.grid.tile_size) * 0.5,
		float(cell.y) * float(stage.grid.tile_size) + float(stage.grid.tile_size) * 0.5)
	stage.scoreboard.setup(accent)
	stage.scoreboard.set_score(0)


func set_score(value: int) -> void:
	if stage.scoreboard != null and is_instance_valid(stage.scoreboard):
		stage.scoreboard.set_score(value)
