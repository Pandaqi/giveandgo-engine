class_name InputScheme
extends Resource
## One way to control a player: a keyboard half, keyboard + mouse, or a gamepad.
## Schemes in the same `family` share physical keys and cannot be used together.
## Every family exists in three `button_setup` variants: 2 buttons (JUMP and
## DASH, where DASH also grabs and throws), 3 buttons (+ THROW/GRAB) and
## 4 buttons (+ separate GRAB and THROW).

enum DeviceKind {
	KEYBOARD,
	KEYBOARD_MOUSE,
	GAMEPAD,
}

@export var id: StringName = &"scheme"
@export var label: String = "Scheme"
@export var hint: String = ""
@export var family: StringName = &"family"
@export var device_kind: DeviceKind = DeviceKind.KEYBOARD
@export_range(0, 7, 1) var device_index: int = 0
## 2, 3 or 4 action buttons (JUMP, DASH and optionally THROW / GRAB).
@export_range(2, 4, 1) var button_setup: int = 2
@export var key_bindings: Array[KeyBinding] = []
@export var mouse_bindings: Array[MouseBinding] = []
@export var gamepad_layout: GamepadLayout
## When true, only the primary action button (mouse LMB) can join this scheme.
@export var join_uses_pointer_only: bool = false
@export_range(0.0, 64.0, 1.0) var pointer_deadzone: float = 8.0
