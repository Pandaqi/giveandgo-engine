class_name RouteFollower
extends RefCounted
## Follows a static PathRoute: loops, ping-pongs or walks once, with dwell
## pauses at waypoints. Supports interruptions that keep progress (pause,
## interrupt, hold for a scripted event), reversing direction and swapping to
## another authored route mid-way (picking the nearest waypoint), so fixed
## paths still react to the game around them.

signal waypoint_reached(index: int)
signal finished()

var route: PathRoute
var position: Vector2 = Vector2.ZERO
var index: int = 0
var direction: int = 1
var paused: bool = false
var interrupted: bool = false
var hold_left: float = 0.0
var done: bool = true


## Starts at `start_index` (which becomes the next waypoint when the route
## has more than one point, otherwise the current position).
func begin(new_route: PathRoute, start_index: int = 0) -> void:
	route = new_route
	paused = false
	interrupted = false
	hold_left = 0.0
	direction = 1
	done = true
	index = 0
	if route == null or route.points.is_empty():
		return
	index = clampi(start_index, 0, route.points.size() - 1)
	position = route.points[index]
	if route.points.size() <= 1:
		done = not route.loop
		if done:
			finished.emit()
		return
	done = false
	_step_index()


## Switches to another route mid-way, starting at the waypoint nearest to the
## current position. Pause and interrupt state stay as they are.
func swap_route(new_route: PathRoute, keep_progress: bool = true) -> void:
	if new_route == null or new_route.points.is_empty():
		route = new_route
		done = true
		return
	route = new_route
	hold_left = 0.0
	done = false
	if keep_progress:
		index = route.nearest_index(position)
		direction = 1
	else:
		index = 0
		position = route.points[0]
	if route.points.size() <= 1:
		done = route.ping_pong or not route.loop
		return
	_step_index()


func advance(delta: float) -> Vector2:
	if done or paused or interrupted or route == null or route.points.size() <= 1:
		return position
	if hold_left > 0.0:
		var waited := minf(hold_left, delta)
		hold_left = maxf(0.0, hold_left - delta)
		delta -= waited
		if delta <= 0.0:
			return position
	var target := route.points[index]
	var distance := position.distance_to(target)
	var budget := maxf(route.speed, 0.0) * delta
	if distance <= budget:
		position = target
		waypoint_reached.emit(index)
		if route.dwell > 0.0:
			hold_left = route.dwell
		_step_index()
		if done:
			finished.emit()
		return position
	position += (target - position) / distance * budget
	return position


## Flips the travel direction (a linear route that finished starts walking
## back; a ping-pong route turns around; a loop runs the other way round).
func reverse() -> void:
	if route == null or route.points.size() <= 1:
		return
	direction = -direction
	done = false


func pause() -> void:
	paused = true


func resume() -> void:
	paused = false


## Waits in place for `seconds` before moving again.
func hold(seconds: float) -> void:
	hold_left = maxf(hold_left, seconds)


## External interruption: index and direction are kept.
func interrupt() -> void:
	interrupted = true


func resume_interrupt() -> void:
	interrupted = false


func is_done() -> bool:
	return done


func current_index() -> int:
	return index


func target_position() -> Vector2:
	if route == null or route.points.is_empty() or done:
		return position
	return route.points[index]


func _step_index() -> void:
	var total := route.points.size()
	if route.loop:
		index = posmod(index + direction, total)
		return
	if route.ping_pong:
		if index + direction < 0 or index + direction >= total:
			direction = -direction
		index += direction
		return
	if index + direction < 0 or index + direction >= total:
		done = true
		return
	index += direction
