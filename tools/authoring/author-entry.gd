extends RefCounted
## Runs the engine's own authoring steps: the input catalog, the reference
## tuning profile + presets, the reference cast specs and the reference arena
## theme. Game authoring entries run after this one (tools/author-resources.gd).

const AuthorInput := preload("res://giveandgo-engine/tools/authoring/author-input.gd")
const AuthorTuning := preload("res://giveandgo-engine/tools/authoring/author-tuning.gd")
const AuthorSpecs := preload("res://giveandgo-engine/tools/authoring/author-specs.gd")
const AuthorThemes := preload("res://giveandgo-engine/tools/authoring/author-themes.gd")
const AuthorArenas := preload("res://giveandgo-engine/tools/authoring/author-arenas.gd")

const REFERENCE_THEME_DIR := "res://giveandgo-engine/modules/arenas/themes/reference/duel-court"


func run() -> bool:
	if not AuthorInput.new().run():
		return _fail("input")
	if not AuthorTuning.new().run():
		return _fail("tuning")
	if not AuthorSpecs.new().run():
		return _fail("specs")
	if not AuthorThemes.save_theme(REFERENCE_THEME_DIR, "Duel Court", Color(1.0, 0.84, 0.4, 1.0)):
		return _fail("reference theme")
	if not AuthorArenas.new().run():
		return _fail("reference arena")
	print("authoring: engine resources saved")
	return true


func _fail(step: String) -> bool:
	push_error("authoring: engine step '%s' failed" % step)
	return false
