extends RefCounted
## Authors the input catalog: keyboard-left, keyboard+mouse, keyboard-right and
## gamepad templates (hot-joining pads), each in a 2, 3 and 4 button setup.
## 2-button setups bind movement, JUMP and DASH (DASH also grabs and throws),
## 3-button setups add THROW/GRAB, 4-button setups add separate GRAB and THROW.

const AuthorIO := preload("res://giveandgo-engine/tools/authoring/author-io.gd")
const CATALOG_PATH := "res://giveandgo-engine/core/input/data/input-catalog.tres"


func run() -> bool:
	var catalog := InputCatalog.build_fallback()
	catalog.resource_name = "Input Catalog"
	for scheme in catalog.schemes:
		scheme.resource_name = "%s %d" % [scheme.label, scheme.button_setup]
	for template in catalog.gamepad_templates:
		template.resource_name = "Gamepad %d" % template.button_setup
	if not AuthorIO.save(catalog, CATALOG_PATH):
		return false
	print("input: %d schemes + %d gamepad templates" % [catalog.schemes.size(), catalog.gamepad_templates.size()])
	return true
