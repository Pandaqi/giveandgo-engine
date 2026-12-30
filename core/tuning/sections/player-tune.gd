class_name PlayerTune
extends Resource
## Tuning for one player character: running, jumping, wall cling, aim dash,
## automatic body kicks, dash-catch, hold/aim/throw, boons and getting hurt.
## Pixels and seconds; sizes derive from GameSizes (one tile = one ball).

## Sprite style: COMPACT (default) is the stout ~1 tile square avatar; CLASSIC
## is the taller archer of the original prototype. body_size stays free with
## either look: the sprite is scaled to the collision box.
enum Look { COMPACT, CLASSIC }

@export_group("Body")
@export var look: Look = Look.COMPACT
@export var body_size: Vector2 = GameSizes.PLAYER_SIZE
@export_range(4.0, 40.0, 0.5) var body_radius: float = GameSizes.PLAYER_BODY_RADIUS
## Secret hurtbox inset (px per side): hazards test this smaller box, so a
## near miss never kills. Movement still uses the full body box.
@export_range(0.0, 10.0, 0.5) var hurt_inset: float = 4.0
@export var colors: Array[Color] = [
	Color(1.0, 0.435, 0.38, 1.0),
	Color(0.133, 0.78, 0.72, 1.0),
	Color(1.0, 0.796, 0.278, 1.0),
	Color(0.655, 0.545, 0.98, 1.0),
	Color(0.56, 0.86, 0.42, 1.0),
	Color(1.0, 0.55, 0.82, 1.0),
	Color(0.5, 0.72, 1.0, 1.0),
	Color(0.95, 0.95, 0.95, 1.0),
]

@export_group("Run")
@export_range(20.0, 1200.0, 5.0, "or_greater") var max_speed: float = 230.0
@export_range(100.0, 20000.0, 50.0, "or_greater") var ground_accel: float = 2300.0
@export_range(100.0, 20000.0, 50.0, "or_greater") var ground_decel: float = 2600.0
@export_range(100.0, 20000.0, 50.0, "or_greater") var air_accel: float = 1900.0
@export_range(100.0, 20000.0, 50.0, "or_greater") var air_decel: float = 850.0

@export_group("Jump")
@export_range(100.0, 6000.0, 10.0, "or_greater") var gravity: float = 1200.0
@export_range(100.0, 4000.0, 10.0, "or_greater") var max_fall_speed: float = 560.0
@export_range(-2400.0, -100.0, 5.0) var jump_velocity: float = -510.0
## 1.0 = releasing JUMP early never cuts the jump (always full height).
@export_range(0.0, 1.0, 0.01) var jump_cut_multiplier: float = 1.0
@export_range(0.0, 0.5, 0.005) var coyote_time: float = 0.1
@export_range(0.0, 0.5, 0.005) var jump_buffer_time: float = 0.12
@export_range(0.0, 24.0, 1.0) var corner_correction: float = 6.0

@export_group("Air Jump")
@export_range(0, 3, 1) var air_jumps: int = 1
@export_range(-2400.0, -100.0, 5.0) var air_jump_velocity: float = -470.0

@export_group("Wall Cling")
@export var wall_cling_enabled: bool = true
@export_range(0.0, 900.0, 5.0) var wall_slide_speed: float = 85.0
@export_range(0.0, 900.0, 5.0) var wall_jump_push: float = 260.0
@export_range(-2400.0, -100.0, 5.0) var wall_jump_velocity: float = -470.0
@export_range(0.0, 0.5, 0.005) var wall_stick_time: float = 0.1

@export_group("Air Dash")
@export var air_dash_enabled: bool = true
@export_range(0, 3, 1) var max_air_dashes: int = 1
@export_range(100.0, 2000.0, 10.0) var dash_speed: float = 540.0
@export_range(0.05, 0.6, 0.01) var dash_time: float = 0.16
@export_range(0.0, 1.0, 0.01) var dash_end_retain: float = 0.35
@export_range(0.0, 2.0, 0.01) var dash_cooldown: float = 0.32
@export_range(0.0, 0.6, 0.01) var dash_invulnerability_time: float = 0.14
## Pressing JUMP during a dash cancels the dash into a jump (and a moment of
## full air control), so a skilled player can turn or land sooner.
@export var dash_jump_cancel_enabled: bool = true
@export_range(0.0, 0.5, 0.005) var dash_cancel_control_time: float = 0.16
@export_range(1.0, 12.0, 0.1) var dash_cancel_accel_scale: float = 4.0
## Holding DOWN in the air falls faster (get down to the ground sooner).
@export var fast_fall_enabled: bool = true
@export_range(1.0, 4.0, 0.05) var fast_fall_gravity_scale: float = 1.8
@export_range(300.0, 1200.0, 10.0) var fast_fall_max_speed: float = 720.0
## After a dash ends (timer out, wall or floor) the catch window stays open
## for this long, so a ball at the very end of a dash is caught, not kicked.
@export_range(0.0, 0.35, 0.005) var dash_catch_grace: float = 0.16

