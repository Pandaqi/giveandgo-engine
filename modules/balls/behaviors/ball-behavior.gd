class_name BallBehavior
extends RefCounted
## Base class for ball behavior scripts. A behavior steers one Ball through its
## fields (velocity, return_owner, grid, spec) every physics tick. Each ball gets
## its own instance, so per-ball timers fit here. New ball tricks are a new
## behavior script plus one registry line in BallBehaviors.

func setup(_ball: Ball) -> void:
	pass


## Called every physics tick while the ball is free, after gravity, drag and
## the speed cap, right before the ball moves and bounces.
func tick(_ball: Ball, _delta: float) -> void:
	pass


## Called whenever the ball's flight credit restarts: caught, kicked, thrown,
## deflected or reset.
func on_flight_started(_ball: Ball) -> void:
	pass


## Called after the ball touched a tile surface with a real impact speed.
## `normal` points out of the surface, `surface` is the TileKind.Kind hit.
func on_surface_hit(_ball: Ball, _normal: Vector2, _impact: float, _surface: int) -> void:
	pass


## Called when the thrower presses THROW with empty hands while this ball is
## out in play. Behaviors with a return trick (boomerang) start it early.
func recall(_ball: Ball) -> void:
	pass


## True while the ball is homing back to its owner: the owner's body must not
## kick it away, so it can land in their hands.
func homing() -> bool:
	return false


## True while the ball is stuck to a wall or floor (sticky behavior): the
## mode can show a little paste mark and tests can check the state.
func is_stuck() -> bool:
	return false
