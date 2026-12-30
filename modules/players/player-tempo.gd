class_name PlayerTempo
extends RefCounted
## Skill-tempo state for one player: perfect catch (a dash-catch in the last
## part of the post-dash grace window) and pass reception (a clean pass from a
## teammate). Both arm one boosted throw; PlayerBallPlay ticks the timers and
## asks for the speed scale when a ball is released.

var perfect_throw_left: float = 0.0
var pass_throw_left: float = 0.0


func tick(delta: float) -> void:
	perfect_throw_left = maxf(0.0, perfect_throw_left - delta)
	pass_throw_left = maxf(0.0, pass_throw_left - delta)


func reset() -> void:
	perfect_throw_left = 0.0
	pass_throw_left = 0.0


## Arms the perfect-catch throw boost for the window in `tune`.
func on_perfect_catch(tune: PlayerTune) -> void:
	if tune != null:
		perfect_throw_left = tune.perfect_catch_window


## Arms the pass-reception throw boost for the window in `tune`.
func on_pass_received(tune: PlayerTune) -> void:
	if tune != null:
		pass_throw_left = tune.pass_throw_window


## True while the next throw carries a speed boost.
func boosted() -> bool:
	return perfect_throw_left > 0.0 or pass_throw_left > 0.0


## Launch speed multiplier for the current throw (1.0 = no boost).
func throw_speed_scale(tune: PlayerTune) -> float:
	if tune == null:
		return 1.0
	var scale := 1.0
	if perfect_throw_left > 0.0:
		scale = maxf(scale, tune.perfect_throw_speed_scale)
	if pass_throw_left > 0.0:
		scale = maxf(scale, tune.pass_throw_speed_scale)
	return scale


## The boost belongs to one throw: both timers clear when it is released.
func consume_throw() -> void:
	perfect_throw_left = 0.0
	pass_throw_left = 0.0
