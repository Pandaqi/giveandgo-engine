class_name InputCatalog
extends Resource
## Every input device and global shortcut the game knows about. Each family
## comes in three button setups: 2 (JUMP + DASH/THROW), 3 (+ THROW/GRAB) and
## 4 (+ separate GRAB and THROW).

const DEFAULT_CATALOG_PATH := "res://giveandgo-engine/core/input/data/input-catalog.tres"

@export var schemes: Array[InputScheme] = []
@export var gamepad_template: InputScheme
@export var gamepad_templates: Array[InputScheme] = []
@export_range(0, 8, 1) var max_gamepads: int = 4
@export var start_key: Key = KEY_ENTER
@export var pause_key: Key = KEY_ESCAPE
@export var restart_key: Key = KEY_R
@export var lab_key: Key = KEY_F3
@export var debug_overlay_key: Key = KEY_F1
@export var debug_panel_key: Key = KEY_F2
@export var start_joy_button: int = JOY_BUTTON_START
@export var pause_joy_button: int = JOY_BUTTON_START


static func load_default() -> InputCatalog:
	var catalog: InputCatalog = null
	if ResourceLoader.exists(DEFAULT_CATALOG_PATH):
		catalog = load(DEFAULT_CATALOG_PATH) as InputCatalog
	if catalog == null:
		catalog = build_fallback()
	if catalog.gamepad_templates.is_empty() and catalog.gamepad_template != null:
		catalog.gamepad_templates.append(catalog.gamepad_template)
	return catalog


## The gamepad template for a button setup (falls back to the two-button one).
func gamepad_for(button_setup: int) -> InputScheme:
	for template in gamepad_templates:
		if template != null and template.button_setup == button_setup:
			return template
	if gamepad_template != null:
		return gamepad_template
	return gamepad_templates[0] if not gamepad_templates.is_empty() else null


## Minimal built-in catalog so the game still runs with no data files at all.
static func build_fallback() -> InputCatalog:
	var catalog := InputCatalog.new()
	catalog.schemes = [
		_keyboard_left(2), _keyboard_left(3), _keyboard_left(4),
		_keyboard_right(2), _keyboard_right(3), _keyboard_right(4),
		_keyboard_mouse(2), _keyboard_mouse(3), _keyboard_mouse(4),
	]
	for setup: int in [2, 3, 4]:
		catalog.gamepad_templates.append(_gamepad(setup))
	catalog.gamepad_template = catalog.gamepad_templates[0]
	return catalog


static func _scheme(base_id: String, label: String, hint: String, family: String, kind: InputScheme.DeviceKind, setup: int) -> InputScheme:
	var scheme := InputScheme.new()
	scheme.id = StringName(base_id if setup == 2 else "%s-%d" % [base_id, setup])
	scheme.label = label
	scheme.hint = hint
	scheme.family = StringName(family)
	scheme.device_kind = kind
	scheme.button_setup = setup
	return scheme


static func _keyboard_left(setup: int) -> InputScheme:
	var hint := "A/D move · W/S aim · Space jump · L dash/throw"
	if setup == 3:
		hint = "A/D move · W/S aim · Space jump · L dash · K throw/grab"
	elif setup == 4:
		hint = "A/D move · W/S aim · Space jump · L dash · J grab · K throw"
	var scheme := _scheme("kb-left", "Keyboard Left", hint, "kb-left", InputScheme.DeviceKind.KEYBOARD, setup)
	scheme.key_bindings = [
		_make_key(InputAction.Kind.LEFT, KEY_A),
		_make_key(InputAction.Kind.RIGHT, KEY_D),
		_make_key(InputAction.Kind.UP, KEY_W),
		_make_key(InputAction.Kind.DOWN, KEY_S),
		_make_key(InputAction.Kind.JUMP, KEY_SPACE),
	]
	_add_action_keys(scheme, setup, [KEY_L], [KEY_K], [KEY_J])
	return scheme


