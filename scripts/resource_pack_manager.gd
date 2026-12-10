extends RefCounted
class_name VoxelResourcePackManager

## Discovers built-in and user packs, stores load order, and exposes block color overrides.
const PACK_ROOT := "user://resource_packs"
const BUILTIN_ROOT := "res://resource_packs"
const SETTINGS_PATH := "user://resource_pack_settings.cfg"
var packs: Array[Dictionary] = []
var active_pack_ids: Array[String] = []
var errors: Array[String] = []

func scan() -> void:
	packs.clear()
	errors.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PACK_ROOT))
	_scan_root(BUILTIN_ROOT)
	_scan_root(PACK_ROOT)
	_load_settings()
	if active_pack_ids.is_empty() and _has_pack("voxelcraft_default"):
		active_pack_ids.append("voxelcraft_default")
		_save_settings()

func _scan_root(root: String) -> void:
	var directory := DirAccess.open(root)
	if directory == null:
		return
	directory.list_dir_begin()
	var folder := directory.get_next()
	while not folder.is_empty():
		if directory.current_is_dir() and not folder.begins_with("."):
			_load_pack(root, folder)
		folder = directory.get_next()
	directory.list_dir_end()

func _load_pack(root: String, folder: String) -> void:
	var pack_root := root.path_join(folder)
	var manifest_path := pack_root.path_join("pack.json")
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
	if pack_id.is_empty() or pack_id.contains("/") or pack_id.contains("..") or _has_pack(pack_id):
		errors.append("Invalid or duplicate resource pack id: " + folder)
		return
	packs.append({
		"id": pack_id,
		"name": str(manifest.get("name", pack_id)),
		"version": str(manifest.get("version", "1.0.0")),
		"description": str(manifest.get("description", "")),
		"root": pack_root,
		"block_colors": manifest.get("block_colors", {})
	})

func _has_pack(pack_id: String) -> bool:
	for pack in packs:
		if str(pack.get("id", "")) == pack_id:
			return true
	return false

func _load_settings() -> void:
	active_pack_ids.clear()
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		var value: Variant = config.get_value("packs", "active", [])
		if typeof(value) == TYPE_ARRAY:
			for item in value:
				active_pack_ids.append(str(item))

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("packs", "active", active_pack_ids)
	config.save(SETTINGS_PATH)

func set_enabled(pack_id: String, enabled: bool) -> void:
	if not _has_pack(pack_id):
		return
	if enabled and not active_pack_ids.has(pack_id):
		active_pack_ids.append(pack_id)
	elif not enabled:
		active_pack_ids.erase(pack_id)
	_save_settings()

func get_block_color_override(block_id: int) -> Color:
	for pack_id in active_pack_ids:
		for pack in packs:
			if str(pack.get("id", "")) != pack_id:
				continue
			var colors: Variant = pack.get("block_colors", {})
			if typeof(colors) == TYPE_DICTIONARY and colors.has(str(block_id)):
				return Color.from_string(str(colors[str(block_id)]), Color.TRANSPARENT)
	return Color.TRANSPARENT

func get_pack_list() -> Array[Dictionary]:
	return packs.duplicate(true)
