class_name MainMenu
extends Node
## Main menu of the game (the project's main scene). Pick a mode (Campaign,
## Versus, Teamshot or Target Rush), jump into the Physics Lab sandbox, open the
## Settings panel or quit. Play modes go to the shared login screen, which
## hands the chosen seats to the mode scene. Mouse, keyboard and gamepad all
## work; the menu is the only place before the one shared login screen.

const LOGIN_SCENE := "res://modules/lobby/login.tscn"
const LAB_SCENE := "res://modules/lab/lab.tscn"
const UI_LAYER := 5
const LAYOUT_SIZE := Vector2(1280.0, 720.0)
const COLUMN_WIDTH := 420.0
const MODE_BY_ID: Dictionary = {
	&"campaign": &"campaign",
	&"versus": &"versus",
	&"arcade": &"arcade",
	&"teamshot": &"teamshot",
}
const ENTRIES: Array[Dictionary] = [
	{"id": &"campaign", "label": "CAMPAIGN", "note": "Co-op waves  ·  1–8 players"},
	{"id": &"versus", "label": "VERSUS", "note": "Free-for-all duel  ·  2–8 players"},
	{"id": &"arcade", "label": "TARGET RUSH", "note": "Arcade score attack  ·  1–8 players"},
	{"id": &"teamshot", "label": "TEAMSHOT", "note": "Co-op score attack  ·  1–8 players"},
	{"id": &"lab", "label": "PHYSICS LAB", "note": "Sandbox  ·  all balls and monsters"},
	{"id": &"settings", "label": "SETTINGS", "note": "Sound, screen, controls and assists"},
	{"id": &"quit", "label": "QUIT", "note": "Close the game"},
]

## Optional overrides for tests: set before adding the node to the tree.
var custom_profile: TuningProfile
var custom_catalog: InputCatalog
## Tests turn this off so activating an entry does not swap the scene.
var navigate_enabled: bool = true

var profile: TuningProfile
var catalog: InputCatalog
var settings: GameSettings
var settings_panel: SettingsPanel

var _pad := MenuPad.new()
var _index: int = 0
var _buttons: Array[Button] = []
var _note: Label


func _ready() -> void:
	_build()


func _build() -> void:
	profile = custom_profile if custom_profile != null else TuningStore.load_default()
	if profile == null:
		profile = TuningProfile.new()
	profile.ensure_valid()
	catalog = custom_catalog if custom_catalog != null else InputCatalog.load_default()
	settings = GameSettings.load_settings()
	settings.apply_audio()
	if profile.ui != null:
		profile.ui.show_controls_hint = settings.show_controls_hint
	var layer := CanvasLayer.new()
	layer.name = "MenuLayer"
	layer.layer = UI_LAYER
	add_child(layer)
	var root := Control.new()
	root.name = "Menu"
	root.size = LAYOUT_SIZE
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.apply_theme(root, profile.ui)
	layer.add_child(root)
	_build_backdrop(root)
	var center := CenterContainer.new()
	center.size = LAYOUT_SIZE
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)
	column.add_child(UiKit.heading("KICKBACK!", profile.ui.title_size + 14, profile.ui.accent, HORIZONTAL_ALIGNMENT_CENTER, 14))
	var subtitle := UiKit.label_as("LOCAL MULTIPLAYER  ·  BALL BOUNCING ACTION", "bold", profile.ui.body_size - 6, profile.ui.text, HORIZONTAL_ALIGNMENT_CENTER)
	UiKit.add_outline(subtitle, 5)
	UiKit.add_shadow(subtitle, Vector2(2.0, 2.0))
	column.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 18.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	for entry in ENTRIES:
		_add_entry(column, entry)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0.0, 12.0)
	gap2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap2)
	_note = UiKit.caption("", profile.ui.small_size + 1, profile.ui.text, HORIZONTAL_ALIGNMENT_CENTER)
	_note.custom_minimum_size = Vector2(COLUMN_WIDTH, 24.0)
	column.add_child(_note)
	var hints := HBoxContainer.new()
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	hints.add_theme_constant_override("separation", 14)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints.add_child(KeyHint.make(profile.ui, ["↑", "↓"], "CHOOSE", profile.ui.text_dim))
	hints.add_child(KeyHint.make(profile.ui, ["ENTER", "A"], "SELECT", profile.ui.text_dim))
	column.add_child(hints)
	settings_panel = SettingsPanel.new()
	settings_panel.name = "SettingsPanel"
	layer.add_child(settings_panel)
	settings_panel.setup(profile.ui, settings)
	settings_panel.changed.connect(_on_settings_changed)
	settings_panel.closed.connect(func() -> void: _pad.reset())
	_select(0)
	PopStyle.pop_in(column)