@export_group("Body Kick")
## The body is a round paddle: any free ball that touches it bounces off along
## the contact normal, carrying the player's movement plus this push.
@export_range(0.0, 600.0, 5.0) var body_kick_push: float = 115.0
@export_range(0.0, 1.5, 0.01) var body_kick_restitution: float = 0.95
@export_range(0.0, 1.5, 0.01) var body_kick_cooldown: float = 0.25

@export_group("Stomp")
## Stomping only works while holding a ball: a falling player who lands on a
## monster's head with a ball defeats it and bounces off, still holding the ball.
@export var stomp_enabled: bool = true
@export_range(0.0, 900.0, 10.0) var stomp_min_speed: float = 40.0
@export_range(-1200.0, -100.0, 10.0) var stomp_bounce_velocity: float = -400.0
@export_range(0.05, 1.0, 0.01) var stomp_invulnerability_time: float = 0.25
## Forgiving feet band around a monster's head plane (px above / below).
@export_range(0.0, 48.0, 1.0) var stomp_feet_above: float = 18.0
@export_range(0.0, 48.0, 1.0) var stomp_feet_below: float = 14.0
## Horizontal overlap needed to count as on top (0 = any touch, negative = gap allowed).
@export_range(-16.0, 32.0, 1.0) var stomp_min_x_overlap: float = 0.0

@export_group("Hold, Aim And Throw")
## Extra reach beyond touching bodies for a dash to catch or a grab to take a ball (px).
@export_range(0.0, 80.0, 1.0) var catch_slack: float = 18.0
## Extra reach of the separate GRAB / THROW button when catching a free ball (px).
@export_range(0.0, 80.0, 1.0) var grab_slack: float = 28.0
## Look-ahead (seconds) that leads a moving ball so fast balls are caught, not kicked.
@export_range(0.0, 0.2, 0.005) var grab_lead_time: float = 0.06
## How many balls one player can carry at once (cap: 3).
@export_range(1, 3, 1) var max_held_balls: int = 3
@export var hold_offset: Vector2 = Vector2(0.0, -22.0)
## Distance the held ball sits along the aim direction while just carrying it (px).
@export_range(0.0, 40.0, 1.0) var hold_aim_shift: float = 22.0
## Extra distance along the aim direction while the throw button is held (aim mode).
@export_range(0.0, 40.0, 1.0) var aim_hold_shift: float = 14.0
@export_range(20.0, 240.0, 5.0) var aim_indicator_length: float = 120.0
@export_range(2.0, 16.0, 1.0) var aim_indicator_width: float = 6.0
@export_range(0.1, 1.0, 0.01) var hold_speed_multiplier: float = 0.82
@export_range(0.1, 1.2, 0.01) var hold_jump_multiplier: float = 0.86
@export_range(50.0, 2000.0, 10.0) var throw_speed: float = 520.0
@export_range(0.0, 1.5, 0.01) var throw_up_bias: float = 0.18
@export_range(0.0, 1.0, 0.01) var throw_velocity_inherit: float = 0.5

