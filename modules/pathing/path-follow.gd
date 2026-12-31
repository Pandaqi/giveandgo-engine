class_name PathFollower
extends RefCounted
## Moves one point along a dynamic PathGrid route. It supports the whole
## life cycle an agent needs: retarget while moving, pausing, temporary holds
## (wait at a stop, play an order) and external interruptions (stunned, being
## carried) that keep the route intact so it resumes where it left off.
## `step_started` and `finished` let the owner animate hops, drops and arrival.

signal step_started(kind: StringName, target: Vector2)
signal finished()

const HOP_LIFT := 5.0

var path_grid: PathGrid
var speed: float = 96.0
var steps: Array[Dictionary] = []
var position: Vector2 = Vector2.ZERO
var index: int = 0
var facing: float = 1.0
var paused: bool = false
var interrupted: bool = false
var hold_left: float = 0.0
var done: bool = true


## Builds a fresh route from `from` to `to` on `point_grid` (or the stored
## one). Returns false when no route exists; the follower stays done.
func begin_at(from: Vector2, to: Vector2, point_grid: PathGrid = null) -> bool:
	if point_grid != null:
		path_grid = point_grid
	position = from
	paused = false
	interrupted = false
	hold_left = 0.0
	done = true
	steps.clear()
	index = 0
	if path_grid == null:
		return false
	return retarget(to)


## Follows a ready-made list of steps (from PathGrid.find_steps or authored
## data) starting at `from`.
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
	if not done:
		_announce_step()
	else:
		finished.emit()


## Moves straight to one point with no tile route (fallback or scripted move).
func begin_direct(to: Vector2, from: Vector2) -> void:
	steps.clear()
	steps.append({"cell": path_grid.cell_of(to) if path_grid != null else Vector2i.ZERO,
		"position": to, "kind": PathGrid.STEP_WALK})
	position = from
	index = 0
	hold_left = 0.0
	paused = false
	interrupted = false
	done = false
	_announce_step()


## Recomputes the route from the current position to `to` without touching
## the pause / interrupt / hold state. False when no route exists.
func retarget(to: Vector2) -> bool:
	if path_grid == null:
		return false
	var found := path_grid.find_steps(position, to)
	if found.is_empty():
		return false
	steps.clear()
	for step in found:
		steps.append(step)
	index = 0
	done = false
	_announce_step()
	return true


func advance(delta: float) -> Vector2:
	if done or paused or interrupted:
		return position
	if hold_left > 0.0:
		var waited := minf(hold_left, delta)
		hold_left = maxf(0.0, hold_left - delta)
		delta -= waited
		if delta <= 0.0:
			return position
	if steps.is_empty():
		return position
	var budget := speed * delta
	while budget > 0.0 and index < steps.size():
		var target: Vector2 = steps[index]["position"] as Vector2
		var distance := position.distance_to(target)
		if distance <= budget:
			position = target
			budget -= distance
			index += 1
			if index >= steps.size():
				done = true
				finished.emit()
			else:
				_announce_step()
		else:
			var direction := (target - position) / distance if distance > 0.001 else Vector2.ZERO
			position += direction * budget
			if absf(direction.x) > 0.05:
				facing = signf(direction.x)
			budget = 0.0
	return position


func pause() -> void:
	paused = true


func resume() -> void:
	paused = false


## Waits in place for `seconds`, then continues along the same route.
func hold(seconds: float) -> void:
	hold_left = maxf(hold_left, seconds)


## External interruption: route and progress are kept.
func interrupt() -> void:
	interrupted = true


func resume_interrupt() -> void:
	interrupted = false


func is_done() -> bool:
	return done


func current_kind() -> StringName:
	if index >= steps.size():
		return &""
	return StringName(steps[index].get("kind", PathGrid.STEP_WALK))


func target_position() -> Vector2:
	if index >= steps.size():
		return position
	return steps[index]["position"] as Vector2


func remaining_steps() -> int:
	return maxi(steps.size() - index, 0)


## Pixels to lift the sprite while hopping up onto the next cell.
func visual_lift() -> float:
	return HOP_LIFT if current_kind() == PathGrid.STEP_HOP else 0.0


func _announce_step() -> void:
	if index < steps.size():
		step_started.emit(current_kind(), steps[index]["position"] as Vector2)
