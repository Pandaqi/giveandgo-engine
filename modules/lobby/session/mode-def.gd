class_name ModeDef
extends Resource
## One entry of a game's mode catalog: the main menu row and the shared login
## screen config for one play mode. Authored into the game's ModeCatalog
## resource (see tools/authoring/author-modes.gd in the reference game), so a
## new mode is data, not new menu code.

@export var id: StringName = &"mode"
@export var title: String = "Mode"
## Button label on the main menu (empty = `title`).
@export var menu_label: String = ""
## One-line note shown under the main menu.
@export var note: String = ""
## Login screen subtitle and ready line.
@export var subtitle: String = ""
@export var ready_text: String = "Everyone is ready!"
## Scene opened after the shared login screen (res:// path).
@export var scene: String = ""
@export var min_players: int = 1
## Teamshot ruleset for modes that run the shared Teamshot scene (empty = the
## game's default Teamshot ruleset).
@export var ruleset_path: String = ""
## True for the seeded "Teamshot of the week" entry: fixed weekly seed plus the
## local weekly leaderboard.
@export var weekly: bool = false
## Sort order on the main menu.
@export var order: int = 0


func label() -> String:
	return menu_label if not menu_label.is_empty() else title


## Login screen config dictionary (same shape as LoginScreen.config_for()).
func config() -> Dictionary:
	return {"subtitle": subtitle, "ready": ready_text, "scene": scene, "min_players": min_players}
