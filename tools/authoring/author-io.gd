extends RefCounted
## Shared save helper for authoring steps: makes sure the folder exists, then
## writes the resource as text with a change-path flag so nested resources are
## stored as external references.


static func save(resource: Resource, path: String) -> bool:
	var directory := path.get_base_dir()
	if not directory.is_empty():
		var absolute := ProjectSettings.globalize_path(directory)
		if not DirAccess.dir_exists_absolute(absolute):
			var dir_error := DirAccess.make_dir_recursive_absolute(absolute)
			if dir_error != OK:
				push_error("authoring: could not create folder %s (%s)" % [directory, error_string(dir_error)])
				return false
	var error := ResourceSaver.save(resource, path, ResourceSaver.FLAG_CHANGE_PATH)
	if error != OK:
		push_error("authoring: could not save %s (%s)" % [path, error_string(error)])
		return false
	return true
