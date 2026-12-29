class_name EnemyBehavior
extends RefCounted
## Base class for enemy behavior scripts. A behavior steers one Enemy through
## the helper methods on Enemy (velocity, move_grounded, delta_to, face).
## Each spawn receives its own behavior instance, so per-enemy timers fit here.


func setup(_enemy: Enemy) -> void:
	pass


func tick(_enemy: Enemy, _delta: float) -> void:
	pass


## Called when a free ball touches this enemy below its min_hit_speed.
## Return true when the ball was swatted away.
func on_slow_ball(_enemy: Enemy, _ball: Ball, _reach: float) -> bool:
	return false


func flying() -> bool:
	return false


## Called when the monster wrapped across an arena edge (resets stuck counters).
func on_wrapped(_enemy: Enemy) -> void:
	pass
