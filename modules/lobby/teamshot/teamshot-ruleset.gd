class_name TeamshotRuleset
extends Resource
## Data of one game's Teamshot ruleset: which arenas, balls and monsters the
## shared co-op score-attack mode cycles through. Pacing, lives, chain and
## rank thresholds live in TeamshotTune (a tune section); this resource only
## says WHAT appears. Author one per game (see tools/authoring/author-specs.gd).

@export var id: StringName = &"kickback"
@export var title: String = "KICKBACK! TEAMSHOT"
@export var subtitle: String = "Teamshot  —  co-op score attack"
## ArenaSpec files, picked at random each round (never the same one twice).
@export var arena_paths: Array[String] = []
## BallSpec files handed to the team at round start.
@export var ball_spec_paths: Array[String] = []
## EnemySpec files spawned one at a time until the shared clock runs out.
@export var enemy_spec_paths: Array[String] = []
## How the team chain grows: &"pass" (default: teammate touches raise it
## and a monster defeat cashes it in) or &"boomerang" (every monster defeat
## raises it and catching the returning ball cashes it in).
@export var chain_rule: StringName = &"pass"
