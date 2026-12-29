extends RefCounted
## Authors the default tuning profile and its presets under core/tuning/data.

const AuthorIO := preload("res://tools/authoring/author-io.gd")
const DEFAULT_PATH := "res://core/tuning/data/kickback-default.tres"
const PRESET_DIR := "res://core/tuning/data/presets"


func run() -> bool:
	var base := TuningProfile.new()
	base.ensure_valid()
	base.round_tune.random_seed = 0
	base.round_tune.round_time = 100.0
	base.round_tune.target_quota = 12
	base.round_tune.active_targets = 3
	base.enemy.max_active = 3
	base.enemy.respawn_time = 4.0
	base.enemy.initial_spawn_delay = 1.5
	if not _save(base, DEFAULT_PATH):
		return false

	# Snappy: faster runner, stronger gravity and jump, rocket dash, livelier ball.
	var snappy := base.duplicate(true) as TuningProfile
	snappy.player.max_speed = 320.0
	snappy.player.ground_accel = 3200.0
	snappy.player.gravity = 1400.0
	snappy.player.jump_velocity = -560.0
	snappy.player.dash_speed = 640.0
	snappy.ball.gravity_scale = 1.1
	snappy.ball.restitution = 0.8
	snappy.round_tune.active_targets = 4
	if not _save(snappy, "%s/snappy.tres" % PRESET_DIR):
		return false

	# Cozy: slower runner, gentler gravity and jump, relaxed dash, floatier ball.
	var cozy := base.duplicate(true) as TuningProfile
	cozy.player.max_speed = 205.0
	cozy.player.gravity = 1050.0
	cozy.player.jump_velocity = -480.0
	cozy.player.dash_speed = 480.0
	cozy.player.wall_slide_speed = 80.0
	cozy.ball.gravity_scale = 0.86
	cozy.round_tune.round_time = 130.0
	cozy.enemy.max_active = 2
	cozy.feedback.shake_from_hurt = 0.25
	if not _save(cozy, "%s/cozy.tres" % PRESET_DIR):
		return false

	var classic := base.duplicate(true) as TuningProfile
	classic.player.look = PlayerTune.Look.CLASSIC
	classic.player.body_size = GameSizes.PLAYER_CLASSIC_SIZE
	classic.player.body_radius = GameSizes.PLAYER_CLASSIC_BODY_RADIUS
	classic.player.air_jumps = 0
	classic.player.wall_cling_enabled = false
	classic.player.air_dash_enabled = false
	classic.player.max_air_dashes = 0
	classic.player.colors = [Color(1.0, 0.435, 0.38, 1.0), Color(0.133, 0.78, 0.72, 1.0)]
	if not _save(classic, "%s/classic.tres" % PRESET_DIR):
		return false
	print("tuning: default + snappy, cozy, classic presets")
	return true


func _save(resource: Resource, path: String) -> bool:
	return AuthorIO.save(resource, path)
