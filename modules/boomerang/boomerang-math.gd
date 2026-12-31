class_name BoomerangMath
extends RefCounted
## Pure planar boomerang math shared by every dimension. A planar point is
## `(x, y)` in a 2D game and `(x, z)` on the ground plane in a 3D game, so the
## same numbers describe a throw, a return and a catch in both. Nothing here
## touches nodes, physics bodies or a gravity axis: callers pass planar vectors
## and convert to their own world space.


## Shortest planar offset from `from` to `to`. `size` is the wrap period per
## axis (zero disables wrapping on that axis), so homing crosses a wrap seam
## the short way instead of flying across the whole arena.
static func wrap_delta(from: Vector2, to: Vector2, size: Vector2) -> Vector2:
	var delta := to - from
	if size.x > 0.0:
		delta.x = wrapf(delta.x, -size.x * 0.5, size.x * 0.5)
	if size.y > 0.0:
		delta.y = wrapf(delta.y, -size.y * 0.5, size.y * 0.5)
	return delta


## Unit outbound direction from an aim vector; zero aim throws to the right.
static func aim_direction(aim: Vector2) -> Vector2:
	return aim.normalized() if aim.length_squared() > 0.000001 else Vector2.RIGHT


## Next homing speed after `delta` seconds of acceleration, capped.
static func homing_speed(current: float, accel: float, delta: float, max_speed: float) -> float:
	return minf(current + accel * delta, max_speed)


## Distance at which a returning boomerang is in the perfect-catch window:
## the normal catch radius plus however far it travels during `window`.
static func perfect_radius(catch_radius: float, home_speed: float, window: float) -> float:
	return catch_radius + maxf(home_speed, 0.0) * maxf(window, 0.0)


## True when a returning boomerang is close enough to be caught.
static func in_catch_range(distance: float, catch_radius: float) -> bool:
	return distance <= catch_radius


## True when the catch lands in the timed perfect window (inside the catch
## radius it counts as a normal catch).
static func in_perfect_window(distance: float, catch_radius: float, home_speed: float, window: float) -> bool:
	return distance > catch_radius and distance <= perfect_radius(catch_radius, home_speed, window)


## Seconds until a homing boomerang reaches the catch radius (0 when already
## in range). Negative when it is not homing.
static func time_to_catch(distance: float, catch_radius: float, home_speed: float) -> float:
	if home_speed <= 0.0:
		return -1.0
	return maxf(distance - catch_radius, 0.0) / home_speed


## Wraps a planar point into `[0, size)` per axis (zero keeps the axis free).
static func wrap_point(point: Vector2, size: Vector2) -> Vector2:
	var result := point
	if size.x > 0.0:
		result.x = fposmod(result.x, size.x)
	if size.y > 0.0:
		result.y = fposmod(result.y, size.y)
	return result
