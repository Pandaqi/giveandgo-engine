class_name PodBehavior
extends EnemyBehavior
## Puff Pod: a balloon drifter that floats toward the nearest player. When a
## player it can see comes within burst_trigger it stops and swells for
## burst_swell seconds, then bursts into a ring of burst_shots thorn orbs.
## Popping it with a ball (or stomping it) bursts it at once.

var _phase: float = 0.0
var _swell_left: float = 0.0
var _burst_done: bool = false


func setup(enemy: Enemy) -> void:
	_phase = enemy.random_float(0.0, TAU)
	_swell_left = 0.0
	_burst_done = false


func flying() -> bool:
	return true


func tick(enemy: Enemy, delta: float) -> void:
	if enemy.spec == null:
		return
	var spec := enemy.spec
	_phase += delta * spec.fly_wobble_speed
	var to_target := enemy.delta_to(enemy.target_position)
	var reach := maxf(spec.burst_trigger, 0.0)
	var close := reach > 0.0 and to_target.length() <= reach and enemy.sees_target(reach, reach)
	if reach > 0.0 and spec.burst_swell > 0.0:
		if _swell_left > 0.0:
			_swell_left = maxf(0.0, _swell_left - delta)
			enemy.velocity = enemy.velocity.move_toward(Vector2.ZERO, spec.accel * 1.5 * delta)
			if not close:
				_swell_left = 0.0
			elif _swell_left <= 0.0:
				enemy.force_defeat(-1, &"burst")
				return
			enemy.move_free(delta)
			return
		if close:
			_swell_left = spec.burst_swell
			enemy.move_free(delta)
			return
	var desired := Vector2.ZERO
	if to_target.length_squared() > 1.0:
		desired = to_target.normalized() * spec.fly_speed * enemy.speed_scale
	desired.y += sin(_phase) * spec.fly_wobble
	enemy.velocity = enemy.velocity.move_toward(desired, maxf(spec.accel, 60.0) * delta)
	enemy.face(enemy.velocity.x)
	enemy.move_free(delta)


## Emits a ring of thorn shots when the pod bursts (by ball, stomp or swell).
func on_defeated(enemy: Enemy, _source: StringName) -> void:
	if _burst_done or enemy.spec == null or enemy.spec.burst_shots <= 0:
		return
	_burst_done = true
	var count := maxi(enemy.spec.burst_shots, 1)
	for index in count:
		var angle := TAU * float(index) / float(count) + _phase
		var dir := Vector2(cos(angle), sin(angle))
		enemy.shot_requested.emit(enemy, enemy.global_position, dir)


func on_slow_ball(enemy: Enemy, ball: Ball, reach: float) -> bool:
	if enemy.spec == null or enemy.deflect_lock > 0.0:
		return false
	var spec := enemy.spec
	ball.apply_deflection(enemy.global_position, spec.deflect_speed, spec.deflect_retain, spec.deflect_upward, reach)
	enemy.deflect_lock = spec.deflect_cooldown
	enemy.emit_deflected()
	return true
