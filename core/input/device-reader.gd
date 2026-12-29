class_name DeviceReader
extends RefCounted
## Reads physical devices into RawDeviceState snapshots. This is the only place
## in the code base that touches the Input singleton for player controls.
## A scheme binds movement, JUMP, DASH and (setups 3 and 4) THROW / GRAB.
## Gamepads read a separate right stick for aiming, so moving and aiming can
## happen at the same time.


static func read(scheme: InputScheme, pointer_world: Vector2, out_state: RawDeviceState) -> void:
	out_state.clear()
	out_state.pointer_world = pointer_world
	match scheme.device_kind:
		InputScheme.DeviceKind.KEYBOARD, InputScheme.DeviceKind.KEYBOARD_MOUSE:
			_read_keyboard_and_mouse(scheme, out_state)
		InputScheme.DeviceKind.GAMEPAD:
			_read_gamepad(scheme, out_state)


static func _read_keyboard_and_mouse(scheme: InputScheme, out_state: RawDeviceState) -> void:
	out_state.connected = true
	var left := false
	var right := false
	var up := false
	var down := false
	for binding in scheme.key_bindings:
		if binding == null:
			continue
		var held := Input.is_key_pressed(binding.key)
		match binding.action:
			InputAction.Kind.LEFT:
				left = left or held
			InputAction.Kind.RIGHT:
				right = right or held
			InputAction.Kind.UP:
				up = up or held
			InputAction.Kind.DOWN:
				down = down or held
			InputAction.Kind.JUMP:
				out_state.jump_held = out_state.jump_held or held
			InputAction.Kind.DASH:
				out_state.dash_held = out_state.dash_held or held
			InputAction.Kind.THROW:
				out_state.throw_held = out_state.throw_held or held
			InputAction.Kind.GRAB:
				out_state.grab_held = out_state.grab_held or held
	for binding in scheme.mouse_bindings:
		if binding == null:
			continue
		var held := Input.is_mouse_button_pressed(binding.button)
		match binding.action:
			InputAction.Kind.JUMP:
				out_state.jump_held = out_state.jump_held or held
			InputAction.Kind.DASH:
				out_state.dash_held = out_state.dash_held or held
			InputAction.Kind.THROW:
				out_state.throw_held = out_state.throw_held or held
			InputAction.Kind.GRAB:
				out_state.grab_held = out_state.grab_held or held
			_:
				pass
	out_state.move_x = (1.0 if right else 0.0) - (1.0 if left else 0.0)
	out_state.move_y = (1.0 if down else 0.0) - (1.0 if up else 0.0)


static func _read_gamepad(scheme: InputScheme, out_state: RawDeviceState) -> void:
	var layout := scheme.gamepad_layout
	var device := scheme.device_index
	if layout == null or not Input.get_connected_joypads().has(device):
		return
	out_state.connected = true
	var axis_x := Input.get_joy_axis(device, layout.move_x_axis)
	var axis_y := Input.get_joy_axis(device, layout.move_y_axis)
	if absf(axis_x) < layout.deadzone:
		axis_x = 0.0
	if absf(axis_y) < layout.deadzone:
		axis_y = 0.0
	var dpad_x := 0.0
	if Input.is_joy_button_pressed(device, layout.left_button):
		dpad_x -= 1.0
	if Input.is_joy_button_pressed(device, layout.right_button):
		dpad_x += 1.0
	var dpad_y := 0.0
	if Input.is_joy_button_pressed(device, layout.up_button):
		dpad_y -= 1.0
	if Input.is_joy_button_pressed(device, layout.down_button):
		dpad_y += 1.0
	out_state.move_x = clampf(axis_x + dpad_x, -1.0, 1.0)
	out_state.move_y = clampf(axis_y + dpad_y, -1.0, 1.0)
	# The right stick aims independently of movement.
	var aim_x := Input.get_joy_axis(device, layout.aim_x_axis)
	var aim_y := Input.get_joy_axis(device, layout.aim_y_axis)
	if Vector2(aim_x, aim_y).length() < layout.aim_deadzone:
		aim_x = 0.0
		aim_y = 0.0
	out_state.aim_x = aim_x
	out_state.aim_y = aim_y
	out_state.jump_held = Input.is_joy_button_pressed(device, layout.jump_button)
	out_state.dash_held = Input.is_joy_button_pressed(device, layout.dash_button)
	if scheme.button_setup >= 3:
		out_state.throw_held = Input.is_joy_button_pressed(device, layout.throw_button)
	if scheme.button_setup >= 4:
		out_state.grab_held = Input.is_joy_button_pressed(device, layout.grab_button)


## True when this snapshot should make an unassigned scheme join the game.
static func is_join_pressed(previous: RawDeviceState, current: RawDeviceState, scheme: InputScheme) -> bool:
	if not current.connected:
		return false
	if scheme.join_uses_pointer_only:
		return current.dash_held and not previous.dash_held
	return (
		(current.jump_held and not previous.jump_held)
		or (current.dash_held and not previous.dash_held)
	)


## Writes the intent of an assigned scheme into `intent` using previous/current snapshots.
static func write_intent(
	scheme: InputScheme,
	previous: RawDeviceState,
	current: RawDeviceState,
	aim_origin: Vector2,
	has_origin: bool,
	intent: PlayerIntent
) -> void:
	var connected := current.connected
	intent.move_x = current.move_x if connected else 0.0
	intent.move_y = current.move_y if connected else 0.0
	var jump := current.jump_held and connected
	var dash := current.dash_held and connected
	var throw := current.throw_held and connected
	var grab := current.grab_held and connected
	if scheme.button_setup == 3:
		# Three-button setup: one button both grabs and throws.
		grab = throw
	intent.jump_held = jump
	intent.jump_pressed = jump and not previous.jump_held
	intent.dash_held = dash
	intent.dash_pressed = dash and not previous.dash_held
	intent.throw_held = throw
	intent.throw_pressed = throw and not previous.throw_held
	intent.throw_released = previous.throw_held and not throw
	intent.grab_held = grab
	intent.grab_pressed = grab and not previous.grab_held
	intent.dash_is_throw = scheme.button_setup == 2
	intent.aim_x = current.aim_x if connected else 0.0
	intent.aim_y = current.aim_y if connected else 0.0
	intent.has_aim_stick = connected and scheme.device_kind == InputScheme.DeviceKind.GAMEPAD
	intent.pointer_aim = false
	intent.pointer_vector = Vector2.ZERO
	if scheme.device_kind == InputScheme.DeviceKind.KEYBOARD_MOUSE and has_origin:
		var to_pointer := current.pointer_world - aim_origin
		if to_pointer.length() > scheme.pointer_deadzone:
			intent.pointer_aim = true
			intent.pointer_vector = to_pointer.normalized()