@export_group("Tempo")
## Final share of the post-dash catch grace that counts as a perfect catch.
@export_range(0.05, 1.0, 0.01) var perfect_catch_fraction: float = 0.35
## Seconds after a perfect catch during which the next throw is faster.
@export_range(0.1, 5.0, 0.05) var perfect_catch_window: float = 1.5
## Throw launch speed multiplier after a perfect catch.
@export_range(1.0, 2.0, 0.01) var perfect_throw_speed_scale: float = 1.2
## A free ball at least this fast (px/s) is volleyed (redirected, not caught)
## when a dashing or airborne player runs into it.
@export_range(100.0, 1000.0, 10.0) var volley_min_speed: float = 420.0
## Volley redirect speed boost.
@export_range(1.0, 2.0, 0.01) var volley_boost: float = 1.15
## Seconds a pass reception arms the receiver's boosted next throw.
@export_range(0.1, 5.0, 0.05) var pass_throw_window: float = 1.5
## Throw launch speed multiplier after receiving a clean pass.
@export_range(1.0, 2.0, 0.01) var pass_throw_speed_scale: float = 1.15
## Seconds a GRAB or THROW press is remembered while it cannot fire yet.
@export_range(0.0, 0.5, 0.005) var throw_buffer_time: float = 0.12

@export_group("Aim Smoothing")
## Keyboard aiming turns at this speed (degrees per second) toward the pressed
## 8-way direction, so a well-timed release aims between directions.
## 0 turns the smoothing off (instant 8-way aim).
@export_range(0.0, 1440.0, 10.0) var key_aim_turn_rate: float = 540.0

@export_group("Aim Assist")
## Master switch for the aim helper. Strength comes from the mode (ModeSpec.aim_assist) or aim_assist_default.
@export var aim_assist_enabled: bool = true
## Helper strength for modes that do not set their own (0 = off, 1 = full helper).
@export_range(0.0, 1.0, 0.05) var aim_assist_default: float = 0.6
## Only targets within this distance of the player are helped toward (px).
@export_range(0.0, 800.0, 10.0) var aim_assist_range: float = 360.0
## Half-angle of the wide pull cone while aiming (degrees off the target).
@export_range(0.0, 60.0, 0.5) var aim_assist_degrees: float = 24.0
## Share of the angle error removed at full strength while aiming (0..1).
@export_range(0.0, 1.0, 0.01) var aim_assist_pull: float = 0.9
## 1 = linear fade toward the cone edge; higher keeps the helper tight around the centre.
@export_range(0.5, 4.0, 0.1) var aim_assist_curve: float = 1.6
## Half-angle of the tighter snap applied when the throw is released (degrees).
@export_range(0.0, 30.0, 0.5) var aim_release_degrees: float = 10.0
## Share of the angle error removed at full strength when the throw is released (0..1).
@export_range(0.0, 1.0, 0.01) var aim_release_pull: float = 0.98

@export_group("Shadow")
## Ground shadow: sits on the first platform below the player, wider and
## fainter the farther the player is above it.
@export_range(0.1, 2.0, 0.01) var shadow_near_scale: float = 0.62
@export_range(0.1, 3.0, 0.01) var shadow_far_scale: float = 1.45
@export_range(0.0, 1.0, 0.01) var shadow_near_alpha: float = 0.9
@export_range(0.0, 1.0, 0.01) var shadow_far_alpha: float = 0.12
@export_range(40.0, 1200.0, 10.0) var shadow_fade_distance: float = 320.0

@export_group("Boons And Hurt")
@export_range(1.0, 2.5, 0.01) var boost_speed_multiplier: float = 1.28
@export_range(0.0, 1.0, 0.01) var boost_jump_bonus: float = 0.06
@export_range(0.1, 5.0, 0.05) var hurt_invulnerability_time: float = 1.4
@export_range(0.1, 5.0, 0.05) var respawn_invulnerability_time: float = 2.0
@export_range(0.05, 3.0, 0.05) var absorb_invulnerability_time: float = 0.8
@export_range(0.1, 3.0, 0.05) var respawn_delay: float = 0.7
@export_range(0.0, 500.0, 5.0) var respawn_blast_radius: float = 150.0
@export_range(0.0, 900.0, 10.0) var hurt_knockback_x: float = 190.0
@export_range(-1200.0, 0.0, 10.0) var hurt_knockback_y: float = -260.0

@export_group("Feel")
@export_range(0.0, 1000.0, 5.0) var landing_speed_threshold: float = 180.0


func color_for_slot(slot: int) -> Color:
	if colors.is_empty():
		return Color.WHITE
	return colors[posmod(slot, colors.size())]


## Body size the selected look's sprite sheet was drawn for (the scale
## reference: body_size / look_size() sizes the art to the collision box).
func look_size() -> Vector2:
	return GameSizes.PLAYER_CLASSIC_SIZE if look == Look.CLASSIC else GameSizes.PLAYER_SIZE
