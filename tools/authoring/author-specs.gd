extends RefCounted
## Authors data resources that stay data: ball types, monster types, bonus gate
## types and arena tile themes.

const AuthorIO := preload("res://tools/authoring/author-io.gd")
const BALL_DIR := "res://modules/balls/specs"
const ENEMY_DIR := "res://modules/enemies/specs"
const GOAL_DIR := "res://modules/goals/specs"
## Gates are one tile in size: radius 16 fits a 32 px cell and sits grid-aligned.
const GATE_RADIUS := 16.0
const THEME_DIR := "res://modules/arenas/themes"
## One arena tile theme to author: folder name, display label and accent colour.
class ThemeDef:
	extends RefCounted
	var name: String
	var label: String
	var accent: Color

	func _init(theme_name: String, theme_label: String, theme_accent: Color) -> void:
		name = theme_name
		label = theme_label
		accent = theme_accent


static func _theme_defs() -> Array[ThemeDef]:
	return [
		ThemeDef.new("mossy-ruins", "Mossy Ruins", Color(1.0, 0.84, 0.36, 1.0)),
		ThemeDef.new("crystal-caverns", "Crystal Caverns", Color(0.55, 0.92, 1.0, 1.0)),
		ThemeDef.new("ember-keep", "Ember Keep", Color(1.0, 0.68, 0.35, 1.0)),
		ThemeDef.new("frozen-spire", "Frozen Spire", Color(0.72, 0.9, 1.0, 1.0)),
		ThemeDef.new("sky-citadel", "Sky Citadel", Color(1.0, 0.86, 0.55, 1.0)),
	]


func run() -> bool:
	var ok := _balls()
	ok = _enemies() and ok
	ok = _goals() and ok
	ok = _themes() and ok
	return ok


func _balls() -> bool:
	var ok := _save(_ball(&"match-ball", "Match Ball", "Balanced all-rounder. One strong hit splats most monsters; slow hits shove them.",
		Color(1.0, 0.97, 0.9, 1.0), Color(1.0, 1.0, 1.0, 0.85), 1, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0), "%s/match-ball.tres" % BALL_DIR)
	ok = _save(_ball(&"heavy-ball", "Heavy Ball", "Slow, big and heavy. Deals 2 damage — it breaks armour twice as fast, and shoves monsters the hardest.",
		Color(0.93, 0.66, 0.36, 1.0), Color(1.0, 0.72, 0.36, 0.85), 2, 1.3, 0.86, 1.25, -0.12, 0.84, 1.4), "%s/heavy-ball.tres" % BALL_DIR) and ok
	ok = _save(_ball(&"blaze-ball", "Blaze Ball", "Small, fast and springy. Kicks like a rocket and loves bouncy pads; its light frame shoves less.",
		Color(1.0, 0.45, 0.3, 1.0), Color(1.0, 0.56, 0.2, 0.9), 1, 0.8, 1.18, 0.8, 0.1, 1.16, 0.85), "%s/blaze-ball.tres" % BALL_DIR) and ok
	return ok


func _ball(id: StringName, label: String, description: String, color: Color, trail: Color, damage: int,
		radius_scale: float, speed_scale: float, gravity_scale: float, restitution_add: float, kick_scale: float,
		nudge_multiplier: float) -> BallSpec:
	var spec := BallSpec.new()
	spec.id = id
	spec.display_name = label
	spec.description = description
	spec.color = color
	spec.trail_color = trail
	spec.damage = damage
	spec.radius_scale = radius_scale
	spec.speed_scale = speed_scale
	spec.gravity_scale = gravity_scale
	spec.restitution_add = restitution_add
	spec.kick_scale = kick_scale
	spec.nudge_multiplier = nudge_multiplier
	return spec


