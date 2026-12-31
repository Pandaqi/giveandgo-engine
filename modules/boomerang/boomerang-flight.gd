class_name BoomerangFlight
extends RefCounted
## Dimension-agnostic boomerang throw simulation in planar space. Both the
## 2.5D game (planar = screen XY pixels) and the 3D game (planar = ground XZ
## metres) step this class and only draw its `pos` in their own space. It owns
## the rules: outbound flight, timed or called return, homing acceleration
## across wrap seams, the catch and perfect catch, and one hit per target per
## throw. A catch inside the timed perfect band is only perfect when the
## owner made an active catch attempt (`active_catch`: a THROW or DASH press
## in the last moments of the return); a plain return is a normal catch.
## `step()` returns an event dictionary; no node is touched here.

## Homing speed limits in planar units per second. 2D games keep the pixel
## defaults; the 3D game scales them to metres (see unit_scale users).
var min_home_speed: float = 380.0
var max_home_speed: float = 940.0

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var owner_pos: Vector2 = Vector2.ZERO
var held: bool = true
var homing: bool = false
var elapsed: float = 0.0
var home_speed: float = 0.0
var outbound_speed: float = 560.0
var return_delay: float = 0.55
var return_accel: float = 1500.0
var catch_radius: float = 26.0
var perfect_window: float = 0.16
var hit_radius: float = 12.0
var target_radius: float = 22.0
## Wrap period per axis in planar units (zero = no wrap on that axis).
var wrap_size: Vector2 = Vector2.ZERO
var hits_this_throw: int = 0
var hit_ids: Array[int] = []
var _perfect_band: bool = false


## Puts the boomerang in the owner's hand at `owner` and clears throw state.
func hold(owner: Vector2) -> void:
	owner_pos = owner
	pos = owner
	vel = Vector2.ZERO
	held = true
	homing = false
	elapsed = 0.0
	home_speed = 0.0
	hits_this_throw = 0
	hit_ids.clear()
	_perfect_band = false


## Moves the owner (carried hand or homing target).
func set_owner_pos(owner: Vector2) -> void:
	owner_pos = owner
	if held:
		pos = owner


## Throws from the owner (or `from`) along the planar `aim` vector.
func launch(aim: Vector2, from: Vector2 = owner_pos) -> void:
	pos = from
	vel = BoomerangMath.aim_direction(aim) * outbound_speed
	held = false
	homing = false
	elapsed = 0.0
	home_speed = 0.0
	hits_this_throw = 0
	hit_ids.clear()
	_perfect_band = false


## Empty-hand THROW press: starts homing now instead of waiting the delay.
func recall() -> bool:
	if held or homing:
		return false
	homing = true
	elapsed = maxf(elapsed, return_delay)
	home_speed = clampf(vel.length() * 0.6, min_home_speed, max_home_speed)
	return true


## Seconds until the catch radius, or -1 while not homing.
func time_to_catch() -> float:
	if held or not homing:
		return -1.0
	var distance := BoomerangMath.wrap_delta(pos, owner_pos, wrap_size).length()
	return BoomerangMath.time_to_catch(distance, catch_radius, home_speed)


## Advances the flight by `delta` seconds. `targets` maps an int target id to
## its planar position. `active_catch` is true while the owner is making an
## active catch attempt (pressed THROW or DASH just now). Returns
## `{caught, perfect, homing, hits}` where `hits` holds target ids touched for
## the first time in this throw.
func step(delta: float, targets: Dictionary = {}, active_catch: bool = false) -> Dictionary:
	var new_hits: Array[int] = []
	if held:
		return {"caught": false, "perfect": false, "homing": false, "hits": new_hits}
	elapsed += delta
	if not homing and elapsed >= return_delay:
		homing = true
		home_speed = clampf(vel.length() * 0.6, min_home_speed, max_home_speed)
	if homing:
		var offset := BoomerangMath.wrap_delta(pos, owner_pos, wrap_size)
		var distance := offset.length()
		if BoomerangMath.in_perfect_window(distance, catch_radius, home_speed, perfect_window):
			_perfect_band = true
		if BoomerangMath.in_catch_range(distance, catch_radius):
			var perfect := _perfect_band and active_catch
			_perfect_band = false
			pos = owner_pos
			vel = Vector2.ZERO
			held = true
			homing = false
			elapsed = 0.0
			home_speed = 0.0
			return {"caught": true, "perfect": perfect, "homing": false, "hits": new_hits}
		home_speed = BoomerangMath.homing_speed(home_speed, return_accel, delta, max_home_speed)
		vel = offset / maxf(distance, 0.001) * home_speed
	pos = BoomerangMath.wrap_point(pos + vel * delta, wrap_size)
	for id: int in targets.keys():
		if hit_ids.has(id):
			continue
		var target_pos: Vector2 = targets[id]
		if BoomerangMath.wrap_delta(pos, target_pos, wrap_size).length() <= hit_radius + target_radius:
			hit_ids.append(id)
			hits_this_throw += 1
			new_hits.append(id)
	return {"caught": false, "perfect": false, "homing": homing, "hits": new_hits}
