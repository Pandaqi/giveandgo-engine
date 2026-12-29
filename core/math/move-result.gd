class_name MoveResult
extends RefCounted
## Outcome of one TileMover.move call: where the body ended up and what it hit.
## hit_x: +1 blocked moving right, -1 blocked moving left.
## hit_y: +1 blocked moving down (floor), -1 blocked moving up (ceiling).

var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var hit_x: int = 0
var hit_y: int = 0
## Tile kind of the blocking surface (0 = plain solid fallback).
var surface: int = 0
