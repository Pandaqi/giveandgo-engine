class_name PathRoute
extends Resource
## A fixed, hand-authored path an agent can choose and follow: guard patrols,
## serving carts, moving platforms, delivery lanes. Waypoints are world
## positions; `loop` repeats the route, `ping_pong` walks it back and forth,
## `dwell` pauses at every waypoint and `speed` is the pace in px/s.
## RouteFollower runs it with interruptions and swapping.

@export var id: StringName = &""
@export var points: PackedVector2Array = PackedVector2Array()
@export var loop: bool = false
@export var ping_pong: bool = false
@export var speed: float = 96.0
## Seconds to wait at each waypoint before moving on (0 = no pause).
@export var dwell: float = 0.0


func count() -> int:
	return points.size()


func is_valid() -> bool:
	return points.size() >= 1


func point(index: int) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	return points[clampi(index, 0, points.size() - 1)]


## Index of the waypoint nearest to `position` (for swapping routes smoothly).
func nearest_index(position: Vector2) -> int:
	var best := 0
	var best_distance := INF
	for index in points.size():
		var distance := points[index].distance_squared_to(position)
		if distance < best_distance:
			best = index
			best_distance = distance
	return best


static func from_points(route_id: StringName, world_points: Array[Vector2], is_loop: bool = false,
		route_speed: float = 96.0) -> PathRoute:
	var route := PathRoute.new()
	route.id = route_id
	route.points = PackedVector2Array(world_points)
	route.loop = is_loop
	route.speed = route_speed
	return route
