class_name BallFlight
extends RefCounted
## Pass growth, throw-curve assist and corner slide for one Ball. Keeps Ball
## small: Ball owns position and physics, this helper owns the pass tier and
## the timers that bend a fresh throw toward targets and around corners.

var ball: Ball
var clock: float = 0.0
var pass_slot: int = -1
var pass_time: float = -1000.0
var untouched: float = 0.0
var shrink_left: float = 0.0
var hunt_left: float = 0.0
var hunt_strength: float = 0.0
var corner_left: float = 0.0
var hunt_targets: Array[Vector2] = []


func _init(owner_ball: Ball) -> void:
	ball = owner_ball


func reset() -> void:
	pass_slot = -1
	pass_time = -1000.0
	untouched = 0.0
	shrink_left = 0.0
	clear_shot()


func clear_shot() -> void:
	hunt_left = 0.0
	hunt_strength = 0.0
	corner_left = 0.0
	hunt_targets = []


## A touch by a different player than the last one within the pass window is
## a pass and grows the ball one tier; self touches never grow it.
func register_touch(slot: int) -> void:
	if slot < 0 or ball.tune == null:
		return
	touch_still()
	if slot != pass_slot:
		if pass_slot >= 0 and clock - pass_time <= ball.tune.pass_window:
			ball.grow()
		pass_slot = slot
	pass_time = clock


func touch_still() -> void:
	untouched = 0.0
	shrink_left = 0.0


func on_release(assist: float, targets: Array[Vector2]) -> void:
	untouched = 0.0
	shrink_left = 0.0
	hunt_strength = clampf(assist, 0.0, 1.0)
	hunt_targets = targets
	if ball.tune != null:
		hunt_left = ball.tune.hunt_time
		corner_left = ball.tune.corner_assist_time


## Free-flight bookkeeping: shrink tiers after the grace time, count down the
## corner assist window.
func tick_free(delta: float) -> void:
	clock += delta
	corner_left = maxf(0.0, corner_left - delta)
	var tune := ball.tune
	if tune == null:
		return
	untouched += delta
	if ball.grow_level <= 0 or untouched < tune.shrink_grace:
		shrink_left = 0.0
		return
	shrink_left += delta
	while shrink_left >= tune.shrink_interval and ball.grow_level > 0:
		shrink_left -= tune.shrink_interval
		ball.set_grow_level(ball.grow_level - 1)


## Fresh throws bend gently toward a target inside the flight cone.
func hunt_velocity(delta: float) -> void:
	if hunt_left <= 0.0:
		return
	hunt_left = maxf(0.0, hunt_left - delta)
	var tune := ball.tune
	if hunt_strength <= 0.0 or hunt_targets.is_empty() or tune == null or ball.velocity.length_squared() < 1.0:
		return
	var grid: ArenaGrid = ball.grid
	var wrap_size: Vector2 = grid.size() if grid != null else Vector2.ZERO
	ball.velocity = AimAssist.curve_velocity(
		ball.global_position, ball.velocity, hunt_targets, hunt_strength,
		tune.hunt_range, deg_to_rad(tune.hunt_degrees), deg_to_rad(tune.hunt_turn_rate), delta,
		wrap_size, grid != null and grid.wrap_x, grid != null and grid.wrap_y
	)


## Shortly after a throw a clipped corner may slide around the edge instead
## of bouncing. Returns true when the ball was moved clear and keeps `pre`.
func try_corner_slide(position: Vector2, pre: Vector2) -> bool:
	var grid: ArenaGrid = ball.grid
	var tune: BallTune = ball.tune
	if corner_left <= 0.0 or grid == null or tune == null:
		return false
	var slide := Vector2.ZERO
	if absf(pre.y) >= absf(pre.x) * 0.5 and absf(pre.y) > 1.0:
		slide = Vector2(0.0, signf(pre.y))
	elif absf(pre.x) > absf(pre.y) * 0.5 and absf(pre.x) > 1.0:
		slide = Vector2(signf(pre.x), 0.0)
	else:
		return false
	var half: Vector2 = ball.half_extents()
	var step: float = Ball.CORNER_STEP
	while step <= tune.corner_assist_reach:
		var candidate := ball.wrapped(position + slide * step)
		if not TileMover.overlaps_solid(grid, candidate, half, true):
			if ball.wrap_jumped(position, candidate):
				ball.reset_physics_interpolation()
			ball.global_position = candidate
			ball.velocity = pre
			ball.is_grounded = false
			return true
		step += Ball.CORNER_STEP
	return false
