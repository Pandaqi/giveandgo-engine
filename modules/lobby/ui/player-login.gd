class_name PlayerLogin
extends Control
## Login screen that comes BEFORE the campaign: every joined player gets a
## seat card with their character and colour, readies up with JUMP, and the
## control setup (2, 3 or 4 buttons) is picked once for everyone. LEFT/RIGHT
## cycles the colour, UP/DOWN the character, JUMP readies up (changing a pick
## clears ready again), DASH leaves the login. Once every joined player is
## ready the run moves on to the world map. Owns the PlayerPicks table.

signal button_setup_changed(button_setup: int)

const LAYOUT_SIZE := Vector2(1280.0, 720.0)
const CARD_SIZE := Vector2(272.0, 350.0)
const COMPACT_CARD_SIZE := Vector2(556.0, 84.0)
const PORTRAIT_SIZE := Vector2(124.0, 124.0)
const ICON_CHECK := "res://giveandgo-engine/modules/campaign/art/icon_check.png"
## Control-setup labels and notes by button count (index 0 = 2 buttons .. 2 = 4).
const SETUP_LABELS: Array[String] = ["2 BUTTONS", "3 BUTTONS", "4 BUTTONS"]
const SETUP_NOTES: Array[String] = [
	"DASH also throws: hold it to aim, release to throw",
	"Separate THROW/GRAB button next to DASH",
	"Separate GRAB and THROW buttons next to DASH",
]

static func _setup_index(buttons: int) -> int:
	return clampi(buttons - 2, 0, SETUP_LABELS.size() - 1)


static func _setup_label(buttons: int) -> String:
	return SETUP_LABELS[_setup_index(buttons)]


static func _setup_note(buttons: int) -> String:
	return SETUP_NOTES[_setup_index(buttons)]


## Corner sticker on the login screen; the game's mode catalog overrides it.
var sticker_text: String = "GRAB · PASS · POP!"
var picks := PlayerPicks.new()
## Text shown above the cards; the shared login screen sets these per mode.
var heading_text: String = "KICKBACK!"
var subtitle_text: String = "PICK A FIGHTER   ·   A COLOUR   ·   GET READY"
var ready_text: String = "Everyone is ready — let's go!"
var min_players: int = 1
var _ui: UiTune
var _player_tune: PlayerTune
var _textures: Dictionary = {}
var _last_x: Dictionary = {}
var _last_y: Dictionary = {}
var _entered: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func setup(ui: UiTune, player_tune: PlayerTune = null) -> void:
	_ui = ui
	_player_tune = player_tune
	UiKit.apply_theme(self, ui)


## Shows the login screen for the joined slots and builds the cards.
func open(ui: UiTune, player_tune: PlayerTune, hub: InputHub, slots: Array) -> void:
	_ui = ui
	_player_tune = player_tune
	_last_x.clear()
	_last_y.clear()
	_entered = false
	picks.clear()
	for slot: Variant in slots:
		picks.reset_slot(int(slot))
	visible = true
	refresh(hub, slots, true)


func close() -> void:
	visible = false


func handle_join(slot: int) -> void:
	picks.reset_slot(slot)


func handle_leave(slot: int) -> void:
	picks.clear_slot(slot)


## Reads every joined slot's intent for one tick. Returns
## {"leave": [slots], "changed": bool, "start": bool}; "start" is true when
## at least one player is in and everyone is ready. Q / E switch the button
## setup for the whole group.
func poll(hub: InputHub, can_ready: bool, keys: MenuKeys = null) -> Dictionary:
	var leave: Array[int] = []
	var dirty := false
	if keys != null and hub != null:
		if keys.pressed_once(KEY_Q):
			button_setup_changed.emit(clampi(hub.button_setup() - 1, 2, 4))
		elif keys.pressed_once(KEY_E):
			button_setup_changed.emit(clampi(hub.button_setup() + 1, 2, 4))
	var slots := hub.assigned_slots()
	for slot in slots:
		var intent := hub.intent_for_slot(slot)
		if intent == null:
			continue
		if intent.dash_pressed:
			leave.append(int(slot))
			continue
		if not picks.has_slot(slot):
			picks.reset_slot(slot)
			dirty = true
		var x := 0
		if intent.move_x < -0.5:
			x = -1
		elif intent.move_x > 0.5:
			x = 1
		if x != int(_last_x.get(slot, 0)):
			_last_x[slot] = x
			if x != 0:
				picks.step_color(slot, x)
				dirty = true
		var y := 0
		var axis_y := intent.aim_y if absf(intent.aim_y) > 0.5 else intent.move_y
		if axis_y < -0.5:
			y = -1
		elif axis_y > 0.5:
			y = 1
		if y != int(_last_y.get(slot, 0)):
			_last_y[slot] = y
			if y != 0:
				picks.step_character(slot, y)
				dirty = true
		if can_ready and intent.jump_pressed:
			picks.set_ready(slot, not picks.is_ready(slot))
			dirty = true
	return {"leave": leave, "changed": dirty, "start": can_ready and slots.size() >= min_players and picks.all_ready(slots)}


