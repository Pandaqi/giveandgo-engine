class_name RoundTune
extends Resource
## Rules and pacing for a cooperative Target Rush round, plus how rounds scale
## with the number of joined players (1..8).


@export_range(1, 8, 1) var max_players: int = 4
@export_range(1, 100, 1) var target_quota: int = 12
@export_range(1, 8, 1) var active_targets: int = 3
@export_range(10.0, 600.0, 1.0) var round_time: float = 100.0
@export_range(1, 500, 1) var score_per_target: int = 100
@export_range(0, 20, 1) var max_chain_bonus: int = 7
@export_range(0, 100, 1) var time_bonus_per_second: int = 5
@export_range(0.0, 3.0, 0.05) var target_respawn_delay: float = 0.2
@export_range(0.0, 5.0, 0.05) var round_end_delay: float = 0.7
@export_range(0.0, 2.0, 0.05) var join_press_grace: float = 0.3
@export_range(0.0, 3.0, 0.05) var join_press_grace_bonus: float = 0.15
@export_range(0.0, 3.0, 0.05) var join_start_grace: float = 0.4
@export_range(0.0, 5.0, 0.05) var victory_delay: float = 1.0
@export_range(1, 20, 1) var hot_chain_threshold: int = 3
@export_range(0.0, 40.0, 0.1) var target_spawn_clearance: float = 70.0
@export_range(0.0, 200.0, 1.0) var ball_reset_margin: float = 80.0
@export_range(0, 99999999, 1) var random_seed: int = 0

@export_group("Player Count Scaling")
## Monster count multiplier by joined player count (index 0 = 1 player .. 7 = 8).
## Two players is the authored baseline (1.0); one player gets a lighter
## wave, more players get bigger and quicker waves.
@export var monster_scale_by_players: Array[float] = [0.7, 1.0, 1.2, 1.45, 1.7, 1.95, 2.2, 2.45]
## Spawn interval multiplier by player count (lower = quicker spawns).
@export var spawn_pace_by_players: Array[float] = [1.2, 1.0, 0.95, 0.88, 0.84, 0.8, 0.76, 0.72]
## Arena expansion steps by player count: each step adds 4 columns and 2 rows.
@export_range(0, 4, 1) var arena_growth_by_players_max: int = 3


func _entry(values: Array[float], player_count: int, fallback: float) -> float:
	if values.is_empty():
		return fallback
	return values[clampi(player_count - 1, 0, values.size() - 1)]


func monster_scale_for(player_count: int) -> float:
	return maxf(_entry(monster_scale_by_players, player_count, 1.0), 0.1)


func spawn_pace_for(player_count: int) -> float:
	return maxf(_entry(spawn_pace_by_players, player_count, 1.0), 0.1)


## Arena expansion steps for a player count: 1 step per 2 players past 2
## (1-2 players: 0, 3-4: 1, 5-6: 2, 7-8: 3), capped by arena_growth_by_players_max.
func arena_growth_for(player_count: int) -> int:
	return clampi(int((maxi(player_count, 1) - 1) / 2.0), 0, arena_growth_by_players_max)
