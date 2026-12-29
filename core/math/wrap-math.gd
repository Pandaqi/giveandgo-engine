class_name WrapMath
extends RefCounted
## Pure helpers for positions on a torus (a world that wraps on one or both axes).


static func wrap_value(value: float, size: float) -> float:
	if size <= 0.0:
		return value
	return fposmod(value, size)


## Wraps a point into [0, size) on each axis that has wrapping enabled.
static func wrap_point(point: Vector2, size: Vector2, wrap_x: bool, wrap_y: bool) -> Vector2:
	var result := point
	if wrap_x:
		result.x = wrap_value(result.x, size.x)
	if wrap_y:
		result.y = wrap_value(result.y, size.y)
	return result


## Shortest delta from `from` to `to` on the torus (the direction to travel).
static func nearest_delta(from: Vector2, to: Vector2, size: Vector2, wrap_x: bool, wrap_y: bool) -> Vector2:
	var delta := to - from
	if wrap_x and size.x > 0.0:
		delta.x = wrap_value(delta.x + size.x * 0.5, size.x) - size.x * 0.5
	if wrap_y and size.y > 0.0:
		delta.y = wrap_value(delta.y + size.y * 0.5, size.y) - size.y * 0.5
	return delta


## Shortest distance between two points, taking wrapping into account.
static func nearest_distance(from: Vector2, to: Vector2, size: Vector2, wrap_x: bool, wrap_y: bool) -> float:
	return nearest_delta(from, to, size, wrap_x, wrap_y).length()