static func _keyboard_right(setup: int) -> InputScheme:
	var hint := "Arrows move/aim · R-Shift jump · . or / dash/throw"
	if setup == 3:
		hint = "Arrows move/aim · R-Shift jump · / dash · , throw/grab"
	elif setup == 4:
		hint = "Arrows move/aim · R-Shift jump · / dash · . grab · , throw"
	var scheme := _scheme("kb-right", "Keyboard Right", hint, "kb-right", InputScheme.DeviceKind.KEYBOARD, setup)
	scheme.key_bindings = [
		_make_key(InputAction.Kind.LEFT, KEY_LEFT),
		_make_key(InputAction.Kind.RIGHT, KEY_RIGHT),
		_make_key(InputAction.Kind.UP, KEY_UP),
		_make_key(InputAction.Kind.DOWN, KEY_DOWN),
		_make_key(InputAction.Kind.JUMP, KEY_SHIFT),
	]
	if setup == 2:
		scheme.key_bindings.append(_make_key(InputAction.Kind.DASH, KEY_PERIOD))
	_add_action_keys(scheme, setup, [KEY_SLASH], [KEY_COMMA], [KEY_PERIOD])
	return scheme


static func _keyboard_mouse(setup: int) -> InputScheme:
	var hint := "WASD move · mouse aim · Space jump · LMB/Shift dash/throw"
	if setup == 3:
		hint = "WASD move · mouse aim · Space jump · LMB/Shift dash · RMB throw/grab"
	elif setup == 4:
		hint = "WASD move · mouse aim · Space jump · LMB/Shift dash · RMB grab · E throw"
	var scheme := _scheme("kb-mouse", "Keyboard + Mouse", hint, "kb-left", InputScheme.DeviceKind.KEYBOARD_MOUSE, setup)
	scheme.join_uses_pointer_only = true
	scheme.key_bindings = [
		_make_key(InputAction.Kind.LEFT, KEY_A),
		_make_key(InputAction.Kind.RIGHT, KEY_D),
		_make_key(InputAction.Kind.UP, KEY_W),
		_make_key(InputAction.Kind.DOWN, KEY_S),
		_make_key(InputAction.Kind.JUMP, KEY_SPACE),
		_make_key(InputAction.Kind.DASH, KEY_SHIFT),
	]
	scheme.mouse_bindings = [_make_mouse(InputAction.Kind.DASH, MOUSE_BUTTON_LEFT)]
	if setup >= 3:
		scheme.mouse_bindings.append(_make_mouse(InputAction.Kind.THROW, MOUSE_BUTTON_RIGHT))
	if setup == 4:
		scheme.mouse_bindings.append(_make_mouse(InputAction.Kind.GRAB, MOUSE_BUTTON_RIGHT))
		scheme.key_bindings.append(_make_key(InputAction.Kind.THROW, KEY_E))
	return scheme


static func _gamepad(setup: int) -> InputScheme:
	var hint := "L-stick move · R-stick aim · A jump · RB dash/throw"
	if setup == 3:
		hint = "L-stick move · R-stick aim · A jump · RB dash · Y throw/grab"
	elif setup == 4:
		hint = "L-stick move · R-stick aim · A jump · RB dash · X grab · Y throw"
	var pad := InputScheme.new()
	pad.id = StringName("gamepad" if setup == 2 else "gamepad-%d" % setup)
	pad.label = "Gamepad"
	pad.hint = hint
	pad.device_kind = InputScheme.DeviceKind.GAMEPAD
	pad.button_setup = setup
	pad.gamepad_layout = GamepadLayout.new()
	return pad


## Appends DASH plus the THROW (setups 3 and 4) and GRAB (setup 4) keys.
static func _add_action_keys(scheme: InputScheme, setup: int, dash_keys: Array, throw_keys: Array, grab_keys: Array) -> void:
	for key: Key in dash_keys:
		scheme.key_bindings.append(_make_key(InputAction.Kind.DASH, key))
	if setup >= 3:
		for key: Key in throw_keys:
			scheme.key_bindings.append(_make_key(InputAction.Kind.THROW, key))
	if setup >= 4:
		for key: Key in grab_keys:
			scheme.key_bindings.append(_make_key(InputAction.Kind.GRAB, key))


static func _make_key(action: InputAction.Kind, key: Key) -> KeyBinding:
	var binding := KeyBinding.new()
	binding.action = action
	binding.key = key
	return binding


static func _make_mouse(action: InputAction.Kind, button: MouseButton) -> MouseBinding:
	var binding := MouseBinding.new()
	binding.action = action
	binding.button = button
	return binding
