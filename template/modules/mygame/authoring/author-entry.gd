extends RefCounted
## Authors the template game's data: the game arena (checked against the
## shared arena gates), the Teamshot ruleset stub, the default tuning profile
## and the mode catalog. Run it through the shared starter runner:
##   ../engines/godot-v4.8.exe --headless --path . --script res://giveandgo-engine/tools/author-resources.gd
## Rename `mygame` to your game id here, in project.godot, in
## tools/framework.json and in the module folder.

const AuthorIO := preload("res://giveandgo-engine/tools/authoring/author-io.gd")
const MapBuilder := preload("res://giveandgo-engine/tools/authoring/map-builder.gd")
const ArenaGates := preload("res://giveandgo-engine/tools/authoring/arena-gates.gd")
const DATA_DIR := "res://modules/mygame/data"
const ARENA_PATH := DATA_DIR + "/arena.tres"
const RULESET_PATH := DATA_DIR + "/teamshot.tres"
const PROFILE_PATH := DATA_DIR + "/mygame-default.tres"
const CATALOG_PATH := DATA_DIR + "/modes.tres"
const THEME_PATH := "res://giveandgo-engine/modules/arenas/themes/reference/duel-court/theme.tres"
const MATCH_BALL_PATH := "res://giveandgo-engine/modules/balls/specs/match-ball.tres"
const ENEMY_PATHS: Array[String] = [
	"res://giveandgo-engine/modules/enemies/specs/slime.tres",
	"res://giveandgo-engine/modules/enemies/specs/bat.tres",
]
const TEAMSHOT_SCENE := "res://giveandgo-engine/modules/lobby/teamshot/teamshot.tscn"
const GAME_SCENE := "res://modules/mygame/mygame.tscn"


func run() -> bool:
	return _arena() and _ruleset() and _profile() and _catalog()


## Mirrored 32 x 18 wrapping arena. The half map below is a known gate-safe
## layout: swap the rows for your own and keep the gate check at the bottom
## (ArenaGates.problems runs base gates, grown 1-2 steps and the strict monster
## never-stuck probe, exactly like authoring in the reference game).
func _arena() -> bool:
	var theme: TileTheme = null
	if ResourceLoader.exists(THEME_PATH):
		theme = load(THEME_PATH) as TileTheme
	if theme == null:
		push_error("mygame: theme missing at %s (pull the framework and import first)" % THEME_PATH)
		return false
	var half: Array = [
		"#########..####.", "#.##............", "#.##............", "#.....###.......",
		"#...............", "#.............##", "#.............##", "####..........##",
		"#.........######", "#.....#####...##", "................", "................",
		"#....###........", "................", "................", "#########..####.",
		"#########..####.", "#########..####.",
	]
	var m := MapBuilder.filled_half(32, 18)
	for r in half.size():
		var line := str(half[r])
		for c in line.length():
			var ch := line[c]
			if ch == ".":
				m.erase(c, r, 1, 1)
			elif ch != "#":
				m.put(c, r, 1, 1, ch)
	var spec: ArenaSpec = m.build("Mygame Arena", theme, true,
		_cells([[2, 14], [4, 14], [27, 14], [29, 14]]),
		_cells([[5, 14], [11, 14], [20, 14], [26, 14]]),
		_cells([[8, 14], [20, 14], [12, 14], [17, 14], [5, 11], [25, 11], [8, 8], [23, 8],
			[6, 8], [25, 8], [12, 7], [19, 7], [14, 4], [17, 4], [7, 2], [24, 2], [3, 10]]), true)
	var issues := ArenaGates.problems(spec, true, true, false, 2)
	if not issues.is_empty():
		for message in issues:
			push_error("mygame arena: %s" % message)
		return false
	return AuthorIO.save(spec, ARENA_PATH)


## Teamshot ruleset stub: the game's arena, the shared match ball and two
## shared monsters. Teamshot reads this resource, so the shared co-op mode
## works with zero new Teamshot code (add your own specs/balls here).
func _ruleset() -> bool:
	var ruleset := TeamshotRuleset.new()
	ruleset.id = &"mygame"
	ruleset.title = "MYGAME TEAMSHOT"
	ruleset.subtitle = "Teamshot  —  Mygame co-op score attack"
	ruleset.arena_paths = [ARENA_PATH]
	ruleset.ball_spec_paths = [MATCH_BALL_PATH]
	ruleset.enemy_spec_paths.assign(ENEMY_PATHS)
	return AuthorIO.save(ruleset, RULESET_PATH)


## Default tuning profile for the game (TuningStore picks it up through
## [giveandgo] default_profile in project.godot). Tune your numbers here.
func _profile() -> bool:
	var profile := TuningProfile.new()
	profile.ensure_valid()
	profile.extra_sections = [TeamshotTune.new()]
	return AuthorIO.save(profile, PROFILE_PATH)


## Mode catalog: the game mode row and a Teamshot row that plays the shared
## Teamshot scene with this game's ruleset. The main menu and the login screen
## read these entries, so a new mode is data, not menu code.
func _catalog() -> bool:
	var catalog := ModeCatalog.new()
	catalog.game_title = "MYGAME"
	catalog.game_subtitle = "LOCAL MULTIPLAYER  ·  CO-OP ACTION"
	catalog.sticker_text = "NEW GAME!"
	catalog.modes.assign([
		_mode(&"mygame", "Mygame", "MYGAME", "Your game mode  ·  1–8 players",
			"MYGAME  ·  CO-OP ACTION  ·  1–8 PLAYERS", "Everyone is ready — go!",
			GAME_SCENE, 1, "", false, 0),
		_mode(&"mygame-teamshot", "Mygame Teamshot", "MYGAME TEAMSHOT", "Shared co-op score attack  ·  1–8 players",
			"MYGAME TEAMSHOT  ·  CO-OP SCORE ATTACK  ·  1–8 PLAYERS", "Everyone is ready — Teamshot starts!",
			TEAMSHOT_SCENE, 1, RULESET_PATH, false, 1),
	])
	return AuthorIO.save(catalog, CATALOG_PATH)


func _mode(id: StringName, title: String, label: String, note: String, subtitle: String, ready: String,
		scene: String, min_players: int, ruleset_path: String, weekly: bool, order: int) -> ModeDef:
	var def := ModeDef.new()
	def.id = id
	def.title = title
	def.menu_label = label
	def.note = note
	def.subtitle = subtitle
	def.ready_text = ready
	def.scene = scene
	def.min_players = min_players
	def.ruleset_path = ruleset_path
	def.weekly = weekly
	def.order = order
	return def


func _cells(values: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for value: Variant in values:
		var pair: Array = value as Array
		out.append(Vector2i(int(pair[0]), int(pair[1])))
	return out
