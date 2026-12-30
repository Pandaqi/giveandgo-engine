class_name TeamshotTune
extends Resource
## Shared Teamshot tuning: one section, used by every game's ruleset. Covers
## the round clock, the shared life pool, monster pacing, the pass chain and
## the score ranks. Shown in the live tuning panel automatically.

@export_group("Round")
@export_range(20.0, 600.0, 1.0) var round_time: float = 120.0
@export_range(1, 20, 1) var shared_lives: int = 5
@export_range(0.0, 30.0, 0.5) var initial_spawn_delay: float = 1.2
@export_group("Monsters")
@export_range(1, 24, 1) var max_active_enemies: int = 6
@export_range(0.2, 10.0, 0.05) var spawn_interval_start: float = 2.2
@export_range(0.2, 10.0, 0.05) var spawn_interval_end: float = 0.7
@export_range(0.0, 60.0, 1.0) var health_bonus_every: float = 30.0
@export_range(0, 5, 1) var max_health_bonus: int = 2
@export_group("Teamshot Chain")
@export_range(1, 10, 1) var max_multiplier: int = 6
@export_range(0.25, 10.0, 0.05) var pass_window: float = 3.0
@export_range(1, 5000, 1) var base_score: int = 25
@export_range(0, 5000, 10) var life_bonus: int = 150
@export_group("Boomerang Chain")
## Points banked per multiplier step when a returning boomerang is caught
## (boomerang chain rulesets only).
@export_range(0, 500, 1) var catch_score: int = 20
@export_group("Ranks")
@export_range(0, 1000000, 50) var rank_s: int = 5000
@export_range(0, 1000000, 50) var rank_a: int = 3000
@export_range(0, 1000000, 50) var rank_b: int = 1500


func _init() -> void:
	resource_name = "Teamshot"
