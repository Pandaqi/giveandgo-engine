extends RefCounted
## Writes TileTheme resources for a game's generated theme folders
## (`<dir>/atlas.png` + `<dir>/background.png`). Games call save_theme() or
## save_themes() from their own authoring entry:
##   AuthorThemes.save_theme("res://data/themes/classic/mossy-ruins", "Mossy Ruins", Color(1.0, 0.84, 0.36))

const AuthorIO := preload("res://giveandgo-engine/tools/authoring/author-io.gd")


## Authors one `<dir>/theme.tres`. Returns false when the art is missing.
static func save_theme(dir_path: String, label: String, accent: Color) -> bool:
	var atlas := _texture(dir_path + "/atlas.png")
	var background := _texture(dir_path + "/background.png")
	if atlas == null or background == null:
		push_error("themes: missing art for %s (run the game's tools/generate-assets.py and import first)" % dir_path)
		return false
	var theme := TileTheme.new()
	theme.display_name = label
	theme.atlas = atlas
	theme.background = background
	theme.accent = accent
	return AuthorIO.save(theme, dir_path + "/theme.tres")


## Authors a list of themes. Each entry: {dir: String, label: String, accent: Color}.
static func save_themes(defs: Array) -> bool:
	var ok := true
	for entry: Variant in defs:
		var item: Dictionary = entry as Dictionary
		ok = save_theme(str(item["dir"]), str(item["label"]), item["accent"] as Color) and ok
	return ok


static func _texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