func _enemies() -> bool:
	var ok := true
	var slime := EnemySpec.new()
	slime.id = &"slime"
	slime.display_name = "Slime"
	slime.description = "Hops back and forth in one direction and turns at walls. It hops after a nearby player it can see. A fast ball splats it; a weak or slow ball shoves it instead — push it into spikes or into its neighbours."
	slime.behavior = &"slime"
	slime.sprite = _texture("res://modules/enemies/art/slime.png")
	slime.sprite_offset = Vector2(0.0, -1.0)
	slime.frame_count = 4
	slime.animate_fps = 7.0
	slime.color = Color(0.72, 0.5, 0.96, 1.0)
	slime.body_size = Vector2(34.0, 28.0)
	slime.body_radius = 20.0
	slime.max_health = 1
	slime.min_hit_speed = 420.0
	slime.nudge_scale = 1.0
	slime.contact_hurts = true
	slime.score = 25
	slime.splat_ball_retain = 0.9
	slime.move_speed = 100.0
	slime.accel = 800.0
	slime.gravity = 1450.0
	slime.max_fall_speed = 860.0
	slime.hop_velocity = -380.0
	slime.hop_interval_min = 1.4
	slime.hop_interval_max = 2.6
	slime.mobility = EnemySpec.Mobility.FALLER
	slime.escape_after_bumps = 3
	slime.escape_hop_velocity = -640.0
	slime.aggro_range = 150.0
	slime.aggro_height = 72.0
	slime.deflect_speed = 190.0
	slime.deflect_retain = 0.45
	slime.deflect_upward = 90.0
	slime.deflect_cooldown = 0.45
	ok = _save(slime, "%s/slime.tres" % ENEMY_DIR) and ok

	var bat := EnemySpec.new()
	bat.id = &"bat"
	bat.display_name = "Bat"
	bat.description = "Flutters straight through walls toward players. One fast ball pops it; a weak hit shoves it across the room."
	bat.behavior = &"bat"
	bat.sprite = _texture("res://modules/enemies/art/bat.png")
	bat.sprite_offset = Vector2(0.0, 0.0)
	bat.frame_count = 4
	bat.animate_fps = 10.0
	bat.color = Color(0.55, 0.72, 1.0, 1.0)
	bat.body_size = Vector2(30.0, 24.0)
	bat.body_radius = 16.0
	bat.max_health = 1
	bat.min_hit_speed = 380.0
	bat.nudge_scale = 1.15
	bat.contact_hurts = true
	bat.score = 35
	bat.splat_ball_retain = 1.0
	bat.mobility = EnemySpec.Mobility.TARGETER
	bat.move_speed = 100.0
	bat.accel = 460.0
	bat.fly_speed = 92.0
	bat.fly_wobble = 36.0
	bat.fly_wobble_speed = 3.4
	bat.deflect_speed = 180.0
	bat.deflect_retain = 0.6
	bat.deflect_upward = 60.0
	bat.deflect_cooldown = 0.45
	ok = _save(bat, "%s/bat.tres" % ENEMY_DIR) and ok

	var shellback := EnemySpec.new()
	shellback.id = &"shellback"
	shellback.display_name = "Shellback"
	shellback.description = "A slow armoured crawler. Patrols its platform, turns at walls and ledges, and turns toward a nearby player it can see. Fast balls chip its shell; a Heavy Ball deals double damage. Its armour shrugs off most shoves."
	shellback.behavior = &"shellback"
	shellback.sprite = _texture("res://modules/enemies/art/shellback.png")
	shellback.sprite_offset = Vector2(0.0, -2.0)
	shellback.frame_count = 4
	shellback.animate_fps = 5.0
	shellback.color = Color(0.9, 0.72, 0.5, 1.0)
	shellback.body_size = Vector2(40.0, 30.0)
	shellback.body_radius = 22.0
	shellback.max_health = 3
	shellback.min_hit_speed = 300.0
	shellback.nudge_scale = 0.45
	shellback.contact_hurts = true
	shellback.score = 60
	shellback.splat_ball_retain = 0.8
	shellback.mobility = EnemySpec.Mobility.PATROLLER
	shellback.move_speed = 70.0
	shellback.accel = 560.0
	shellback.aggro_range = 130.0
	shellback.aggro_height = 56.0
	shellback.gravity = 1450.0
	shellback.deflect_speed = 240.0
	shellback.deflect_retain = 0.4
	shellback.deflect_upward = 80.0
	shellback.deflect_cooldown = 0.45
	ok = _save(shellback, "%s/shellback.tres" % ENEMY_DIR) and ok

	var spitter := EnemySpec.new()
	spitter.id = &"spitter"
	spitter.display_name = "Spitter"
	spitter.description = "Rooted in place, it lobs slow orbs at the nearest player. One fast ball hit is enough; weak hits knock it about without uprooting it."
	spitter.behavior = &"spitter"
	spitter.sprite = _texture("res://modules/enemies/art/spitter.png")
	spitter.sprite_offset = Vector2(0.0, -3.0)
	spitter.frame_count = 4
	spitter.animate_fps = 6.0
	spitter.color = Color(0.62, 0.92, 0.48, 1.0)
	spitter.body_size = Vector2(32.0, 36.0)
	spitter.body_radius = 19.0
	spitter.max_health = 1
	spitter.min_hit_speed = 420.0
	spitter.nudge_scale = 1.0
	spitter.contact_hurts = true
	spitter.score = 45
	spitter.splat_ball_retain = 1.0
	spitter.mobility = EnemySpec.Mobility.ROOTED
	spitter.move_speed = 0.0
	spitter.accel = 900.0
	spitter.gravity = 1450.0
	spitter.deflect_speed = 200.0
	spitter.deflect_retain = 0.5
	spitter.deflect_upward = 70.0
	spitter.deflect_cooldown = 0.45
	spitter.shot_interval = 2.8
	spitter.shot_speed = 210.0
	spitter.shot_radius = 9.0
	spitter.shot_lifetime = 4.5
	spitter.shot_color = Color(1.0, 0.5, 0.22, 1.0)
	ok = _save(spitter, "%s/spitter.tres" % ENEMY_DIR) and ok
	return ok


