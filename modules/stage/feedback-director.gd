class_name FeedbackDirector
extends RefCounted
## Turns gameplay events into sound, particles, camera shake, hit-stop and
## floating popups. Every number, colour and offset it uses comes from
## FeedbackTune / PlayerTune, so feel can be tuned live and per preset.
## Player kick = automatic body kick; catch = dash through; throw = dash while holding.

var tune: FeedbackTune
var player_tune: PlayerTune
var fx_parent: Node
var camera: CameraRig
var hit_stop: HitStop
var audio: AudioDirector
var popup_sink: Callable = Callable()
var rng := RandomNumberGenerator.new()
## Settings screen: multiplies every shake amount (0 = no shake, 1 = normal).
var shake_scale: float = 1.0
## Settings screen: when false no on-field popup text is shown at all.
var popups_enabled: bool = true
## Settings screen: multiplies every screen flash opacity (0 = no flash, 1 = normal).
var flash_scale: float = 1.0
var _flash_rect: ColorRect
var _flash_tween: Tween

## Crowd scale: in multiplayer every shake is damped so the actions of other
## players do not disorient the team (1 player = 1.0).
## Shake multiplier by player count (index 0 = one player, 3 = four or more).
const CROWD_SHAKE_SCALE: Array[float] = [1.0, 0.65, 0.52, 0.45]
var _player_count: int = 1


func setup(fx_node: Node, camera_rig: CameraRig, stop: HitStop, audio_director: AudioDirector, feedback: FeedbackTune, player: PlayerTune) -> void:
	fx_parent = fx_node
	camera = camera_rig
	hit_stop = stop
	audio = audio_director
	tune = feedback
	player_tune = player
	rng.seed = 13579
	var layer := CanvasLayer.new()
	layer.name = "FlashLayer"
	layer.layer = 20
	fx_node.add_child(layer)
	_flash_rect = ColorRect.new()
	_flash_rect.name = "ScreenFlash"
	_flash_rect.size = Vector2(1280.0, 720.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	layer.add_child(_flash_rect)


func apply_tune(feedback: FeedbackTune, player: PlayerTune) -> void:
	tune = feedback
	player_tune = player


func jitter() -> float:
	if tune == null or tune.pitch_jitter <= 0.0:
		return 1.0
	return 1.0 + rng.randf_range(-tune.pitch_jitter, tune.pitch_jitter)


func color_for_slot(slot: int) -> Color:
	if player_tune == null:
		return Color.WHITE
	return player_tune.color_for_slot(maxi(slot, 0))


## Number of players in the level/round right now (drives the crowd shake scale).
func set_player_count(count: int) -> void:
	_player_count = clampi(count, 1, 4)


func crowd_shake_scale() -> float:
	return CROWD_SHAKE_SCALE[clampi(_player_count, 1, 4) - 1]


func popup(world_position: Vector2, text: String, color: Color, offset: Vector2 = Vector2.INF) -> void:
	if not popups_enabled:
		return
	if popup_sink.is_valid():
		var used := offset
		if used == Vector2.INF:
			used = tune.popup_default_offset if tune != null else Vector2(0.0, -36.0)
		popup_sink.call(world_position + used, text, color)


func burst(kind: Fx.Kind, position: Vector2, color: Color, amount: int, speed: float, lifetime: float, gravity: float = 0.0, spread: float = 180.0) -> void:
	Fx.burst(fx_parent, kind, position, color, amount, speed, lifetime, gravity, spread)


func ring(position: Vector2, color: Color, radius: float, duration: float) -> void:
	Fx.ring(fx_parent, position, color, radius, duration)


func shake(amount: float, punch: bool = false) -> void:
	if camera == null or shake_scale <= 0.0:
		return
	camera.add_trauma(amount * shake_scale * crowd_shake_scale())
	if punch:
		camera.punch()


## Brief full-screen colour flash, scaled by the Screen flash setting.
func flash(color: Color, strength: float = 0.3, duration: float = 0.24) -> void:
	if _flash_rect == null or flash_scale <= 0.001 or strength <= 0.0:
		return
	_flash_rect.color = Color(color.r, color.g, color.b, clampf(strength * flash_scale, 0.0, 1.0))
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = _flash_rect.create_tween()
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, duration)


