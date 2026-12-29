class_name EnemyTune
extends Resource
## Shared enemy pacing and nudging: spawn portals, how many arcade slimes are
## active, when they respawn, and how ball hits shove monsters around instead
## of killing them. Per-type stats live in EnemySpec resources
## (modules/enemies/specs).

## How ball hits move monsters:
## OFF: weak or untouched balls are only swatted away (no shoving).
## WEAK_BALLS: a ball too weak to kill shoves the monster instead; strong hits still kill.
## EVERY_HIT: every hit shoves the monster; strong hits also deal their damage.
## SHOVE_ONLY: hits only shove, never deal damage (defeat monsters with spikes, stomps, blasts).
enum NudgeMode { OFF, WEAK_BALLS, EVERY_HIT, SHOVE_ONLY }

@export_group("Spawn Portals")
## Seconds a portal swirls open at its arena spawn point before the monster jumps out.
@export_range(0.05, 4.0, 0.05) var portal_time: float = 1.1
## Seconds the portal fades after the monster jumps out.
@export_range(0.0, 2.0, 0.05) var portal_fade_time: float = 0.35
## Radius of the portal ring in pixels.
@export_range(6.0, 60.0, 1.0) var portal_radius: float = 24.0
## Random spawns stay at least this far from living players when possible.
@export_range(0.0, 600.0, 5.0) var spawn_min_player_distance: float = 120.0

@export_group("Hitboxes")
## Secret extra reach (px) added to every monster body for ball hits and
## stomps, in the player's favour. Contact damage never uses it.
@export_range(0.0, 24.0, 0.5) var hit_bonus: float = 5.0

@export_group("Nudging")
## The nudge variation in play (see NudgeMode above).
@export var nudge_mode: NudgeMode = NudgeMode.WEAK_BALLS
## Push speed every shove adds (px/s), before the ball share and the monster's nudge scale.
@export_range(0.0, 800.0, 5.0) var nudge_push: float = 150.0
## Share of the ball's speed that carries into the shove.
@export_range(0.0, 1.5, 0.01) var nudge_speed_transfer: float = 0.4
## Upward pop of a shove (px/s); flyers get a share of it.
@export_range(0.0, 600.0, 5.0) var nudge_upward: float = 150.0
## Seconds a nudged monster slides helplessly while its own AI pauses.
@export_range(0.05, 2.0, 0.01) var nudge_stun: float = 0.45
## Friction that slows a sliding monster on the ground (px/s²); flyers drag at 30%.
@export_range(100.0, 4000.0, 25.0) var nudge_friction: float = 950.0
## Top speed one shove can give a monster (px/s).
@export_range(100.0, 1600.0, 10.0) var nudge_max_speed: float = 720.0
## Staggered monsters pass part of their shove on when they bump another monster.
@export var nudge_chain_bumps: bool = true
## Share of the speed kept by the monster bumped in a chain.
@export_range(0.0, 1.0, 0.05) var nudge_chain_retain: float = 0.7
## Staggered monsters that touch a spike strip are defeated.
@export var nudge_spikes_kill: bool = true
## Score multiplier for a monster defeated on spikes (2 = double score).
@export_range(0.0, 5.0, 0.25) var spike_kill_score_scale: float = 2.0

@export_group("Arcade Pacing")
@export_range(0, 12, 1) var max_active: int = 3
@export_range(0.0, 10.0, 0.1) var respawn_time: float = 4.0
@export_range(0.0, 10.0, 0.05) var initial_spawn_delay: float = 1.5
@export_range(0.5, 60.0, 0.5) var sandbox_spawn_gap: float = 6.0
