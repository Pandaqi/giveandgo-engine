class_name PlayerPicks
extends RefCounted
## Character and colour picked by each player slot on the login screen, plus
## the ready flag. Pure data so the lobby rules can be tested without UI.
## Twelve crew avatars (rows of the player sheet) and a fixed colour palette.

const COLORS: Array[Color] = [
	Color(1.0, 0.435, 0.38, 1.0),  # Coral
	Color(0.133, 0.78, 0.72, 1.0),  # Teal
	Color(1.0, 0.796, 0.278, 1.0),  # Amber
	Color(0.655, 0.545, 0.98, 1.0),  # Violet
	Color(0.56, 0.86, 0.42, 1.0),  # Lime
	Color(1.0, 0.55, 0.82, 1.0),  # Pink
	Color(0.5, 0.72, 1.0, 1.0),  # Sky
	Color(0.95, 0.95, 0.95, 1.0),  # Snow
]
const COLOR_NAMES: Array[String] = ["Coral", "Teal", "Amber", "Violet", "Lime", "Pink", "Sky", "Snow"]

var characters: Dictionary = {}
var colors: Dictionary = {}
var ready: Dictionary = {}


func clear() -> void:
	characters.clear()
	colors.clear()
	ready.clear()


func has_slot(slot: int) -> bool:
	return characters.has(slot)


func clear_slot(slot: int) -> void:
	characters.erase(slot)
	colors.erase(slot)
	ready.erase(slot)


## Moves a pick with its player when the seats close a gap: P2 leaving the
## login screen turns P3's pick into the new P2 pick.
func move_slot(from_slot: int, to_slot: int) -> void:
	if from_slot == to_slot or not characters.has(from_slot):
		return
	characters[to_slot] = characters[from_slot]
	colors[to_slot] = colors[from_slot]
	ready[to_slot] = ready.get(from_slot, false)
	characters.erase(from_slot)
	colors.erase(from_slot)
	ready.erase(from_slot)


## Gives a slot its default pick: character and colour matching the seat.
func reset_slot(slot: int) -> void:
	characters[slot] = posmod(slot, PlayerAnim.CHARACTER_COUNT)
	colors[slot] = posmod(slot, COLORS.size())
	ready[slot] = false


func character_index_of(slot: int) -> int:
	if not characters.has(slot):
		reset_slot(slot)
	return int(characters[slot])


func character_of(slot: int) -> String:
	return PlayerAnim.CHARACTER_NAMES[posmod(character_index_of(slot), PlayerAnim.CHARACTER_NAMES.size())]


func color_index_of(slot: int) -> int:
	if not colors.has(slot):
		reset_slot(slot)
	return int(colors[slot])


func color_of(slot: int) -> Color:
	return COLORS[posmod(color_index_of(slot), COLORS.size())]


func color_name_of(slot: int) -> String:
	return COLOR_NAMES[posmod(color_index_of(slot), COLOR_NAMES.size())]


## Plain-data copy of every pick (colour + character), ready flags dropped:
## used to carry picks from the shared login screen into a mode scene.
func snapshot() -> Dictionary:
	var out := {}
	for slot_value: int in characters.keys():
		out[int(slot_value)] = {
			"character": int(characters[slot_value]),
			"color": int(colors.get(slot_value, posmod(int(slot_value), COLORS.size()))),
		}
	return out


## Rebuilds the picks from a snapshot() copy.
func restore(data: Dictionary) -> void:
	clear()
	for slot_value: Variant in data.keys():
		var slot := int(slot_value)
		var entry: Dictionary = data[slot_value] as Dictionary
		characters[slot] = posmod(int(entry.get("character", slot)), PlayerAnim.CHARACTER_COUNT)
		colors[slot] = posmod(int(entry.get("color", slot)), COLORS.size())


func is_ready(slot: int) -> bool:
	return bool(ready.get(slot, false))


func set_ready(slot: int, value: bool) -> void:
	if not characters.has(slot):
		reset_slot(slot)
	ready[slot] = value


## Cycles the character row (wraps around) and clears ready: the player
## confirms a changed pick again.
func step_character(slot: int, step: int) -> void:
	if step == 0:
		return
	characters[slot] = posmod(character_index_of(slot) + step, PlayerAnim.CHARACTER_COUNT)
	ready[slot] = false


## Cycles the colour palette (wraps around) and clears ready.
func step_color(slot: int, step: int) -> void:
	if step == 0:
		return
	colors[slot] = posmod(color_index_of(slot) + step, COLORS.size())
	ready[slot] = false


## True when at least one slot is joined and every joined slot is ready.
func all_ready(slots: Array) -> bool:
	if slots.is_empty():
		return false
	for slot: Variant in slots:
		if not is_ready(int(slot)):
			return false
	return true