## Current flash overlay opacity (0 when no flash is running).
func flash_alpha() -> float:
	return _flash_rect.color.a if _flash_rect != null else 0.0


# --- Players ---------------------------------------------------------------

func player_jumped(_slot: int, position: Vector2, kind: StringName) -> void:
	if tune == null:
		return
	audio.play(Sfx.JUMP, tune.sfx_jump_db, jitter() * (tune.air_jump_pitch if kind == &"air" else 1.0))
	if kind == &"wall":
		audio.play(Sfx.WALL_JUMP, tune.sfx_wall_jump_db, jitter() * tune.wall_jump_pitch)
	burst(Fx.Kind.DOT, position + Vector2(0.0, 16.0), tune.dust_color, tune.jump_dust_count, tune.jump_dust_speed, tune.jump_dust_life, tune.jump_dust_gravity)


func player_landed(_slot: int, impact_speed: float, position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.LAND, clampf(tune.sfx_land_db - tune.land_db_min_drop + impact_speed / tune.land_db_ramp_div, tune.sfx_land_db - tune.land_db_min_drop, tune.sfx_land_db + tune.land_db_max_gain), jitter())
	burst(Fx.Kind.DOT, position + Vector2(0.0, 16.0), tune.dust_color, tune.land_dust_count, minf(impact_speed * tune.land_dust_speed_scale, tune.land_dust_speed_cap), tune.land_dust_life, tune.land_dust_gravity)
	if impact_speed > tune.land_shake_speed:
		shake(tune.shake_from_bounce * tune.land_shake_scale)


func player_kicked(slot: int, position: Vector2) -> void:
	if tune == null:
		return
	var color := color_for_slot(slot)
	audio.play(Sfx.KICK, tune.sfx_kick_db, jitter())
	burst(Fx.Kind.DOT, position, color, tune.kick_dust_count, tune.kick_dust_speed, tune.kick_dust_life, tune.kick_dust_gravity, 180.0)
	ring(position, color, tune.kick_ring_radius, tune.kick_ring_time)
	shake(tune.shake_from_kick)


func player_caught(slot: int, position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.CATCH, tune.sfx_catch_db, jitter())
	burst(Fx.Kind.DOT, position, color_for_slot(slot), tune.catch_dust_count, tune.catch_dust_speed, tune.catch_dust_life, tune.catch_dust_gravity)


func player_threw(slot: int, position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.THROW, tune.sfx_throw_db, jitter())
	burst(Fx.Kind.DOT, position, color_for_slot(slot), tune.throw_dust_count, tune.throw_dust_speed, tune.throw_dust_life, 0.0)
	shake(tune.shake_from_kick)


func player_pad_bounced(slot: int, position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.PAD, tune.sfx_pad_db - tune.pad_player_db_sub, jitter())
	burst(Fx.Kind.STAR, position, color_for_slot(slot), tune.pad_star_count, tune.pad_player_speed, tune.pad_player_life, tune.pad_player_gravity)


func player_dashed(slot: int, position: Vector2, direction: Vector2) -> void:
	if tune == null:
		return
	var color := color_for_slot(slot)
	audio.play(Sfx.DASH, tune.sfx_dash_db, jitter())
	ring(position, color, tune.dash_ring_radius, tune.dash_ring_time)
	burst(Fx.Kind.DOT, position - direction * tune.dash_trail_offset, color, tune.dash_trail_count, tune.dash_trail_speed, tune.dash_trail_life, 0.0, tune.dash_trail_spread)


