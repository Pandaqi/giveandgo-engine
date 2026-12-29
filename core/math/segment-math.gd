class_name SegmentMath
extends RefCounted
## Pure helpers for swept (continuous) contact checks: a moving point on the
## segment [a, b] against a still target point with a reach radius. No nodes,
## no grid, so they can be tested with plain numbers.

const _EPS_SQ := 0.000001


## Point on segment [a, b] closest to `p`.
static func closest_point(a: Vector2, b: Vector2, p: Vector2) -> Vector2:
	var ab := b - a
	var length_sq := ab.length_squared()
	if length_sq < _EPS_SQ:
		return a
	var t := clampf((p - a).dot(ab) / length_sq, 0.0, 1.0)
	return a + ab * t


## Shortest distance from `p` to the segment [a, b].
static func point_distance(a: Vector2, b: Vector2, p: Vector2) -> float:
	return p.distance_to(closest_point(a, b, p))


## True when a circle of radius `reach` swept along [a, b] touches `p`.
static func swept_overlap(a: Vector2, b: Vector2, p: Vector2, reach: float) -> bool:
	if reach <= 0.0:
		return false
	return p.distance_squared_to(closest_point(a, b, p)) <= reach * reach


## Swept overlap for a wrapped move: `move_delta` is the unwrapped move of the
## body (usually nearest_delta(from, to)) and `target_delta` is the target
## relative to the move's start (nearest_delta(from, target)).
static func wrapped_swept_overlap(move_delta: Vector2, target_delta: Vector2, reach: float) -> bool:
	return swept_overlap(Vector2.ZERO, move_delta, target_delta, reach)


## Shortest distance from a wrapped move to a target point, both expressed as
## deltas from the move's start point.
static func wrapped_sweep_distance(move_delta: Vector2, target_delta: Vector2) -> float:
	return point_distance(Vector2.ZERO, move_delta, target_delta)


## True when moving from `before` to `after` crossed a wrap seam: a jump of
## more than half the arena on a wrapping axis. Physics interpolation must be
## reset on such a jump so the visual does not smear across the arena.
static func wrap_jumped(before: Vector2, after: Vector2, arena_size: Vector2, wrap_x: bool, wrap_y: bool) -> bool:
	var jump := after - before
	return (wrap_x and arena_size.x > 0.0 and absf(jump.x) > arena_size.x * 0.5) \
		or (wrap_y and arena_size.y > 0.0 and absf(jump.y) > arena_size.y * 0.5)
