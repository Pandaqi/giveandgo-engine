class_name GameStage
extends Node2D
## Shared game world used by every mode (arena, players, balls, enemies, goals,
## timers, contacts, feedback). Mode directors own the rules on top of it.

@warning_ignore("unused_signal") signal player_joined(slot: int, scheme: InputScheme)
@warning_ignore("unused_signal") signal player_left(slot: int, scheme: InputScheme)
## A higher seat slid down to `to_slot` when a lower player left (seats stay compact).
@warning_ignore("unused_signal") signal player_moved(from_slot: int, to_slot: int, scheme: InputScheme)
signal ball_spawned(ball: Ball)
signal ball_removed(ball: Ball)
signal ball_ground_touched(ball: Ball, impact_speed: float)
signal enemy_defeated(enemy: Enemy, slot: int, position: Vector2)
signal enemy_damaged(enemy: Enemy, position: Vector2)
signal enemy_deflected(enemy: Enemy, position: Vector2)
signal enemy_nudged(enemy: Enemy, position: Vector2)
@warning_ignore("unused_signal") signal enemy_shot_fired(shot: EnemyShot)
@warning_ignore("unused_signal")
signal goal_triggered(goal: Goal, spec: GoalSpec, slot: int)
@warning_ignore("unused_signal")
signal boon_granted(boon: int, spec: GoalSpec, position: Vector2)
## A free ball entered a delivery zone (add_zone). The mode handles the ball.
@warning_ignore("unused_signal")
signal zone_reached(id: StringName, ball: Ball, position: Vector2)
@warning_ignore("unused_signal") signal ball_hit_target(ball: Ball, target_id: int, position: Vector2)

const MAX_SHOTS := 24
const EXTRA_BALL_POP_SPEED := -220.0

var profile: TuningProfile
var catalog: InputCatalog
var world: Node2D
var arena_view: ArenaView
var arena_spec: ArenaSpec
var grid: ArenaGrid
var camera: CameraRig
var hit_stop: HitStop
var audio: AudioDirector
var input_hub: InputHub
var feedback: FeedbackDirector
var debug_shapes: DebugShapes
var players: Dictionary = {}
var balls: Array[Ball] = []
var enemies: Array[Enemy] = []
var shots: Array[EnemyShot] = []
var goals: Array[Goal] = []
var scoreboard: Scoreboard
var rng := RandomNumberGenerator.new()
## Aim-assist target points, refreshed every tick (active enemies + mode extras).
var aim_targets: Array[Vector2] = []
## Mode aim-assist strength (0 = none); negative uses the profile default.
var aim_assist_override: float = -1.0
## Optional provider of extra aim targets (arcade targets, goals): returns Array[Vector2].
var extra_aim_targets: Callable = Callable()
## Live accessibility and costume settings, applied to every spawned player.
var team_pattern: int = 0
var toggle_aim_enabled: bool = false
var crew_costume: StringName = &""

var loadout: StageLoadout
var _contacts: StageContacts
var _flow: StageFlow
var _debug: StageDebug
var _built: bool = false

## Settings screen: camera shake strength (0 turns shake off, 1 is normal).
func set_shake_scale(value: float) -> void:
	if feedback != null:
		feedback.shake_scale = clampf(value, 0.0, 1.5)

## Settings screen: full-screen flash strength (0 = no flash, 1 = normal).
func set_flash_scale(value: float) -> void:
	if feedback != null:
		feedback.flash_scale = clampf(value, 0.0, 1.0)

## Settings screen: colour-blind team pattern (0 none, 1 stripes, 2 chevrons).
func set_team_pattern(mode: int) -> void:
	team_pattern = clampi(mode, 0, 2)
	style_all_players()

## Settings screen: toggle aim instead of hold-to-aim.
func set_toggle_aim(enabled: bool) -> void:
	toggle_aim_enabled = enabled
	style_all_players()

## Crew costume override: a sheet name in res://giveandgo-engine/modules/players/art/costumes/
## or a full res:// path; empty uses the standard crew sheet.
func set_crew_costume(costume: StringName) -> void:
	crew_costume = costume
	style_all_players()

func style_all_players() -> void:
	for slot: int in players.keys():
		style_player(players[slot] as Player)

## Applies the stage-wide accessibility and costume settings to one player.
func style_player(player: Player) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.costume_id = crew_costume
	player._visuals.set_pattern(team_pattern)
	player._visuals.set_costume(crew_costume)
	player._ball_play.toggle_aim_enabled = toggle_aim_enabled