func player_hit(slot: int, position: Vector2, absorbed: bool) -> void:
	if tune == null:
		return
	var color := color_for_slot(slot)
	if absorbed:
		audio.play(Sfx.CLANK, tune.sfx_clank_db, jitter() * tune.clank_pitch)
		ring(position, tune.absorb_color, tune.absorb_ring_radius, tune.absorb_ring_time)
		popup(position, "BLOCKED", tune.absorb_color, tune.popup_absorb_offset)
	else:
		audio.play(Sfx.HURT, tune.sfx_hurt_db, jitter())
		burst(Fx.Kind.DOT, position, color, tune.hurt_burst_count, tune.hurt_burst_speed, tune.hurt_burst_life, tune.hurt_burst_gravity)
		ring(position, color, tune.hurt_ring_radius, tune.hurt_ring_time)
		flash(Color(1.0, 0.42, 0.42), 0.2)
		shake(tune.shake_from_hurt, true)
		hit_stop.trigger(tune.player_hitstop)


func player_downed(slot: int, position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.TIME_UP, tune.sfx_time_up_db, tune.downed_pitch)
	popup(position, "P%d DOWN!" % (slot + 1), tune.downed_color, tune.popup_downed_offset)


func player_revived(slot: int, position: Vector2) -> void:
	if tune == null:
		return
	var color := color_for_slot(slot)
	ring(position, color, tune.spawn_ring_radius, tune.revive_ring_time)
	audio.play(Sfx.BOON, tune.sfx_boon_db, jitter())
	popup(position, "P%d BACK!" % (slot + 1), color, tune.popup_revive_offset)


## Respawn burst: a bright ring and star burst in the player's colour.
func player_respawned(slot: int, position: Vector2, radius: float) -> void:
	if tune == null:
		return
	var color := color_for_slot(slot)
	ring(position, color, tune.spawn_ring_radius, tune.spawn_ring_time)
	ring(position, Color(1.0, 0.98, 0.86, 0.9), radius, tune.spawn_ring_time * 1.4)
	burst(Fx.Kind.STAR, position, color, tune.spawn_star_count, tune.spawn_star_speed * 1.4, tune.spawn_star_life, tune.spawn_star_gravity)
	audio.play(Sfx.BOON, tune.sfx_boon_db, jitter())


func player_joined(slot: int, position: Vector2) -> void:
	if tune == null:
		return
	var color := color_for_slot(slot)
	ring(position, color, tune.spawn_ring_radius, tune.spawn_ring_time)
	burst(Fx.Kind.STAR, position, color, tune.spawn_star_count, tune.spawn_star_speed, tune.spawn_star_life, tune.spawn_star_gravity)
	audio.play(Sfx.JOIN, tune.sfx_join_db, jitter())


func player_left(slot: int, position: Vector2, in_round: bool) -> void:
	if tune == null:
		return
	var color := color_for_slot(slot)
	burst(Fx.Kind.DOT, position, color, tune.leave_burst_count, tune.leave_burst_speed, tune.leave_burst_life, tune.leave_burst_gravity)
	audio.play(Sfx.JOIN, tune.sfx_join_db - tune.leave_db_sub, jitter() * tune.leave_pitch)
	if in_round:
		popup(position, "P%d LEFT" % (slot + 1), color, tune.popup_left_offset)


# --- Balls -----------------------------------------------------------------

func ball_bounced(_normal: Vector2, impact_speed: float, surface: int, position: Vector2) -> void:
	if tune == null:
		return
	if surface != TileKind.Kind.BOUNCY:
		var pitch := clampf(tune.bounce_pitch_base + impact_speed / tune.bounce_pitch_div, tune.bounce_pitch_min, tune.bounce_pitch_max)
		audio.play(Sfx.BOUNCE, tune.sfx_bounce_db + minf(impact_speed / tune.bounce_db_ramp_div, tune.bounce_db_max_gain), pitch * jitter())
	if impact_speed >= tune.bounce_dust_min_speed:
		burst(Fx.Kind.DOT, position, tune.bounce_dust_color, tune.bounce_dust_count, minf(impact_speed * tune.bounce_dust_speed_scale, tune.bounce_dust_speed_cap), tune.bounce_dust_life, tune.bounce_dust_gravity)
		shake(tune.shake_from_bounce * clampf(impact_speed / tune.bounce_shake_div, tune.bounce_shake_min, 1.0))


