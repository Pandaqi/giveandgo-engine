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
