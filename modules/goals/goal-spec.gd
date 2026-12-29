class_name GoalSpec
extends Resource
## Data for one bonus gate: what boon it grants, for how long, how long it
## rests afterwards and how it looks. A gate is one tile in size (`radius` is
## half its size: 16 px at the default 32 px tile) and sits grid-aligned in a
## map cell; `shape` picks a circle or a square outline inside that tile.

enum Boon { SPEED, SHIELD, EXTRA_BALL }
enum Shape { CIRCLE, SQUARE }

@export var id: StringName = &"goal"
@export var boon: Boon = Boon.SPEED
@export var shape: Shape = Shape.CIRCLE
@export var label: String = "SPEED"
@export var description: String = ""
@export var color: Color = Color(0.4, 0.9, 1.0, 1.0)
## Half the gate's width and height in pixels: 16 fills one 32 px tile.
@export_range(10.0, 64.0, 1.0) var radius: float = 16.0
@export_range(0.0, 60.0, 0.5) var cooldown: float = 8.0
@export_range(0, 5000, 5) var bonus_score: int = 50
@export_range(0.0, 60.0, 0.5) var boost_duration: float = 8.0
@export_range(1, 5, 1) var shield_charges: int = 1
@export_range(1, 4, 1) var extra_balls: int = 1
