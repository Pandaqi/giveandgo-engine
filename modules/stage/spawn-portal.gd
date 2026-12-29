class_name SpawnPortal
extends Node2D
## A visible monster spawn portal. It swirls open at an arena spawn point for
## `open_time` seconds (the telegraph), then the monster jumps out and the
## portal fades for `fade_time` seconds. Drawn in code so it needs no art and
## takes the monster's colour.

var tint: Color = Color(0.82, 0.62, 1.0, 1.0)
var open_time: float = 1.1
var fade_time: float = 0.35
var radius: float = 24.0

var _age: float = 0.0
var _closing: bool = false
var _fade_left: float = 0.0


func _init() -> void:
	z_index = 1
	set_process(false)


## Starts the portal at `at`. It stays open until `close()` is called.
func open(at: Vector2, color: Color, open_for: float, fade_for: float, portal_radius: float) -> void:
	global_position = at
	tint = color
	open_time = maxf(open_for, 0.05)
	fade_time = maxf(fade_for, 0.01)
	radius = maxf(portal_radius, 4.0)
	_age = 0.0
	_closing = false
	_fade_left = fade_time
	visible = true
	set_process(true)
	queue_redraw()


## The monster has jumped out: fade the portal away.
func close() -> void:
	if _closing:
		return
	_closing = true
	_fade_left = fade_time


func is_open() -> bool:
	return not _closing


func is_ready() -> bool:
	return _age >= open_time


func _process(delta: float) -> void:
	_age += delta
	if _closing:
		_fade_left -= delta
		if _fade_left <= 0.0:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var grow := clampf(_age / open_time, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - grow, 3.0)
	var fade := clampf(_fade_left / fade_time, 0.0, 1.0) if _closing else 1.0
	var opened := grow >= 1.0
	var alpha := fade * (0.4 + 0.6 * eased)
	var r := radius * (0.25 + 0.75 * eased) if not _closing else radius * (0.3 + 0.7 * fade)
	# Soft glow and bright core.
	draw_circle(Vector2.ZERO, r * 0.86, Color(tint.r, tint.g, tint.b, 0.16 * alpha))
	draw_circle(Vector2.ZERO, r * 0.52, Color(1.0, 0.97, 1.0, 0.10 * alpha + (0.2 * alpha if opened else 0.0)))
	# Two counter-rotating swirl rings; they spin faster once the portal is ready.
	var spin := _age * (6.0 if opened else 3.4)
	for index in 4:
		var start := spin + float(index) * TAU / 4.0
		draw_arc(Vector2.ZERO, r, start, start + 0.95, 10, Color(tint.r, tint.g, tint.b, alpha), 3.0, true)
	var inner := -spin * 1.35
	for index in 3:
		var start := inner + float(index) * TAU / 3.0
		draw_arc(Vector2.ZERO, r * 0.66, start, start + 1.25, 10, Color(1.0, 0.96, 1.0, alpha * 0.9), 2.0, true)
	# Dark doorway at the centre grows as the portal opens.
	var core := r * (0.16 + 0.26 * eased + 0.04 * sin(_age * 12.0))
	if opened:
		core = r * (0.48 + 0.07 * sin(_age * 20.0))
	draw_circle(Vector2.ZERO, core, Color(0.08, 0.04, 0.16, 0.78 * alpha))
	draw_arc(Vector2.ZERO, core, 0.0, TAU, 20, Color(tint.r, tint.g, tint.b, alpha), 2.0, true)
	# Orbiting sparks.
	for index in 6:
		var angle := _age * (4.6 + float(index % 2) * 1.4) + float(index) * TAU / 6.0
		var orbit := r * (0.92 + 0.18 * sin(_age * 6.0 + float(index)))
		var point := Vector2(cos(angle), sin(angle)) * orbit
		draw_rect(Rect2(point - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(1.0, 0.97, 0.9, alpha))
	# Rising embers while it opens.
	if not opened:
		for index in 4:
			var phase := fmod(float(index) * 0.25 + _age * 1.6, 1.0)
			var x := sin(float(index) * 2.3 + _age * 2.0) * r * 0.7
			var y := r * 0.5 - phase * r * 1.9
			draw_rect(Rect2(Vector2(x, y) - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(tint.r, tint.g, tint.b, alpha * (1.0 - phase)))
