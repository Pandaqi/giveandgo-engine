class_name PlayerIntent
extends RefCounted
## What a player wants to do this physics frame. Actors only read intents, so
## local devices, scripted pilots and (future) network inputs use the same path.
## Actions: JUMP, DASH, THROW and GRAB. In the two-button setup DASH doubles as
## the throw/grab button (`dash_is_throw`): press it while holding to aim
## (movement keys then aim), release it to throw.

var slot: int = 0
var move_x: float = 0.0
var move_y: float = 0.0
var jump_pressed: bool = false
var jump_held: bool = false
var dash_pressed: bool = false
var dash_held: bool = false
var grab_pressed: bool = false
var grab_held: bool = false
var throw_pressed: bool = false
var throw_held: bool = false
var throw_released: bool = false
## True when this player's scheme folds THROW/GRAB onto the DASH button.
var dash_is_throw: bool = true
## Right-stick (second stick) aim vector, fully analog.
var aim_x: float = 0.0
var aim_y: float = 0.0
var has_aim_stick: bool = false
var pointer_aim: bool = false
var pointer_vector: Vector2 = Vector2.ZERO


func move_vector() -> Vector2:
	return Vector2(move_x, move_y)


func stick_vector() -> Vector2:
	return Vector2(aim_x, aim_y)


func clear() -> void:
	move_x = 0.0
	move_y = 0.0
	jump_pressed = false
	jump_held = false
	dash_pressed = false
	dash_held = false
	grab_pressed = false
	grab_held = false
	throw_pressed = false
	throw_held = false
	throw_released = false
	aim_x = 0.0
	aim_y = 0.0
	has_aim_stick = false
	pointer_aim = false
	pointer_vector = Vector2.ZERO


## Copies every action field from another intent (used by scripted pilots).
func copy_from(other: PlayerIntent) -> void:
	slot = other.slot
	move_x = other.move_x
	move_y = other.move_y
	jump_pressed = other.jump_pressed
	jump_held = other.jump_held
	dash_pressed = other.dash_pressed
	dash_held = other.dash_held
	grab_pressed = other.grab_pressed
	grab_held = other.grab_held
	throw_pressed = other.throw_pressed
	throw_held = other.throw_held
	throw_released = other.throw_released
	dash_is_throw = other.dash_is_throw
	aim_x = other.aim_x
	aim_y = other.aim_y
	has_aim_stick = other.has_aim_stick
	pointer_aim = other.pointer_aim
	pointer_vector = other.pointer_vector
