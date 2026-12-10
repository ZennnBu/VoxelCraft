extends RefCounted
class_name VoxelResourcePackManager

## Discovers resource packs and catalogs their assets. Runtime texture binding is being
## connected to the voxel atlas renderer in a later rendering pass.
const PACK_ROOT := "user://resource_packs"
const SETTINGS_PATH := "user://resource_pack_settings.cfg"
var packs: Array[Dictionary] = []
var active_pack_ids: Array[String] = []
var errors: Array[String] = []

func scan() -> void:
	packs.clear()
	errors.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PACK_ROOT))
	var directory := DirAccess.open(PACK_ROOT)
	if directory == null:
		return
	directory.list_dir_begin()
	var folder := directory.get_next()
	while not folder.is_empty():
		if directory.current_is_dir() and not folder.begins_with("."):
			_load_pack(folder)
		folder = directory.get_next()
	directory.list_dir_end()
	_load_settings()

func _load_pack(folder: String) -> void:
	var manifest_path := "%s/%s/pack.json" % [PACK_ROOT, folder]
	if not FileAccess.file_exists(manifest_path):
		return
	var file := FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		errors.append("Cannot read resource pack: " + folder)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("Invalid resource pack manifest: " + folder)
		return
	var manifest: Dictionary = parsed
	var pack_id := str(manifest.get("id", "")).strip_edges()
	if pack_id.is_empty() or pack_id.contains("/") or pack_id.contains(".."):
		errors.append("Invalid resource pack id: " + folder)
		return
	packs.append({
		"id": pack_id,
		"name": str(manifest.get("name", pack_id)),
		"version": str(manifest.get("version", "1.0.0")),
		"description": str(manifest.get("description", "")),
		"root": "%s/%s" % [PACK_ROOT, folder]
	})

func _load_settings() -> void:
	active_pack_ids.clear()
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		var value: Variant = config.get_value("packs", "active", [])
		if typeof(value) == TYPE_ARRAY:
			for item in value:
				active_pack_ids.append(str(item))

func set_enabled(pack_id: String, enabled: bool) -> void:
	if enabled and not active_pack_ids.has(pack_id):
		active_pack_ids.append(pack_id)
	elif not enabled:
		active_pack_ids.erase(pack_id)
	var config := ConfigFile.new()
	config.set_value("packs", "active", active_pack_ids)
	config.save(SETTINGS_PATH)

func get_pack_list() -> Array[Dictionary]:
	return packs.duplicate(true)
