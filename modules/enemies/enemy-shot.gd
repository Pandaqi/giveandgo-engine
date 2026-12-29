class_name EnemyShot
extends Node2D
## A slow glowing orb spat by a Spitter. It wraps with the arena, vanishes on
## solid tiles or when its life runs out, hurts players on contact and is
## destroyed by a ball.

var grid: ArenaGrid
var velocity: Vector2 = Vector2.ZERO
var radius: float = 9.0
var life_left: float = 0.0
var color: Color = Color(1.0, 0.5, 0.22, 1.0)
var active: bool = false
## Position at the start of the last physics tick (swept ball contacts).
var previous_position: Vector2 = Vector2.ZERO
var _age: float = 0.0


func _init() -> void:
	z_index = 4
	visible = false
	set_physics_process(false)


func launch(arena_grid: ArenaGrid, from: Vector2, direction: Vector2, speed: float, shot_radius: float, lifetime: float, tint: Color) -> void:
	grid = arena_grid
	global_position = grid.wrap_point(from) if grid != null else from
	reset_physics_interpolation()
	previous_position = global_position
	velocity = direction.normalized() * speed
	radius = maxf(shot_radius, 1.0)
	life_left = lifetime
	color = tint
	_age = 0.0
	active = true
	visible = true
	set_physics_process(true)
	queue_redraw()


func deactivate() -> void:
	active = false
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not active or grid == null:
		return
	life_left -= delta
	_age += delta
	if life_left <= 0.0:
		deactivate()
		return
	previous_position = global_position
	var before := global_position
	var result := TileMover.move(grid, global_position, Vector2(radius, radius), velocity, delta)
	global_position = result.position
	if SegmentMath.wrap_jumped(before, global_position, grid.size(), grid.wrap_x, grid.wrap_y):
		reset_physics_interpolation()
	if result.hit_x != 0 or result.hit_y != 0:
		deactivate()
		return
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var pulse := 0.85 + 0.15 * sin(_age * 14.0)
	draw_circle(Vector2.ZERO, radius * 1.7 * pulse, Color(color.r, color.g, color.b, 0.22))
	draw_arc(Vector2.ZERO, radius * 1.25 * pulse, 0.0, TAU, 16, Color(color.r, color.g, color.b, 0.7), 2.0, true)
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2(-radius * 0.28, -radius * 0.28), radius * 0.36, Color(1.0, 1.0, 1.0, 0.85))
