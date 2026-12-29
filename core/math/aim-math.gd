class_name AimMath
extends RefCounted
## Pure functions that turn directional input, a pointer or a second stick into
## a unit aim vector. Aim is 360 degrees on every device: the mouse pointer and
## the right stick use their full analog vector, and keyboard movement keys give
## an 8-way vector that spans the whole circle.

const AXIS_DEADZONE := 0.2
const STICK_DEADZONE := 0.35


## Resolves the aim direction for this tick. `move` is the movement vector
## (keyboard keys or left stick), `stick` the second stick, `pointer_vector` the
## direction from the player to the mouse cursor. `fallback` is kept when the
## player gives no aim input at all (the last aim direction).
static func resolve(
	move: Vector2,
	stick: Vector2,
	has_stick: bool,
	pointer_aim: bool,
	pointer_vector: Vector2,
	fallback: Vector2
) -> Vector2:
	if pointer_aim and pointer_vector.length_squared() > 0.000001:
		return pointer_vector.normalized()
	if has_stick and stick.length() >= STICK_DEADZONE:
		return stick.normalized()
	var x := 0.0
	var y := 0.0
	if absf(move.x) > AXIS_DEADZONE:
		x = move.x
	if absf(move.y) > AXIS_DEADZONE:
		y = move.y
	if x == 0.0 and y == 0.0:
		if fallback.length_squared() > 0.000001:
			return fallback.normalized()
		return Vector2.RIGHT
	return Vector2(x, y).normalized()


## Raw 8-way aim vector from movement keys (zero when no key is held).
static func key_axis(move: Vector2) -> Vector2:
	var x := 0.0
	var y := 0.0
	if absf(move.x) > AXIS_DEADZONE:
		x = move.x
	if absf(move.y) > AXIS_DEADZONE:
		y = move.y
	if x == 0.0 and y == 0.0:
		return Vector2.ZERO
	return Vector2(x, y).normalized()


## Rotates `from` toward `to` by at most `max_radians` (shortest arc). Used by
## the keyboard aim smoothing so 8-way keys sweep through the angles between.
static func smooth_toward(from: Vector2, to: Vector2, max_radians: float) -> Vector2:
	if to.length_squared() < 0.000001:
		return from
	if from.length_squared() < 0.000001:
		return to.normalized()
	var diff := from.angle_to(to.normalized())
	if absf(diff) <= max_radians:
		return to.normalized()
	return from.rotated(signf(diff) * max_radians).normalized()
