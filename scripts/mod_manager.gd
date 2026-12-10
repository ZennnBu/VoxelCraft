extends RefCounted
class_name VoxelModManager

## Data-driven mod loader. Mods are JSON manifests; arbitrary scripts are never executed.
const MOD_ROOT := "user://mods"
var loaded_mods: Array[Dictionary] = []
var registries := {
	"blocks": {},
	"items": {},
	"recipes": {},
	"creatures": {},
	"dimensions": {}
}
var errors: Array[String] = []

func scan() -> void:
	loaded_mods.clear()
	errors.clear()
	for category in registries.keys():
		registries[category].clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MOD_ROOT))
	var directory := DirAccess.open(MOD_ROOT)
	if directory == null:
		return
	directory.list_dir_begin()
	var folder := directory.get_next()
	while not folder.is_empty():
		if directory.current_is_dir() and not folder.begins_with("."):
			_load_mod(folder)
		folder = directory.get_next()
	directory.list_dir_end()

func _load_mod(folder: String) -> void:
	var manifest_path := "%s/%s/mod.json" % [MOD_ROOT, folder]
	if not FileAccess.file_exists(manifest_path):
		return
	var file := FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		errors.append("Cannot read mod manifest: " + folder)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("Invalid JSON manifest: " + folder)
		return
	var manifest: Dictionary = parsed
	var mod_id := str(manifest.get("id", "")).strip_edges()
	if mod_id.is_empty() or mod_id.contains("/") or mod_id.contains(".."):
		errors.append("Invalid mod id in: " + folder)
		return
	if not bool(manifest.get("enabled", true)):
		return
	for category in registries.keys():
		var entries: Variant = manifest.get(category, [])
		if typeof(entries) != TYPE_ARRAY:
			continue
		for entry in entries:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var definition: Dictionary = entry
			var local_id := str(definition.get("id", "")).strip_edges()
			if local_id.is_empty() or local_id.contains("/") or local_id.contains(".."):
				errors.append("Invalid %s entry in %s" % [category, mod_id])
				continue
			var full_id := mod_id + ":" + local_id
			if registries[category].has(full_id):
				errors.append("Duplicate content id: " + full_id)
				continue
			registries[category][full_id] = definition.duplicate(true)
	loaded_mods.append({
		"id": mod_id,
		"name": str(manifest.get("name", mod_id)),
		"version": str(manifest.get("version", "1.0.0")),
		"description": str(manifest.get("description", ""))
	})

func get_content(category: String, content_id: String) -> Dictionary:
	if not registries.has(category):
		return {}
	return registries[category].get(content_id, {}).duplicate(true)

func get_mod_list() -> Array[Dictionary]:
	return loaded_mods.duplicate(true)