func _goals() -> bool:
	var ok := true
	var speed := GoalSpec.new()
	speed.id = &"speed-gate"
	speed.boon = GoalSpec.Boon.SPEED
	speed.label = "SPEED UP"
	speed.description = "Everyone gets a speed and jump boost for a while."
	speed.color = Color(1.0, 0.82, 0.3, 1.0)
	speed.shape = GoalSpec.Shape.CIRCLE
	speed.radius = GATE_RADIUS
	speed.cooldown = 10.0
	speed.bonus_score = 50
	speed.boost_duration = 9.0
	ok = _save(speed, "%s/speed-gate.tres" % GOAL_DIR) and ok

	var ward := GoalSpec.new()
	ward.id = &"ward-gate"
	ward.boon = GoalSpec.Boon.SHIELD
	ward.label = "SHIELD"
	ward.description = "Blocks the next hit for every player."
	ward.color = Color(0.45, 0.9, 1.0, 1.0)
	ward.shape = GoalSpec.Shape.CIRCLE
	ward.radius = GATE_RADIUS
	ward.cooldown = 14.0
	ward.bonus_score = 75
	ward.shield_charges = 1
	ok = _save(ward, "%s/ward-gate.tres" % GOAL_DIR) and ok

	var extra := GoalSpec.new()
	extra.id = &"ball-gate"
	extra.boon = GoalSpec.Boon.EXTRA_BALL
	extra.label = "EXTRA BALL"
	extra.description = "Pops one more ball into the arena."
	extra.color = Color(1.0, 0.5, 0.68, 1.0)
	extra.shape = GoalSpec.Shape.SQUARE
	extra.radius = GATE_RADIUS
	extra.cooldown = 16.0
	extra.bonus_score = 60
	extra.extra_balls = 1
	ok = _save(extra, "%s/ball-gate.tres" % GOAL_DIR) and ok
	return ok


func _themes() -> bool:
	var ok := true
	for def in _theme_defs():
		var theme := TileTheme.new()
		theme.display_name = def.label
		theme.atlas = _texture("%s/%s/atlas.png" % [THEME_DIR, def.name])
		theme.background = _texture("%s/%s/background.png" % [THEME_DIR, def.name])
		theme.accent = def.accent
		if theme.atlas == null or theme.background == null:
			push_error("themes: missing art for %s (run tools/generate-assets.py and import first)" % def.name)
			return false
		ok = _save(theme, "%s/%s/theme.tres" % [THEME_DIR, def.name]) and ok
	return ok


func _texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _save(resource: Resource, path: String) -> bool:
	return AuthorIO.save(resource, path)
