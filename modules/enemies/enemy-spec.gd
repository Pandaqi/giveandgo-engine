class_name EnemySpec
extends Resource
## Data for one monster type. Shared stats live here (data); the matching
## behavior script (modules/enemies/behaviors) gives each type its own feel.

@export var id: StringName = &"slime"
@export var display_name: String = "Slime"
@export var description: String = ""
@export var behavior: StringName = &"slime"
## How the never-stuck probe checks this monster (see EnemyStuckProbe).
enum Mobility { FALLER, FLOATER, PATROLLER, TARGETER, ROOTED }
@export var mobility: Mobility = Mobility.FALLER

@export_group("Look")
@export var sprite: Texture2D
@export var sprite_offset: Vector2 = Vector2(0.0, -2.0)
@export_range(1, 8, 1) var frame_count: int = 4
@export_range(1.0, 20.0, 0.2) var animate_fps: float = 7.0
@export var color: Color = Color.WHITE

@export_group("Body And Combat")
@export var body_size: Vector2 = Vector2(GameSizes.TILE * 1.0625, GameSizes.TILE * 0.875)
@export_range(0.0, 100.0, 0.5) var body_radius: float = 20.0
@export_range(1, 10, 1) var max_health: int = 1
## Balls slower than this (or touched by nobody) are too weak to kill: they shove instead.
@export_range(50.0, 3000.0, 10.0) var min_hit_speed: float = 500.0
@export var contact_hurts: bool = true
@export_range(0, 5000, 5) var score: int = 25
@export_range(0.0, 1.0, 0.01) var splat_ball_retain: float = 0.9

@export_group("Movement")
@export_range(0.0, 600.0, 5.0) var move_speed: float = 90.0
@export_range(50.0, 5000.0, 10.0) var accel: float = 750.0
@export_range(100.0, 6000.0, 10.0) var gravity: float = 1150.0
@export_range(100.0, 4000.0, 10.0) var max_fall_speed: float = 600.0
@export_range(-1500.0, -100.0, 5.0) var hop_velocity: float = -350.0
@export_range(0.1, 8.0, 0.05) var hop_interval_min: float = 1.4
@export_range(0.1, 8.0, 0.05) var hop_interval_max: float = 2.6
## Wall bumps before a ground monster makes a big escape hop (0 = never).
@export_range(0, 8, 1) var escape_after_bumps: int = 3
## Upward speed of that escape hop (px/s, negative = up).
@export_range(-1500.0, -100.0, 5.0) var escape_hop_velocity: float = -640.0

@export_group("Senses")
## Patrol monsters ignore players farther away than this (px) or outside this
## vertical band (px), and need a clear line of sight before they react.
@export_range(0.0, 600.0, 5.0) var aggro_range: float = 160.0
@export_range(0.0, 400.0, 5.0) var aggro_height: float = 72.0

@export_group("Ball Response")
## How easily a shove moves this monster: 0 = immovable, 1 = normal, >1 = lighter.
@export_range(0.0, 2.0, 0.05) var nudge_scale: float = 1.0
@export_range(0.0, 500.0, 5.0) var deflect_speed: float = 220.0
@export_range(0.0, 1.0, 0.01) var deflect_retain: float = 0.45
@export_range(0.0, 600.0, 5.0) var deflect_upward: float = 90.0
@export_range(0.0, 3.0, 0.05) var deflect_cooldown: float = 0.45

@export_group("Flying")
@export_range(10.0, 600.0, 5.0) var fly_speed: float = 82.0
@export_range(0.0, 200.0, 1.0) var fly_wobble: float = 30.0
@export_range(0.0, 12.0, 0.1) var fly_wobble_speed: float = 3.2

@export_group("Shots")
@export_range(0.2, 10.0, 0.05) var shot_interval: float = 3.2
@export_range(50.0, 900.0, 5.0) var shot_speed: float = 180.0
@export_range(2.0, 40.0, 0.5) var shot_radius: float = 9.0
@export_range(0.5, 20.0, 0.1) var shot_lifetime: float = 4.5
@export var shot_color: Color = Color(1.0, 0.5, 0.22, 1.0)

@export_group("Special Moves")
## Sideways dodge distance when the first strong ball would hit (0 = no dodge).
@export_range(0.0, 400.0, 2.0) var dodge_distance: float = 0.0
## Seconds before the monster can dodge again.
@export_range(0.0, 10.0, 0.05) var dodge_cooldown: float = 0.0
## Speed of a roll, lunge or dash move (0 = no special move).
@export_range(0.0, 900.0, 5.0) var lunge_speed: float = 0.0
## How long one roll, lunge or dash lasts (seconds).
@export_range(0.0, 3.0, 0.01) var lunge_time: float = 0.0
## Number of lunges or dashes in a row before the cooldown (0 = none).
@export_range(0, 4, 1) var lunge_count: int = 0
## Seconds between lunge bursts (and between chained lunges).
@export_range(0.0, 10.0, 0.05) var lunge_cooldown: float = 0.0
## Distance to a visible player at which a pod starts to swell (0 = never).
@export_range(0.0, 600.0, 5.0) var burst_trigger: float = 0.0
## Seconds a pod swells before it bursts.
@export_range(0.0, 5.0, 0.05) var burst_swell: float = 0.0
## Number of shot orbs fired in a burst ring (0 = no ring).
@export_range(0, 24, 1) var burst_shots: int = 0