## Rebuilds the cards, setup picker and prompt for the current login state.
func refresh(hub: InputHub, slots: Array, can_ready: bool) -> void:
	if _ui == null or hub == null:
		return
	UiKit.clear_children(self)
	UiKit.apply_theme(self, _ui)
	var shade := ColorRect.new()
	shade.color = PopStyle.BACKDROP
	shade.size = LAYOUT_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	PopStyle.add_halftone(self)
	PopStyle.add_burst(self, Vector2(640.0, 88.0), 180.0, Color(_ui.accent, 0.28))
	PopStyle.add_burst(self, Vector2(104.0, 604.0), 120.0, Color(PopStyle.POP_PINK, 0.2), -0.5)
	PopStyle.add_burst(self, Vector2(1176.0, 604.0), 120.0, Color(PopStyle.POP_CYAN, 0.2), 0.5)
	PopStyle.add_checker_strip(self, Vector2(0.0, 0.0), LAYOUT_SIZE.x, _ui.accent)
	PopStyle.add_checker_strip(self, Vector2(0.0, LAYOUT_SIZE.y - 8.0), LAYOUT_SIZE.x, PopStyle.POP_YELLOW)
	PopStyle.add_sticker(self, _ui, sticker_text, Vector2(34.0, 38.0), PopStyle.POP_PINK, -5.0)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size = LAYOUT_SIZE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 7)
	add_child(column)
	var title := UiKit.heading(heading_text, _ui.title_size + 4, _ui.accent, HORIZONTAL_ALIGNMENT_CENTER, 14)
	column.add_child(title)
	var subtitle := UiKit.label_as(subtitle_text, "bold", _ui.body_size - 6, _ui.text, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.add_outline(subtitle, 5)
	UiKit.add_shadow(subtitle, Vector2(2.0, 2.0))
	column.add_child(subtitle)
	var compact := hub.max_players() > 4
	var row: Container
	if compact:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 6)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row = grid
	else:
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 14)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row = line
	column.add_child(row)
	for slot in hub.max_players():
		row.add_child(_make_compact_card(hub, slots, slot) if compact else _make_card(hub, slots, slot))
	column.add_child(_make_setup_row(hub))
	var current_setup := hub.button_setup()
	if _ui.show_controls_hint:
		column.add_child(UiKit.caption(_setup_note(current_setup).to_upper(), _ui.small_size - 1, _ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER))
	var notes := HBoxContainer.new()
	notes.alignment = BoxContainer.ALIGNMENT_CENTER
	notes.add_theme_constant_override("separation", 14)
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(notes)
	notes.add_child(KeyHint.make(_ui, ["←", "→"], "COLOUR", _ui.text))
	notes.add_child(KeyHint.make(_ui, ["↑", "↓"], "FIGHTER", _ui.text))
	notes.add_child(KeyHint.make(_ui, ["JUMP"], "READY", _ui.accent))
	notes.add_child(KeyHint.make(_ui, ["DASH"], "LEAVE", _ui.text_dim))
	var prompt_text := "Press a button on any device to join"
	var prompt_color := _ui.text_dim
	if not slots.is_empty():
		if slots.size() < min_players:
			prompt_text = "Needs %d players — %d more to join" % [min_players, min_players - slots.size()]
			prompt_color = _ui.text
		elif picks.all_ready(slots):
			prompt_text = ready_text
			prompt_color = _ui.good
		elif can_ready:
			prompt_text = "Waiting for everyone to ready up (JUMP)"
			prompt_color = _ui.text
		else:
			prompt_text = "Get ready..."
	var prompt := UiKit.heading(prompt_text, _ui.heading_size - 8, prompt_color, HORIZONTAL_ALIGNMENT_CENTER, 6)
	column.add_child(prompt)
	if not _entered:
		_entered = true
		PopStyle.pop_in(title)
		PopStyle.pop_in(row, 0.06)
		PopStyle.pop_in(prompt, 0.1)


