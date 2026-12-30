extends RefCounted
## Authors data resources that stay data: ball types, monster types, bonus gate
## types and arena tile themes (rulesets and the mode catalog live in
## author-modes.gd).

const AuthorIO := preload("res://tools/authoring/author-io.gd")
const BALL_DIR := "res://modules/balls/specs"
const ENEMY_DIR := "res://modules/enemies/specs"
const GOAL_DIR := "res://modules/goals/specs"
## Gates are one tile in size: radius 16 fits a 32 px cell and sits grid-aligned.
const GATE_RADIUS := 16.0
const THEME_DIR := "res://modules/arenas/themes"
## One arena tile theme to author: folder name, display label, accent colour
## and category folder under THEME_DIR (classic regions, kitchen, sun).
class ThemeDef:
	extends RefCounted
	var name: String
	var label: String
	var accent: Color
	var group: String

	func _init(theme_name: String, theme_label: String, theme_accent: Color, theme_group: String = "classic") -> void:
		name = theme_name
		label = theme_label
		accent = theme_accent
		group = theme_group


static func _theme_defs() -> Array[ThemeDef]:
	return [
		ThemeDef.new("mossy-ruins", "Mossy Ruins", Color(1.0, 0.84, 0.36, 1.0)),
		ThemeDef.new("crystal-caverns", "Crystal Caverns", Color(0.55, 0.92, 1.0, 1.0)),
		ThemeDef.new("ember-keep", "Ember Keep", Color(1.0, 0.68, 0.35, 1.0)),
		ThemeDef.new("frozen-spire", "Frozen Spire", Color(0.72, 0.9, 1.0, 1.0)),
		ThemeDef.new("sky-citadel", "Sky Citadel", Color(1.0, 0.86, 0.55, 1.0)),
		ThemeDef.new("sunken-galleon", "Sunken Galleon", Color(0.49, 0.93, 0.85, 1.0)),
		ThemeDef.new("clockwork-foundry", "Clockwork Foundry", Color(1.0, 0.77, 0.35, 1.0)),
		ThemeDef.new("thornwood-canopy", "Thornwood Canopy", Color(1.0, 0.58, 0.28, 1.0)),
		ThemeDef.new("neon-rooftops", "Neon Rooftops", Color(1.0, 0.36, 0.72, 1.0)),
		ThemeDef.new("desert-caravan", "Desert Caravan", Color(0.35, 0.88, 0.82, 1.0)),
		ThemeDef.new("mosslight-bistro", "Mosslight Bistro", Color(1.0, 0.88, 0.5, 1.0), "kitchen"),
		ThemeDef.new("hearthspice-kitchen", "Hearthspice Kitchen", Color(1.0, 0.7, 0.4, 1.0), "kitchen"),
		ThemeDef.new("moonpetal-patisserie", "Moonpetal Patisserie", Color(1.0, 0.72, 0.9, 1.0), "kitchen"),
		ThemeDef.new("sun-temple", "Sun Temple", Color(1.0, 0.86, 0.4, 1.0), "sun"),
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
	# Boomerang Ball: flies out, then homes back to its thrower (Comeback! and the Lab).
	var boomerang := _ball(&"boomerang-ball", "Boomerang Ball", "Flies out, then homes back to the thrower. Catch the return to keep it and keep the chain alive.",
		Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.9, 0.5, 0.9), 1, 1.0, 1.0, 0.7, 0.0, 1.0, 0.9)
	boomerang.behavior = &"boomerang"
	boomerang.return_delay = 0.75
	boomerang.return_accel = 1900.0
	ok = _save(boomerang, "%s/boomerang-ball.tres" % BALL_DIR) and ok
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

	var grub := EnemySpec.new()
	grub.id = &"grub"
	grub.display_name = "Bramble Grub"
	grub.description = "A fast low crawler that turns at walls and spits slow bramble thorns at nearby players. One fast ball splats it."
	grub.behavior = &"grub"
	grub.sprite = _texture("res://modules/enemies/art/grub.png")
	grub.sprite_offset = Vector2(0.0, -1.0)
	grub.frame_count = 4
	grub.animate_fps = 9.0
	grub.color = Color(0.62, 0.85, 0.42, 1.0)
	grub.body_size = Vector2(34.0, 22.0)
	grub.body_radius = 18.0
	grub.max_health = 1
	grub.min_hit_speed = 360.0
	grub.nudge_scale = 1.1
	grub.contact_hurts = true
	grub.score = 40
	grub.splat_ball_retain = 0.95
	grub.mobility = EnemySpec.Mobility.PATROLLER
	grub.move_speed = 105.0
	grub.accel = 900.0
	grub.gravity = 1450.0
	grub.max_fall_speed = 860.0
	grub.aggro_range = 190.0
	grub.aggro_height = 72.0
	grub.shot_interval = 3.2
	grub.shot_speed = 195.0
	grub.shot_radius = 8.0
	grub.shot_lifetime = 3.2
	grub.shot_color = Color(0.62, 0.95, 0.42, 1.0)
	grub.deflect_speed = 200.0
	grub.deflect_retain = 0.5
	grub.deflect_upward = 70.0
	grub.deflect_cooldown = 0.45
	ok = _save(grub, "%s/grub.tres" % ENEMY_DIR) and ok

	var mole := EnemySpec.new()
	mole.id = &"mole"
	mole.display_name = "Digger Mole"
	mole.description = "Walks its platform, then curls up and rolls at a nearby player on its level. Two fast hits crack it; jump over the roll or stomp it."
	mole.behavior = &"mole"
	mole.sprite = _texture("res://modules/enemies/art/mole.png")
	mole.sprite_offset = Vector2(0.0, -1.0)
	mole.frame_count = 4
	mole.animate_fps = 6.0
	mole.color = Color(0.86, 0.66, 0.46, 1.0)
	mole.body_size = Vector2(36.0, 26.0)
	mole.body_radius = 19.0
	mole.max_health = 2
	mole.min_hit_speed = 340.0
	mole.nudge_scale = 0.75
	mole.contact_hurts = true
	mole.score = 55
	mole.splat_ball_retain = 0.85
	mole.mobility = EnemySpec.Mobility.PATROLLER
	mole.move_speed = 85.0
	mole.accel = 850.0
	mole.gravity = 1450.0
	mole.max_fall_speed = 860.0
	mole.aggro_range = 170.0
	mole.aggro_height = 56.0
	mole.lunge_speed = 250.0
	mole.lunge_time = 0.6
	mole.lunge_count = 1
	mole.lunge_cooldown = 2.2
	mole.deflect_speed = 230.0
	mole.deflect_retain = 0.45
	mole.deflect_upward = 80.0
	mole.deflect_cooldown = 0.45
	ok = _save(mole, "%s/mole.tres" % ENEMY_DIR) and ok

	var crow := EnemySpec.new()
	crow.id = &"crow"
	crow.display_name = "Storm Crow"
	crow.description = "A storm-dark flyer that drifts toward players and makes two quick dash lunges in a row at a nearby one. One fast ball pops it."
	crow.behavior = &"crow"
	crow.sprite = _texture("res://modules/enemies/art/crow.png")
	crow.sprite_offset = Vector2(0.0, 0.0)
	crow.frame_count = 4
	crow.animate_fps = 11.0
	crow.color = Color(0.52, 0.6, 0.86, 1.0)
	crow.body_size = Vector2(32.0, 24.0)
	crow.body_radius = 17.0
	crow.max_health = 1
	crow.min_hit_speed = 380.0
	crow.nudge_scale = 1.15
	crow.contact_hurts = true
	crow.score = 55
	crow.splat_ball_retain = 1.0
	crow.mobility = EnemySpec.Mobility.TARGETER
	crow.move_speed = 0.0
	crow.accel = 520.0
	crow.fly_speed = 72.0
	crow.fly_wobble = 16.0
	crow.fly_wobble_speed = 3.0
	crow.aggro_range = 190.0
	crow.aggro_height = 150.0
	crow.lunge_speed = 430.0
	crow.lunge_time = 0.16
	crow.lunge_count = 2
	crow.lunge_cooldown = 2.2
	crow.deflect_speed = 200.0
	crow.deflect_retain = 0.55
	crow.deflect_upward = 60.0
	crow.deflect_cooldown = 0.45
	ok = _save(crow, "%s/crow.tres" % ENEMY_DIR) and ok

	var wisp := EnemySpec.new()
	wisp.id = &"wisp"
	wisp.display_name = "Hush Wisp"
	wisp.description = "Floats toward players. It dodges the first fast ball sideways once, then dims while it recovers and can be hit normally."
	wisp.behavior = &"wisp"
	wisp.sprite = _texture("res://modules/enemies/art/wisp.png")
	wisp.sprite_offset = Vector2(0.0, 0.0)
	wisp.frame_count = 4
	wisp.animate_fps = 8.0
	wisp.color = Color(0.78, 0.74, 1.0, 1.0)
	wisp.body_size = Vector2(28.0, 30.0)
	wisp.body_radius = 16.0
	wisp.max_health = 1
	wisp.min_hit_speed = 380.0
	wisp.nudge_scale = 1.2
	wisp.contact_hurts = true
	wisp.score = 70
	wisp.splat_ball_retain = 1.0
	wisp.mobility = EnemySpec.Mobility.TARGETER
	wisp.move_speed = 0.0
	wisp.accel = 460.0
	wisp.fly_speed = 76.0
	wisp.fly_wobble = 24.0
	wisp.fly_wobble_speed = 2.8
	wisp.dodge_distance = 54.0
	wisp.dodge_cooldown = 2.4
	wisp.deflect_speed = 190.0
	wisp.deflect_retain = 0.55
	wisp.deflect_upward = 70.0
	wisp.deflect_cooldown = 0.45
	ok = _save(wisp, "%s/wisp.tres" % ENEMY_DIR) and ok

	var pod := EnemySpec.new()
	pod.id = &"pod"
	pod.display_name = "Puff Pod"
	pod.description = "Drifts toward players like a balloon, swells near one and bursts into a ring of thorns that hurts anyone close. Pop it from a distance or stomp it."
	pod.behavior = &"pod"
	pod.sprite = _texture("res://modules/enemies/art/pod.png")
	pod.sprite_offset = Vector2(0.0, 0.0)
	pod.frame_count = 4
	pod.animate_fps = 7.0
	pod.color = Color(1.0, 0.62, 0.72, 1.0)
	pod.body_size = Vector2(30.0, 30.0)
	pod.body_radius = 18.0
	pod.max_health = 1
	pod.min_hit_speed = 320.0
	pod.nudge_scale = 0.9
	pod.contact_hurts = true
	pod.score = 45
	pod.splat_ball_retain = 1.0
	pod.mobility = EnemySpec.Mobility.FLOATER
	pod.move_speed = 0.0
	pod.accel = 320.0
	pod.fly_speed = 62.0
	pod.fly_wobble = 14.0
	pod.fly_wobble_speed = 2.0
	pod.aggro_range = 150.0
	pod.aggro_height = 150.0
	pod.burst_trigger = 64.0
	pod.burst_swell = 0.75
	pod.burst_shots = 8
	pod.shot_speed = 235.0
	pod.shot_radius = 8.0
	pod.shot_lifetime = 0.42
	pod.shot_color = Color(1.0, 0.62, 0.72, 1.0)
	pod.deflect_speed = 220.0
	pod.deflect_retain = 0.5
	pod.deflect_upward = 80.0
	pod.deflect_cooldown = 0.45
	ok = _save(pod, "%s/pod.tres" % ENEMY_DIR) and ok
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
		var folder := "%s/%s/%s" % [THEME_DIR, def.group, def.name]
		var theme := TileTheme.new()
		theme.display_name = def.label
		theme.atlas = _texture("%s/atlas.png" % folder)
		theme.background = _texture("%s/background.png" % folder)
		theme.accent = def.accent
		if theme.atlas == null or theme.background == null:
			push_error("themes: missing art for %s (run tools/generate-assets.py and import first)" % def.name)
			return false
		ok = _save(theme, "%s/theme.tres" % folder) and ok
	return ok


func _texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _save(resource: Resource, path: String) -> bool:
	return AuthorIO.save(resource, path)