func ball_pad_boosted(position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.PAD, tune.sfx_pad_db, jitter())
	ring(position, tune.pad_burst_color, tune.pad_ring_radius, tune.pad_ring_time)
	burst(Fx.Kind.STAR, position, tune.pad_burst_color, tune.pad_star_count, tune.pad_ball_speed, tune.pad_ball_life, tune.pad_ball_gravity)
	shake(tune.shake_from_bounce * tune.pad_boost_shake_scale)


# --- Enemies ---------------------------------------------------------------

func enemy_spawned(enemy: Enemy, position: Vector2) -> void:
	if tune == null or enemy == null or enemy.spec == null:
		return
	ring(position, enemy.spec.color, tune.enemy_spawn_ring_radius, tune.enemy_spawn_ring_time)


func enemy_defeated(enemy: Enemy, _slot: int, position: Vector2) -> void:
	if tune == null or enemy == null or enemy.spec == null:
		return
	var color := enemy.spec.color
	burst(Fx.Kind.STAR, position, color, tune.enemy_burst_star_count, tune.enemy_burst_speed, tune.enemy_star_life, tune.enemy_star_gravity)
	burst(Fx.Kind.DOT, position, tune.enemy_dot_color, tune.enemy_burst_dot_count, tune.enemy_burst_speed * tune.enemy_dot_speed_scale, tune.enemy_dot_life, tune.enemy_dot_gravity)
	ring(position, color, tune.enemy_ring_radius, tune.enemy_ring_time)
	audio.play(Sfx.SPLAT, tune.sfx_splat_db, jitter())
	hit_stop.trigger(tune.enemy_hitstop)
	shake(tune.shake_from_splat)


func enemy_damaged(enemy: Enemy, position: Vector2) -> void:
	if tune == null or enemy == null or enemy.spec == null:
		return
	audio.play(Sfx.CLANK, tune.sfx_clank_db, jitter() * tune.damage_clank_pitch)
	burst(Fx.Kind.STAR, position, enemy.spec.color, tune.damage_star_count, tune.damage_star_speed, tune.damage_star_life, tune.damage_star_gravity)
	ring(position, tune.damage_ring_color, tune.damage_ring_radius, tune.damage_ring_time)
	hit_stop.trigger(tune.enemy_hitstop * tune.damage_hitstop_scale)
	shake(tune.shake_from_splat * tune.damage_shake_scale)


func enemy_deflected(enemy: Enemy, position: Vector2) -> void:
	if tune == null or enemy == null or enemy.spec == null:
		return
	audio.play(Sfx.BOUNCE, tune.sfx_bounce_db - tune.deflect_db_sub, jitter() * tune.deflect_pitch)
	burst(Fx.Kind.DOT, position, enemy.spec.color, tune.enemy_deflect_count, tune.deflect_dust_speed, tune.deflect_dust_life, tune.deflect_dust_gravity)


## A ball shoved a monster instead of splatting it: a soft thud, a small
## ring in the monster's colour and a puff of dust at its feet.
func enemy_nudged(enemy: Enemy, position: Vector2) -> void:
	if tune == null or enemy == null or enemy.spec == null:
		return
	audio.play(Sfx.BOUNCE, tune.sfx_bounce_db - tune.deflect_db_sub, jitter() * tune.deflect_pitch)
	burst(Fx.Kind.DOT, position + Vector2(0.0, 10.0), enemy.spec.color, tune.enemy_deflect_count, tune.deflect_dust_speed * 0.8, tune.deflect_dust_life, tune.deflect_dust_gravity)
	ring(position, enemy.spec.color, tune.damage_ring_radius * 0.7, tune.damage_ring_time * 0.8)


func enemy_shot_fired(_position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.SHOOT, tune.sfx_shoot_db, jitter())


func shot_destroyed(position: Vector2, color: Color) -> void:
	if tune == null:
		return
	burst(Fx.Kind.DOT, position, color, tune.shot_burst_count, tune.shot_burst_speed, tune.shot_burst_life, 0.0)


# --- Goals and run events --------------------------------------------------

func goal_triggered(spec: GoalSpec, position: Vector2) -> void:
	if tune == null or spec == null:
		return
	audio.play(Sfx.GOAL, tune.sfx_goal_db, jitter())
	ring(position, spec.color, tune.goal_ring_radius, tune.goal_ring_time)
	burst(Fx.Kind.STAR, position, spec.color, tune.goal_burst_count, tune.goal_burst_speed, tune.goal_burst_life, tune.goal_burst_gravity)
	shake(tune.shake_from_goal, true)
	hit_stop.trigger(tune.goal_hitstop)


func boon_granted(spec: GoalSpec, position: Vector2) -> void:
	if tune == null or spec == null:
		return
	audio.play(Sfx.BOON, tune.sfx_boon_db, jitter())
	popup(position, "%s!" % spec.label, spec.color, tune.popup_goal_offset)


## Wave call-out sound and ring. The banner text itself is drawn by the mode
## HUD (`CampaignHud.show_banner`), so no popup is added here.
func wave_started(_wave_number: int, _total: int, position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.WAVE, tune.sfx_wave_db, jitter())
	ring(position, tune.wave_ring_color, tune.wave_ring_radius, tune.wave_ring_time)


func wave_cleared(position: Vector2) -> void:
	if tune == null:
		return
	audio.play(Sfx.WAVE_CLEAR, tune.sfx_wave_clear_db, jitter())
	confetti_burst(position, tune.wave_color)
	flash(Color(1.0, 0.94, 0.78), 0.1, 0.2)
	shake(tune.shake_from_wave, true)


func confetti_burst(position: Vector2, color: Color) -> void:
	if tune == null:
		return
	burst(Fx.Kind.CONFETTI, position, color, tune.confetti_burst_count, tune.confetti_burst_speed, tune.confetti_life, tune.confetti_gravity, tune.confetti_spread)


## Schedules a series of random-colored confetti bursts around `center`.
## `schedule` is a Callable(delay: float, callback: Callable), usually GameStage.schedule.
func confetti_shower(schedule: Callable, center: Vector2, bursts: int, interval: float, spread: Vector2, random: RandomNumberGenerator) -> void:
	if tune == null:
		return
	for index in bursts:
		var offset := Vector2(random.randf_range(-spread.x, spread.x), random.randf_range(-spread.y, spread.y * 0.6))
		var color := Color.from_hsv(random.randf(), 0.62, 1.0)
		schedule.call(float(index) * interval, confetti_burst.bind(center + offset, color))


## Campaign stage-clear confetti around the arena center (numbers from FeedbackTune).
func victory_confetti(schedule: Callable, center: Vector2, random: RandomNumberGenerator) -> void:
	if tune == null:
		return
	confetti_shower(schedule, center, tune.victory_confetti_bursts, tune.victory_confetti_interval, tune.victory_confetti_spread, random)


## Arcade round-win confetti spread across the arena (ratios from FeedbackTune).
func arcade_confetti(schedule: Callable, arena_center: Vector2, arena_size: Vector2, random: RandomNumberGenerator) -> void:
	if tune == null:
		return
	var spread := Vector2(arena_size.x * tune.arcade_confetti_spread_ratio.x, arena_size.y * tune.arcade_confetti_spread_ratio.y)
	confetti_shower(schedule, arena_center, tune.arcade_confetti_bursts, tune.arcade_confetti_interval, spread, random)


func run_victory() -> void:
	if tune == null:
		return
	audio.play(Sfx.VICTORY, tune.sfx_victory_db, 1.0)
	flash(Color(1.0, 0.95, 0.7), 0.16, 0.35)
	shake(tune.shake_from_wave, true)


func run_game_over() -> void:
	if tune == null:
		return
	audio.play(Sfx.GAME_OVER, tune.sfx_game_over_db, 1.0)
	flash(Color(0.55, 0.16, 0.22), 0.26, 0.35)
	shake(tune.shake_from_hurt, true)


func run_started() -> void:
	if tune == null:
		return
	audio.play(Sfx.START, tune.sfx_start_db, 1.0)


func pause_opened() -> void:
	if tune != null:
		audio.play(Sfx.PAUSE, tune.sfx_pause_db, 1.0)
