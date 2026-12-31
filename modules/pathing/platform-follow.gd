class_name PlatformFollower
extends RefCounted
## Moves one point along a grounded PathGrid route with platformer physics:
## it walks along floors, jumps in gravity arcs (hop) and walks off ledges
## before falling straight down (drop). It follows the same life cycle as
## PathFollower (pause, hold, interrupt, retarget) for agents that obey the
## arena like a player body instead of gliding through open air.

signal step_started(kind: StringName, target: Vector2)
signal finished()

var speed: float = 96.0
var gravity: float = 1500.0
var steps: Array[Dictionary] = []
var position: Vector2 = Vector2.ZERO
var index: int = 0
var facing: float = 1.0
var paused: bool = false
var interrupted: bool = false
var hold_left: float = 0.0
var done: bool = true
## True while the current step is airborne (jumping or falling).
var airborne: bool = false
## True when the last `begin_at` found a real grounded route.
var grounded_route: bool = false

var _elapsed: float = 0.0
var _duration: float = 0.0
var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _kind: StringName = &""
var _air_vx: float = 0.0
var _air_vy: float = 0.0
var _falling: bool = false


## Plans and follows a grounded route on `point_grid`. Returns false when no
## grounded route exists; the follower then stays done.
func begin_at(from: Vector2, to: Vector2, point_grid: PathGrid, jump_up: int = PathGrid.GROUND_JUMP_UP,
		jump_span: int = PathGrid.GROUND_JUMP_SPAN) -> bool:
	position = from
	paused = false
	interrupted = false
	hold_left = 0.0
	done = true
	steps.clear()
	index = 0
	grounded_route = false
	airborne = false
	if point_grid == null:
		return false
	if from.distance_to(to) <= 0.5:
		done = true
		grounded_route = true
		return true
	var route := point_grid.find_ground_steps(from, to, jump_up, jump_span)
	if route.is_empty():
		return false
	if route.size() == 1 and route[0]["position"] == to:
		grounded_route = true
		position = to
		done = true
		return true
	grounded_route = true
	follow(route, from)
	return true


## Follows ready-made grounded steps (from PathGrid.find_ground_steps) from
## `from`.
func follow(route_steps: Array[Dictionary], from: Vector2) -> void:
	steps.clear()
	for step in route_steps:
		steps.append(step.duplicate())
	position = from
	index = 0
	hold_left = 0.0
	paused = false
	interrupted = false
	done = steps.is_empty()
	airborne = false
	if not done:
		_start_step()
	else:
		finished.emit()


## Recomputes the grounded route from the current position to `to` with the
## stored grid. False when no route exists.
func retarget(to: Vector2, point_grid: PathGrid) -> bool:
	if point_grid == null:
		return false
	var ok := begin_at(position, to, point_grid)
	if ok:
		paused = false
	return ok


func advance(delta: float) -> Vector2:
	if done or paused or interrupted or steps.is_empty():
		return position
	if hold_left > 0.0:
		var waited := minf(hold_left, delta)
		hold_left = maxf(0.0, hold_left - delta)
		delta -= waited
		if delta <= 0.0:
			return position
	match _kind:
		PathGrid.STEP_WALK:
			_advance_walk(delta)
		PathGrid.STEP_HOP:
			_advance_hop(delta)
		_:
			_advance_drop(delta)
	return position


func _advance_walk(delta: float) -> void:
	var offset := _to - position
	var distance := offset.length()
	var budget := speed * delta
	if distance <= budget:
		position = _to
		_advance_step()
		return
	var direction := offset / distance
	position += direction * budget
	if absf(direction.x) > 0.05:
		facing = signf(direction.x)


func _advance_hop(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		position = _to
		airborne = false
		_advance_step()
		return
	# Exact gravity arc: x linear, y = y0 + v0 * t + 0.5 * g * t^2.
	position.x = _from.x + _air_vx * _elapsed
	position.y = _from.y + _air_vy * _elapsed + 0.5 * gravity * _elapsed * _elapsed
	if absf(_air_vx) > 1.0:
		facing = signf(_air_vx)


func _advance_drop(delta: float) -> void:
	if not _falling:
		position.x = move_toward(position.x, _to.x, speed * delta)
		if absf(position.x - _to.x) <= 0.5:
			position.x = _to.x
			_falling = true
			airborne = true
			_elapsed = 0.0
		return
	_elapsed += delta
	position.y = _from.y + 0.5 * gravity * _elapsed * _elapsed
	if position.y >= _to.y:
		position.y = _to.y
		airborne = false
		_advance_step()


func _start_step() -> void:
	if index >= steps.size():
		_done()
		return
	var step := steps[index]
	_from = position
	_to = step["position"] as Vector2
	_kind = StringName(step.get("kind", PathGrid.STEP_WALK))
	_elapsed = 0.0
	_falling = false
	airborne = _kind != PathGrid.STEP_WALK
	if _kind == PathGrid.STEP_HOP:
		var dx := _to.x - _from.x
		var dy := _to.y - _from.y
		var disc := PathGrid.GROUND_JUMP_SPEED * PathGrid.GROUND_JUMP_SPEED + 2.0 * gravity * dy
		_duration = (PathGrid.GROUND_JUMP_SPEED + sqrt(maxf(disc, 1.0))) / gravity
		_air_vx = dx / _duration
		_air_vy = -PathGrid.GROUND_JUMP_SPEED
		if absf(dx) > 0.5:
			facing = signf(dx)
	else:
		_air_vx = 0.0
		_air_vy = 0.0
	step_started.emit(_kind, _to)


func _advance_step() -> void:
	index += 1
	if index >= steps.size():
		_done()
	else:
		_start_step()


func _done() -> void:
	done = true
	airborne = false
	finished.emit()


func pause() -> void:
	paused = true


func resume() -> void:
	paused = false


func hold(seconds: float) -> void:
	hold_left = maxf(hold_left, seconds)


func interrupt() -> void:
	interrupted = true


func resume_interrupt() -> void:
	interrupted = false


func is_done() -> bool:
	return done


func current_kind() -> StringName:
	return _kind if not done else &""


func target_position() -> Vector2:
	if done or index >= steps.size():
		return position
	return steps[index]["position"] as Vector2


func remaining_steps() -> int:
	return maxi(steps.size() - index, 0)
