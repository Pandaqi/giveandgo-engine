class_name GamepadLayout
extends Resource
## Which sticks, buttons and axes a gamepad uses. Defaults follow the Xbox layout:
## left stick moves, right stick aims independently, A jumps, RB dashes and the
## face buttons grab/throw in the three- and four-button setups.

@export var move_x_axis: int = JOY_AXIS_LEFT_X
@export var move_y_axis: int = JOY_AXIS_LEFT_Y
@export_range(0.05, 0.95, 0.01) var deadzone: float = 0.3
@export var aim_x_axis: int = JOY_AXIS_RIGHT_X
@export var aim_y_axis: int = JOY_AXIS_RIGHT_Y
@export_range(0.05, 0.95, 0.01) var aim_deadzone: float = 0.35
@export var jump_button: int = JOY_BUTTON_A
@export var dash_button: int = JOY_BUTTON_RIGHT_SHOULDER
@export var throw_button: int = JOY_BUTTON_Y
@export var grab_button: int = JOY_BUTTON_X
@export var up_button: int = JOY_BUTTON_DPAD_UP
@export var down_button: int = JOY_BUTTON_DPAD_DOWN
@export var left_button: int = JOY_BUTTON_DPAD_LEFT
@export var right_button: int = JOY_BUTTON_DPAD_RIGHT


## Copy with the jump and dash buttons swapped (accessibility setting).
func swapped() -> GamepadLayout:
	var copy := duplicate() as GamepadLayout
	copy.jump_button = dash_button
	copy.dash_button = jump_button
	return copy