func setup(tuning: TuningProfile, input_catalog: InputCatalog) -> void:
	profile = tuning
	catalog = input_catalog
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	arena_view = ArenaView.new()
	arena_view.name = "ArenaView"
	world.add_child(arena_view)
	debug_shapes = DebugShapes.new()
	debug_shapes.name = "DebugShapes"
	world.add_child(debug_shapes)
	debug_shapes.setup(profile.feedback)

	camera = CameraRig.new()
	camera.name = "CameraRig"
	# The camera follows in _process with its own smoothing; keep it out of
	# physics interpolation (the world nodes are interpolated instead).
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.setup(Vector2(640.0, 352.0), profile.feedback)
	hit_stop = HitStop.new()
	hit_stop.name = "HitStop"
	add_child(hit_stop)
	hit_stop.configure(profile.feedback)
	audio = AudioDirector.new()
	audio.name = "AudioDirector"
	add_child(audio)
	audio.configure(profile.feedback)

	input_hub = InputHub.new()
	input_hub.name = "InputHub"
	add_child(input_hub)
	input_hub.configure(catalog, profile.round_tune.max_players)

	feedback = FeedbackDirector.new()
	feedback.setup(world, camera, hit_stop, audio, profile.feedback, profile.player)
	_contacts = StageContacts.new(self)
	_flow = StageFlow.new(self)
	input_hub.player_joined.connect(_contacts.hub_joined)
	input_hub.player_left.connect(_contacts.hub_left)
	input_hub.player_moved.connect(_contacts.hub_moved)
	loadout = StageLoadout.new(self)
	_debug = StageDebug.new(self)
	_built = true

func seed_rng(seed_value: int) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()

# --- Arena and actors ------------------------------------------------------

## Switches arena: keeps players, removes enemies/shots/goals/zones and balls.
func set_arena(spec: ArenaSpec) -> void:
	clear_pending()
	_contacts.deactivate_all_enemies()
	_contacts.clear_goals()
	_contacts.clear_zones()
	clear_balls()
	arena_spec = spec
	grid = ArenaGrid.from_spec(spec)
	set_scoreboard(Vector2i(-1, -1))
	arena_view.build(spec)
	if camera != null:
		camera.fit_arena(grid.size())
		camera.set_center(grid.size() * 0.5)
	for slot: int in players.keys():
		var player := players[slot] as Player
		if player != null and is_instance_valid(player):
			player.bind_arena(grid)
			player.set_balls(balls)
	_debug.refresh()

func has_arena() -> bool:
	return grid != null

func spawn_player(slot: int) -> Player:
	var existing := players.get(slot) as Player
	if existing != null and is_instance_valid(existing):
		return existing
	if profile == null or world == null:
		return null
	var player := Player.new()
	player.name = "Player%d" % (slot + 1)
	player.setup(slot, profile.player, profile.ball)
	player.bind_arena(grid)
	player.set_balls(balls)
	world.add_child(player)
	style_player(player)
	players[slot] = player
	player.jumped.connect(feedback.player_jumped)
	player.landed.connect(feedback.player_landed)
	player.kicked_ball.connect(feedback.player_kicked)
	player.caught_ball.connect(feedback.player_caught)
	player.threw_ball.connect(feedback.player_threw)
	player.pad_bounced.connect(feedback.player_pad_bounced)
	player.dashed.connect(feedback.player_dashed)
	_debug.refresh()
	return player

func remove_player(slot: int) -> void:
	var player := players.get(slot) as Player
	if player == null or not is_instance_valid(player):
		players.erase(slot)
		return
	var at := player.global_position
	players.erase(slot)
	player.drop_held_ball()
	world.remove_child(player)
	player.queue_free()
	feedback.player_left(slot, at, true)
	_debug.refresh()

func reset_players_for_run(spawns: Array[Vector2], invulnerability: float = 0.0) -> void:
	for slot: int in players.keys():
		var player := players[slot] as Player
		if player == null or not is_instance_valid(player):
			continue
		var spawn := spawns[slot] if slot >= 0 and slot < spawns.size() else arena_spec.player_spawn_for(slot)
		player.set_balls(balls)
		player.reset_for_round(spawn)
		if invulnerability > 0.0:
			player.start_invulnerability(invulnerability)

# --- Balls -----------------------------------------------------------------

