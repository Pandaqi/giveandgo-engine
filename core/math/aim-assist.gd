class_name AimAssist
extends RefCounted
## Gentle aim magnetism shared by every mode (and reusable in later games).
## Pure math, no nodes: callers pass the aim origin, the raw unit direction
## and the list of target points (monsters, arcade targets, gates).
##
## While aiming, a subtle pull turns the direction toward the best target
## inside a wide cone. The pull is strongest when the target is centred and
## close, and fades smoothly to zero at the cone edge and at maximum range.
## On release a tighter, stronger snap cleans up the last few degrees. Both
## effects scale with `strength` (0 = exactly the raw direction, 1 = full
## helper), so difficulty modes fade the helper out completely on the
## hardest one. Fixed tuning lives in PlayerTune ("Aim Assist" group).


## Pull applied while holding the aim.
static func adjust(origin: Vector2, direction: Vector2, targets: Array[Vector2], strength: float,
		tune: PlayerTune, wrap_size: Vector2 = Vector2.ZERO, wrap_x: bool = false, wrap_y: bool = false) -> Vector2:
	if strength <= 0.0 or tune == null:
		return direction
	return _pull(origin, direction, targets, strength, tune.aim_assist_range,
		deg_to_rad(tune.aim_assist_degrees), tune.aim_assist_pull, tune.aim_assist_curve, wrap_size, wrap_x, wrap_y)


## Final snap applied when the throw button is released: a narrower cone with
## a stronger pull, so a near miss on a centred target becomes a hit.
static func release_adjust(origin: Vector2, direction: Vector2, targets: Array[Vector2], strength: float,
		tune: PlayerTune, wrap_size: Vector2 = Vector2.ZERO, wrap_x: bool = false, wrap_y: bool = false) -> Vector2:
	if strength <= 0.0 or tune == null:
		return direction
	return _pull(origin, direction, targets, strength, tune.aim_assist_range,
		deg_to_rad(tune.aim_release_degrees), tune.aim_release_pull, 0.6, wrap_size, wrap_x, wrap_y)


## Continuous curve helper for a ball in flight: turns `velocity` toward the
## best target inside a cone around the flight direction by at most
## `turn_rate * strength * weight * delta` radians. Speed is kept unchanged.
static func curve_velocity(origin: Vector2, velocity: Vector2, targets: Array[Vector2], strength: float,
		max_range: float, cone: float, turn_rate: float, delta: float,
		wrap_size: Vector2 = Vector2.ZERO, wrap_x: bool = false, wrap_y: bool = false) -> Vector2:
	if strength <= 0.0 or velocity.length_squared() < 1.0 or targets.is_empty() or turn_rate <= 0.0:
		return velocity
	var dir := velocity.normalized()
	var base_angle := dir.angle()
	var best_weight := 0.0
	var best_offset := 0.0
	for target: Vector2 in targets:
		var delta_pos := target - origin
		if wrap_x or wrap_y:
			delta_pos = WrapMath.nearest_delta(origin, target, wrap_size, wrap_x, wrap_y)
		var distance := delta_pos.length()
		if distance < 1.0 or distance > max_range:
			continue
		var offset := angle_difference(base_angle, delta_pos.angle())
		var off_angle := absf(offset)
		if off_angle >= cone:
			continue
		var weight := pow(1.0 - off_angle / cone, 1.4) * lerpf(1.0, 0.5, distance / max_range)
		if weight > best_weight:
			best_weight = weight
			best_offset = offset
	if best_weight <= 0.0:
		return velocity
	var max_turn := turn_rate * strength * best_weight * delta
	var turn := clampf(best_offset, -max_turn, max_turn)
	return dir.rotated(turn) * velocity.length()


static func _pull(origin: Vector2, direction: Vector2, targets: Array[Vector2], strength: float,
		max_range: float, cone: float, pull: float, curve: float,
		wrap_size: Vector2, wrap_x: bool, wrap_y: bool) -> Vector2:
	if strength <= 0.0 or max_range <= 0.0 or cone <= 0.0 or pull <= 0.0 or direction.length_squared() < 0.0001:
		return direction
	var dir := direction.normalized()
	var base_angle := dir.angle()
	var best_weight := 0.0
	var best_offset := 0.0
	for target: Vector2 in targets:
		var delta := target - origin
		if wrap_x or wrap_y:
			delta = WrapMath.nearest_delta(origin, target, wrap_size, wrap_x, wrap_y)
		var distance := delta.length()
		if distance < 1.0 or distance > max_range:
			continue
		var offset := angle_difference(base_angle, delta.angle())
		var off_angle := absf(offset)
		if off_angle >= cone:
			continue
		var weight := pow(1.0 - off_angle / cone, curve) * lerpf(1.0, 0.6, distance / max_range)
		if weight > best_weight:
			best_weight = weight
			best_offset = offset
	if best_weight <= 0.0:
		return direction
	var gain := clampf(strength * pull * best_weight, 0.0, 0.95)
	return dir.rotated(best_offset * gain)