func _build_backdrop(root: Control) -> void:
	var backdrop := ColorRect.new()
	backdrop.color = PopStyle.BACKDROP
	backdrop.size = LAYOUT_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)
	PopStyle.add_halftone(root)
	PopStyle.add_burst(root, Vector2(640.0, 118.0), 230.0, Color(profile.ui.accent, 0.3))
	PopStyle.add_burst(root, Vector2(188.0, 610.0), 150.0, Color(PopStyle.POP_PINK, 0.22), -0.5)
	PopStyle.add_burst(root, Vector2(1100.0, 590.0), 130.0, Color(PopStyle.POP_CYAN, 0.22), 0.55)
	PopStyle.add_checker_strip(root, Vector2(0.0, 0.0), LAYOUT_SIZE.x, profile.ui.accent)
	PopStyle.add_checker_strip(root, Vector2(0.0, LAYOUT_SIZE.y - 8.0), LAYOUT_SIZE.x, PopStyle.POP_YELLOW)
	PopStyle.add_sticker(root, profile.ui, "LOCAL MAYHEM!", Vector2(38.0, 46.0), PopStyle.POP_YELLOW, -5.0)


func _add_entry(parent: Control, entry: Dictionary) -> void:
	var index := _buttons.size()
	var button := Button.new()
	button.text = str(entry.get("label", ""))
	UiKit.style_menu_button(button, profile.ui, profile.ui.body_size + 8)
	button.custom_minimum_size = Vector2(COLUMN_WIDTH, 44.0)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.pressed.connect(func() -> void: activate(entry.get("id", &"") as StringName))
	button.mouse_entered.connect(func() -> void: _select(index))
	parent.add_child(button)
	_buttons.append(button)


func _select(index: int) -> void:
	if _buttons.is_empty():
		return
	_index = posmod(index, _buttons.size())
	for i in _buttons.size():
		var selected := i == _index
		_buttons[i].add_theme_color_override("font_color", profile.ui.accent if selected else profile.ui.text)
	_update_note()


func _update_note() -> void:
	if _note == null or _buttons.is_empty():
		return
	var entry: Dictionary = ENTRIES[_index]
	_note.text = str(entry.get("note", ""))


func selected_id() -> StringName:
	if _index < 0 or _index >= ENTRIES.size():
		return &""
	return ENTRIES[_index].get("id", &"") as StringName


func entry_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry in ENTRIES:
		ids.append(entry.get("id", &"") as StringName)
	return ids


## Moves the selection to the entry with `id` (tests and shortcuts).
func select(id: StringName) -> bool:
	for index in ENTRIES.size():
		if ENTRIES[index].get("id", &"") == id:
			_select(index)
			return true
	return false


## Runs a menu entry: modes go to the shared login screen, the lab opens the
## sandbox, settings opens the panel and quit closes the game.
func activate(id: StringName) -> void:
	match id:
		&"campaign", &"versus", &"arcade", &"teamshot":
			LobbySession.choose_mode(id)
			_goto(LOGIN_SCENE)
		&"lab":
			LobbySession.clear()
			_goto(LAB_SCENE)
		&"settings":
			if settings_panel != null:
				settings_panel.open()
		&"quit":
			if navigate_enabled:
				get_tree().quit()


func open_settings() -> void:
	activate(&"settings")


func _goto(path: String) -> void:
	if navigate_enabled and ResourceLoader.exists(path):
		PopStyle.change_scene(get_tree(), path)


func _physics_process(delta: float) -> void:
	if settings_panel != null and settings_panel.is_open():
		return
	if _buttons.is_empty():
		return
	var nav := _pad.poll(delta)
	if int(nav.get("y", 0)) != 0:
		_select(_index + int(nav.get("y", 0)))
	if bool(nav.get("confirm", false)):
		activate(selected_id())


func _on_settings_changed(new_settings: GameSettings) -> void:
	if profile != null and profile.ui != null:
		profile.ui.show_controls_hint = new_settings.show_controls_hint
	if new_settings != null:
		new_settings.apply_audio()
		new_settings.apply_display()
