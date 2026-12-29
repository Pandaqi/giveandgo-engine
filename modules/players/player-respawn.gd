class_name PlayerRespawn
extends RefCounted
## Life-cycle state for one player: round reset, losing a life (short
## respawn), getting downed, reviving and dropping a held ball. Split out of
## Player to keep both files small; reads and writes the player's fields.

var player: Player


func _init(owner_player: Player) -> void:
	player = owner_player


func reset_for_round(spawn_position: Vector2) -> void:
	drop_held_ball()
	player._ball_play.cancel_aim()
	player.frozen = false
	player.downed = false
	player.respawning = false
	player.shield = 0
	player.boost_left = 0.0
	player.invulnerable_left = 0.0
	player.dash_invulnerable_left = 0.0
	player.global_position = TileMover.wrap_point(player.grid, spawn_position)
	WrapSnap.reset(player)
	player._prev_position = player.global_position
	player.velocity = Vector2.ZERO
	player.intent.clear()
	player.facing = 1.0
	player._on_floor = false
	player._wall_dir = 0
	if player.tune != null:
		player._air_jumps_left = player.tune.air_jumps
		player._dashes_left = player.tune.max_air_dashes
	player._coyote_left = 0.0
	player._jump_buffer_left = 0.0
	player._jump_cut_available = false
	player._dash_left = 0.0
	player._air_cancel_left = 0.0
	player._dash_cd_left = 0.0
	player._dash_grace_left = 0.0
	player._wall_stick_left = 0.0
	player._aim_direction = Vector2.RIGHT
	for flag: String in ["did_move", "did_jump", "did_double_jump", "did_wall_jump", "did_dash", "did_kick", "did_catch", "did_aim", "did_throw", "did_stomp"]:
		player.set(flag, false)
	if player._visuals != null:
		player._visuals.set_shield(0)
		player._visuals.set_boosted(false)
		player._visuals.set_invulnerable(false)
		player._visuals.on_spawn()


## Knockback away from a damage source: sideways speed, upward pop, no dash.
func apply_knockback(source_position: Vector2) -> void:
	var tune := player.tune
	if tune == null:
		return
	var away := 1.0
	if player.grid != null:
		var delta := player.grid.nearest_delta(source_position, player.global_position)
		away = signf(delta.x) if absf(delta.x) > 0.01 else -signf(source_position.x - player.global_position.x)
	else:
		away = signf(player.global_position.x - source_position.x)
	if away == 0.0:
		away = 1.0
	player.velocity = Vector2(away * tune.hurt_knockback_x, tune.hurt_knockback_y)
	player._on_floor = false
	player._dash_left = 0.0
	player._dash_grace_left = 0.0
	player._wall_dir = 0
	if player._visuals != null:
		player._visuals.on_hurt()


## Landing on a floor or a bouncy pad: pad launch, landing feel, land events.
func handle_floor_contact(on_floor_before: bool, fall_speed_before: float, result: MoveResult) -> void:
	if result.hit_y <= 0:
		return
	if result.surface == TileKind.Kind.BOUNCY and player.ball_tune != null:
		player.velocity.y = -player.ball_tune.pad_player_boost
		player._jump_cut_available = false
		player._on_floor = false
		if player._visuals != null:
			player._visuals.on_jump()
		player.pad_bounced.emit(player.slot, player.global_position)
		return
	if on_floor_before:
		return
	if player._visuals != null:
		player._visuals.on_land(fall_speed_before)
	if player.tune != null and fall_speed_before >= player.tune.landing_speed_threshold:
		player.landed.emit(player.slot, fall_speed_before, player.global_position)


## Head stomp bounce: kicks the player back up after landing on a monster.
func bounce_from_stomp() -> void:
	var tune := player.tune
	if tune == null:
		return
	player.velocity.y = tune.stomp_bounce_velocity
	player._on_floor = false
	player._jump_cut_available = false
	player.dash_invulnerable_left = maxf(player.dash_invulnerable_left, tune.stomp_invulnerability_time)
	if player._visuals != null:
		player._visuals.on_jump()


## Losing a life starts a short respawn: the player vanishes, then comes back
## in the same spot with a blast and brief invulnerability.
func begin_respawn() -> void:
	drop_held_ball()
	player._ball_play.cancel_aim()
	player.respawning = true
	player.velocity = Vector2.ZERO
	player.shield = 0
	player.boost_left = 0.0
	player._holding = false
	player._dash_left = 0.0
	player._dash_grace_left = 0.0
	player._wall_dir = 0
	if player._visuals != null:
		player._visuals.set_shield(0)
		player._visuals.set_boosted(false)
		player._visuals.set_invulnerable(false)
		player._visuals.visible = false


func set_downed() -> void:
	drop_held_ball()
	player._ball_play.cancel_aim()
	player.downed = true
	player.respawning = false
	player.velocity = Vector2.ZERO
	player.shield = 0
	player.boost_left = 0.0
	player._holding = false
	player._dash_left = 0.0
	player._dash_grace_left = 0.0
	if player._visuals != null:
		player._visuals.set_shield(0)
		player._visuals.set_boosted(false)
		player._visuals.visible = false


func revive_at(spawn_position: Vector2, invulnerability: float) -> void:
	player.downed = false
	player.respawning = false
	player.global_position = TileMover.wrap_point(player.grid, spawn_position)
	WrapSnap.reset(player)
	player._prev_position = player.global_position
	player.velocity = Vector2.ZERO
	player._on_floor = false
	player._wall_dir = 0
	player._dash_left = 0.0
	player._air_cancel_left = 0.0
	player._dash_grace_left = 0.0
	if player.tune != null:
		player._air_jumps_left = player.tune.air_jumps
		player._dashes_left = player.tune.max_air_dashes
	player.invulnerable_left = invulnerability
	if player._visuals != null:
		player._visuals.visible = true
		player._visuals.on_spawn()


## Lets go of every held ball (downed, respawn, round reset).
func drop_held_ball() -> void:
	for ball in player._held_balls:
		if ball != null and is_instance_valid(ball) and ball.is_held():
			ball.force_release(ball.anchor_node())
	player._held_balls.clear()
	player.sync_holding()
