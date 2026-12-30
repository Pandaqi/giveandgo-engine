extends SceneTree
## Starter entry point for authored game data. Run it headless from the
## project root:
##   ./engines/godot-v4.8.exe --headless --path . --script res://tools/author-resources.gd
## It looks for the game's own authoring step at
## res://modules/<game>/authoring/author-entry.gd (the template skeleton ships
## res://modules/mygame/authoring/author-entry.gd) and runs it. Edit this file
## to preload a fixed script once your module has its final name, as the
## reference game does with tools/authoring/author-entry.gd.


func _initialize() -> void:
	var entry := _find_entry()
	if entry == null:
		push_error("authoring: no res://modules/<game>/authoring/author-entry.gd found; copy the game skeleton from the framework template")
		quit(1)
		return
	var ok: bool = entry.run()
	quit(0 if ok else 1)


func _find_entry() -> RefCounted:
	var modules := DirAccess.open("res://modules")
	if modules == null:
		return null
	for folder in modules.get_directories():
		var path := "res://modules/%s/authoring/author-entry.gd" % folder
		if not ResourceLoader.exists(path):
			continue
		var script := load(path) as GDScript
		if script != null:
			var instance: Variant = script.new()
			if instance is RefCounted:
				return instance as RefCounted
	return null
