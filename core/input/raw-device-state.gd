class_name RawDeviceState
extends RefCounted
## Snapshot of what a device reports right now (before edge detection).

var connected: bool = false
var move_x: float = 0.0
var move_y: float = 0.0
## Right stick (gamepads only), already deadzoned.
var aim_x: float = 0.0
var aim_y: float = 0.0
var jump_held: bool = false
var dash_held: bool = false
var throw_held: bool = false
var grab_held: bool = false
var pointer_world: Vector2 = Vector2.ZERO


func clear() -> void:
	connected = false
	move_x = 0.0
	move_y = 0.0
	aim_x = 0.0
	aim_y = 0.0
	jump_held = false
	dash_held = false
	throw_held = false
	grab_held = false
	pointer_world = Vector2.ZERO


func copy_from(other: RawDeviceState) -> void:
	connected = other.connected
	move_x = other.move_x
	move_y = other.move_y
	aim_x = other.aim_x
	aim_y = other.aim_y
	jump_held = other.jump_held
	dash_held = other.dash_held
	throw_held = other.throw_held
	grab_held = other.grab_held
	pointer_world = other.pointer_world
