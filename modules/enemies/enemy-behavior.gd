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


## Called on a strong ball hit before damage is dealt. Return true to dodge
## the hit completely (the ball passes through and the monster takes none).
func try_dodge(_enemy: Enemy, _ball: Ball, _slot: int) -> bool:
	return false


## Called once when this monster is defeated (source: "ball", "stomp", ...).
func on_defeated(_enemy: Enemy, _source: StringName) -> void:
	pass


func flying() -> bool:
	return false


## Called when the monster wrapped across an arena edge (resets stuck counters).
func on_wrapped(_enemy: Enemy) -> void:
	pass