## Compact seat card for 5-8 players: a wide, half-height row in two columns
## with full-size text, so eight seats stay readable without shrinking fonts.
func _make_compact_card(hub: InputHub, slots: Array, slot: int) -> PanelContainer:
	var st := _slot_state(hub, slots, slot)
	var joined: bool = st["joined"]
	var color: Color = st["color"]
	var card := PanelContainer.new()
	card.custom_minimum_size = COMPACT_CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.card_style(_ui, color if joined else Color(0.5, 0.55, 0.8, 1.0), 1.0 if joined else 0.75, 16.0, 8.0))
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(line)
	line.add_child(_make_portrait(int(st["character"]), color if joined else Color(0.42, 0.45, 0.58, 0.65), joined, 64.0))
	var body := VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 2)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(body)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(top)
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_stylebox_override("panel", UiKit.ribbon_style(_ui, color if joined else Color(0.5, 0.55, 0.78, 1.0), 1.0, 16.0, 2.0))
	ribbon.add_child(UiKit.label_as("P%d" % (slot + 1), "bold", _ui.small_size + 1, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER))
	top.add_child(ribbon)
	if joined:
		var is_ready: bool = st["ready"]
		top.add_child(UiKit.heading(str(st["character_name"]).to_upper(), _ui.body_size + 2, color, HORIZONTAL_ALIGNMENT_LEFT, 5))
		top.add_child(UiKit.heading("READY!" if is_ready else "PRESS JUMP", _ui.body_size - 2, _ui.good if is_ready else _ui.accent, HORIZONTAL_ALIGNMENT_LEFT, 5))
		if is_ready:
			top.add_child(_icon(ICON_CHECK, _ui.good, Vector2(20.0, 20.0)))
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 7)
		bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(bottom)
		var swatch := ColorRect.new()
		swatch.color = color
		swatch.custom_minimum_size = Vector2(30.0, 9.0)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom.add_child(swatch)
		bottom.add_child(UiKit.caption(str(st["color_name"]).to_upper(), _ui.small_size, _ui.text_dim))
		var scheme := st["scheme"] as InputScheme
		if scheme != null:
			bottom.add_child(UiKit.caption("%s  ·  %d BUTTONS" % [scheme.label.to_upper(), scheme.button_setup], _ui.small_size - 1, _ui.text_dim))
	else:
		top.add_child(UiKit.heading("JOIN", _ui.body_size + 4, _ui.text_dim, HORIZONTAL_ALIGNMENT_LEFT, 5))
		var hints := HBoxContainer.new()
		hints.add_theme_constant_override("separation", 12)
		hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(hints)
		_add_join_hints(hints, hub)
	return card


## Reads one seat's current look: scheme, joined flag, colour, character, ready.
func _slot_state(hub: InputHub, slots: Array, slot: int) -> Dictionary:
	var scheme := hub.scheme_for_slot(slot)
	var joined := slots.has(slot) or scheme != null
	var color := Color(0.55, 0.6, 0.85, 1.0)
	var character := posmod(slot, PlayerAnim.CHARACTER_COUNT)
	var character_name := "—"
	var color_name := "—"
	var is_ready := false
	if joined:
		if not picks.has_slot(slot):
			picks.reset_slot(slot)
		color = picks.color_of(slot)
		character = picks.character_index_of(slot)
		character_name = picks.character_of(slot)
		color_name = picks.color_name_of(slot)
		is_ready = picks.is_ready(slot)
	elif _player_tune != null:
		color = _player_tune.color_for_slot(slot)
	return {"scheme": scheme, "joined": joined, "color": color, "character": character,
		"character_name": character_name, "color_name": color_name, "ready": is_ready}


func _make_setup_row(hub: InputHub) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(KeyHint.make(_ui, ["Q", "E"], "CONTROLS", _ui.text_dim))
	var current := hub.button_setup()
	for buttons: int in [2, 3, 4]:
		var selected: bool = buttons == current
		var chip := Button.new()
		chip.text = _setup_label(buttons)
		chip.name = "Setup%d" % buttons
		UiKit.style_button(chip, _ui, selected)
		chip.add_theme_font_size_override("font_size", _ui.small_size)
		chip.tooltip_text = _setup_note(buttons)
		chip.pressed.connect(func() -> void: button_setup_changed.emit(buttons))
		row.add_child(chip)
	return row