## Spawns a ball at `at` with an optional velocity (items, pickups, dishes).
func spawn_item(spec: BallSpec, at: Vector2, velocity: Vector2 = Vector2.ZERO) -> Ball:
	return create_ball(spec, at, velocity)

## Scores a target hit for the current throw: the ball counts one hit per
## target id per throw, then `ball_hit_target` fires for the mode.
func report_ball_hit(ball: Ball, target_id: int, position: Vector2) -> bool:
	if ball == null or not ball.register_hit(target_id):
		return false
	ball_hit_target.emit(ball, target_id, position)
	return true

## Registers (or replaces) a circular delivery zone triggered by free balls.
func add_zone(id: StringName, at: Vector2, radius: float) -> void:
	_contacts.add_zone(id, at, radius)

func set_zone_enabled(id: StringName, enabled: bool) -> void:
	_contacts.set_zone_enabled(id, enabled)


func clear_zones() -> void:
	_contacts.clear_zones()


func create_ball(spec: BallSpec, at: Vector2, velocity: Vector2 = Vector2.ZERO) -> Ball:
	var ball := Ball.new()
	ball.setup(profile.ball, spec, grid)
	world.add_child(ball)
	ball.reset_at(at)
	ball.velocity = velocity
	ball.bounced.connect(feedback.ball_bounced)
	ball.pad_boosted.connect(feedback.ball_pad_boosted)
	ball.ground_touched.connect(func(impact_speed: float) -> void: ball_ground_touched.emit(ball, impact_speed))
	balls.append(ball)
	ball_spawned.emit(ball)
	_debug.refresh()
	return ball


## Makes the live ball list match the loadout and moves balls to spawn points.
func reset_balls_to_loadout(specs: Array[BallSpec]) -> void:
	loadout.reset_to_loadout(specs)


## Resolves head stomps now (directors call this before checking threats).
func resolve_stomps() -> int:
	return _contacts.resolve_stomp_contacts()


## Resets the live ball list to one ball per joined player.
func reset_balls_for_players(specs: Array[BallSpec]) -> void:
	loadout.reset_for_players(specs)


## Adds balls so every joined player has one, without moving balls in play.
func ensure_ball_per_player(specs: Array[BallSpec]) -> void:
	loadout.ensure_ball_per_player(specs)


func spawn_extra_ball(spec: BallSpec) -> Ball:
	if spec == null or balls.size() >= 6:
		return null
	var index := balls.size()
	var spawn := arena_spec.ball_spawn_for(index) if arena_spec != null else Vector2(640.0, 300.0)
	return create_ball(spec, spawn, Vector2(0.0, EXTRA_BALL_POP_SPEED))


func clear_balls() -> void:
	for ball in balls:
		if is_instance_valid(ball):
			ball_removed.emit(ball)
			world.remove_child(ball)
			ball.queue_free()
	balls.clear()
	_debug.refresh()


func free_balls() -> Array[Ball]:
	var result: Array[Ball] = []
	for ball in balls:
		if ball != null and is_instance_valid(ball) and ball.is_free():
			result.append(ball)
	return result

# --- Enemies ---------------------------------------------------------------

func spawn_enemy(spec: EnemySpec, at: Vector2, speed_scale: float = 1.0, fire_scale: float = 1.0, health_bonus: int = 0) -> Enemy:
	if spec == null or grid == null:
		return null
	var enemy := Enemy.new()
	enemy.setup(spec, grid, profile.ball.pad_player_boost, profile.enemy)
	world.add_child(enemy)
	enemy.spawn_at(at, rng, speed_scale, fire_scale, health_bonus)
	enemy.defeated.connect(_on_enemy_defeated)
	enemy.damaged.connect(_on_enemy_damaged)
	enemy.deflected.connect(_on_enemy_deflected)
	enemy.nudged.connect(_on_enemy_nudged)
	enemy.shot_requested.connect(_contacts.fire_shot)
	enemies.append(enemy)
	feedback.enemy_spawned(enemy, enemy.global_position)
	_debug.refresh()
	return enemy


func _on_enemy_defeated(enemy: Enemy, slot: int, at: Vector2) -> void:
	enemies.erase(enemy)
	feedback.enemy_defeated(enemy, slot, at)
	enemy_defeated.emit(enemy, slot, at)
	if is_instance_valid(enemy):
		schedule(0.5, enemy.queue_free)
	_debug.refresh()


func _on_enemy_damaged(enemy: Enemy, at: Vector2) -> void:
	feedback.enemy_damaged(enemy, at)
	enemy_damaged.emit(enemy, at)


func _on_enemy_deflected(enemy: Enemy, at: Vector2) -> void:
	feedback.enemy_deflected(enemy, at)
	enemy_deflected.emit(enemy, at)


func _on_enemy_nudged(enemy: Enemy, at: Vector2) -> void:
	feedback.enemy_nudged(enemy, at)
	enemy_nudged.emit(enemy, at)


func blast_enemies(center: Vector2, radius: float, slot: int = -1) -> int:
	return _contacts.blast_enemies(center, radius, slot)


func active_enemy_count() -> int:
	return enemies.size()


func active_shot_count() -> int:
	return shots.size()


func nearest_alive_player_position(from: Vector2) -> Vector2:
	var best := from
	var best_distance := INF
	for slot: int in players.keys():
		var player := players[slot] as Player
		if player == null or not is_instance_valid(player) or player.is_downed():
			continue
		var distance := grid.nearest_distance(from, player.global_position) if grid != null else from.distance_to(player.global_position)
		if distance < best_distance:
			best_distance = distance
			best = player.global_position
	return best


## Deactivates and removes one enemy shot (after it hurt someone, for example).
func remove_shot(shot: EnemyShot) -> void:
	_contacts.remove_shot(shot)

# --- Goals -----------------------------------------------------------------

func set_goal_placements(placements: Array[GoalPlacement]) -> void:
	_contacts.set_goal_placements(placements)


func set_goal_wave(wave_number: int) -> void:
	_contacts.set_goal_wave(wave_number)


func set_scoreboard(cell: Vector2i, accent: Color = Color(1.0, 0.82, 0.35, 1.0)) -> void:
	_contacts.set_scoreboard(cell, accent)


func set_score(value: int) -> void:
	_contacts.set_score(value)

# --- Contacts resolved every physics tick ----------------------------------

func _physics_process(delta: float) -> void:
	if not _built:
		return
	if grid != null:
		grid.advance(delta)
		if arena_view != null:
			arena_view.set_timed_phase(grid.timed_extended(), grid.timed_glowing())
	feedback.set_player_count(players.size())
	poll_inputs()
	tick_pending(delta)
	_contacts.update_targets()
	_contacts.resolve_stomp_contacts()
	_contacts.resolve_ball_enemy_contacts()
	_contacts.resolve_enemy_hazards()
	_contacts.resolve_goal_contacts()
	_contacts.resolve_zone_contacts()
	_contacts.resolve_shot_ball_contacts()
	_contacts.clamp_balls()


# --- Input, aim assist and pending timers (StageFlow) -----------------------

func poll_inputs() -> void:
	if _flow != null:
		_flow.poll_inputs()


func current_aim_assist() -> float:
	return _flow.current_aim_assist() if _flow != null else 0.0


func schedule(delay: float, callback: Callable) -> void:
	if _flow != null:
		_flow.schedule(delay, callback)


func tick_pending(delta: float) -> void:
	if _flow != null:
		_flow.tick_pending(delta)


func clear_pending() -> void:
	if _flow != null:
		_flow.clear_pending()


func pending_count() -> int:
	return _flow.pending_count() if _flow != null else 0


# --- Tuning, debug, teardown -----------------------------------------------

func apply_profile(new_profile: TuningProfile) -> void:
	profile = new_profile
	if profile == null:
		return
	profile.ensure_valid()
	camera.set_feedback(profile.feedback)
	hit_stop.configure(profile.feedback)
	audio.configure(profile.feedback)
	debug_shapes.setup(profile.feedback)
	feedback.apply_tune(profile.feedback, profile.player)
	for slot: int in players.keys():
		var player := players[slot] as Player
		if player != null and is_instance_valid(player):
			player.apply_tune(profile.player, profile.ball)
	for ball in balls:
		if ball != null and is_instance_valid(ball):
			ball.apply_tune(profile.ball)
	for enemy: Enemy in enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.nudge_tune = profile.enemy
	if input_hub != null:
		input_hub.set_max_players(profile.round_tune.max_players)


## Adds extra debug_circles() nodes to the debug overlay shapes.
func set_extra_debug(extra: Array) -> void:
	_debug.set_extra_debug(extra)


func debug_lines() -> PackedStringArray:
	return _debug.lines()

func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Engine.time_scale = 1.0