func _make_card(hub: InputHub, slots: Array, slot: int) -> PanelContainer:
	var st := _slot_state(hub, slots, slot)
	var scheme := st["scheme"] as InputScheme
	var joined: bool = st["joined"]
	var color: Color = st["color"]
	var character: int = st["character"]
	var character_name: String = st["character_name"]
	var color_name: String = st["color_name"]
	var is_ready: bool = st["ready"]
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.card_style(_ui, color if joined else Color(0.5, 0.55, 0.8, 1.0), 1.0 if joined else 0.75, 16.0, 12.0))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)

	# Seat tag on a swallowtail ribbon, with the ready check beside it.
	var ribbon_row := HBoxContainer.new()
	ribbon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ribbon_row.add_theme_constant_override("separation", 6)
	ribbon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(ribbon_row)
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_stylebox_override("panel", UiKit.ribbon_style(_ui, color if joined else Color(0.5, 0.55, 0.78, 1.0), 1.0, 20.0, 4.0))
	ribbon.add_child(UiKit.label_as("P%d" % (slot + 1), "bold", _ui.body_size - 2, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER))
	ribbon_row.add_child(ribbon)
	if joined and is_ready:
		ribbon_row.add_child(_icon(ICON_CHECK, _ui.good, Vector2(22.0, 22.0)))

	column.add_child(_make_portrait(character, color if joined else Color(0.42, 0.45, 0.58, 0.65), joined))

	if joined:
		column.add_child(UiKit.heading(character_name.to_upper(), _ui.body_size + 2, color, HORIZONTAL_ALIGNMENT_CENTER, 5))
		var chip_row := HBoxContainer.new()
		chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
		chip_row.add_theme_constant_override("separation", 7)
		chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var swatch_frame := PanelContainer.new()
		swatch_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch_frame.add_theme_stylebox_override("panel", UiKit.swatch_frame_style(_ui, false))
		var swatch := ColorRect.new()
		swatch.color = color
		swatch.custom_minimum_size = Vector2(46.0, 10.0)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch_frame.add_child(swatch)
		chip_row.add_child(swatch_frame)
		chip_row.add_child(UiKit.caption(color_name.to_upper(), _ui.small_size, _ui.text_dim))
		column.add_child(chip_row)
		var status_text := "READY!" if is_ready else "PRESS JUMP"
		column.add_child(UiKit.heading(status_text, _ui.body_size - 2, _ui.good if is_ready else _ui.accent, HORIZONTAL_ALIGNMENT_CENTER, 5))
		var scheme_label := ""
		if scheme != null:
			scheme_label = "%s  ·  %d BUTTONS" % [scheme.label.to_upper(), scheme.button_setup]
		column.add_child(UiKit.caption(scheme_label, _ui.small_size - 1, _ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		column.add_child(UiKit.heading("JOIN", _ui.body_size + 4, _ui.text_dim, HORIZONTAL_ALIGNMENT_CENTER, 5))
		_add_join_hints(column, hub)
	return card


## Shows the real keys and buttons that claim a free seat: jump or dash on the
## keyboard, A or RB on a gamepad. Without these, new players had to guess.
func _add_join_hints(column: Container, hub: InputHub) -> void:
	var keyboard: Array[String] = []
	var gamepad: Array[String] = []
	if hub != null:
		var hints := hub.join_key_labels()
		for label: Variant in hints.get("keyboard", []):
			keyboard.append(str(label))
		for label: Variant in hints.get("gamepad", []):
			gamepad.append(str(label))
	if not keyboard.is_empty():
		column.add_child(KeyHint.make(_ui, keyboard, "JOIN", _ui.text_dim, _ui.small_size))
	if not gamepad.is_empty():
		column.add_child(KeyHint.make(_ui, gamepad, "PAD", _ui.text_dim, _ui.small_size))


## Character portrait on a two-step pixel pedestal, with a hard drop shadow.
func _make_portrait(character_row: int, tint: Color, joined: bool, px: float = 124.0) -> Control:
	var k := px / PORTRAIT_SIZE.x
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, px)
	holder.size = Vector2(px, px)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for strip in 2:
		var bar := ColorRect.new()
		bar.color = tint.darkened(0.45 + 0.2 * float(strip)) if joined else Color(0.2, 0.22, 0.32, 0.6)
		bar.size = Vector2((108.0 - 34.0 * float(strip)) * k, maxf(6.0 - float(strip), 2.0))
		bar.position = Vector2((px - bar.size.x) * 0.5, px - 8.0 * k + float(strip) * 5.0 * k)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bar)
	var texture := _portrait_texture(character_row, tint)
	var icon_size := Vector2(120.0, 120.0) * k
	for layer in 2:
		var icon := TextureRect.new()
		icon.texture = texture
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = icon_size
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if layer == 0:
			icon.position = Vector2(4.0, 3.0) * k
			icon.modulate = Color(0.02, 0.03, 0.07, 0.75)
		else:
			icon.position = Vector2(1.0, 0.0) * k
			icon.modulate = Color.WHITE if joined else Color(0.42, 0.45, 0.58, 0.65)
		holder.add_child(icon)
	return holder


func _portrait_texture(character_row: int, tint: Color) -> Texture2D:
	var key := "%d:%s" % [character_row, tint.to_html(false)]
	if _textures.has(key):
		return _textures[key] as Texture2D
	var texture := PlayerPortrait.texture(character_row, tint, PlayerAnim.Frame.WAVE)
	_textures[key] = texture
	return texture


func _icon(path: String, tint: Color, icon_size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	if ResourceLoader.exists(path):
		icon.texture = load(path) as Texture2D
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = icon_size
	icon.size = icon_size
	icon.modulate = tint
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon
