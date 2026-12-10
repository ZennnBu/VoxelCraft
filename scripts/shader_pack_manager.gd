extends RefCounted
class_name VoxelShaderPackManager

## Loads local Godot shader resources from user://shader_packs.
## Shader resources are compiled on demand and can be assigned to compatible materials.
const SHADER_ROOT := "user://shader_packs"
var shader_files: Dictionary = {}
var errors: Array[String] = []

func scan() -> void:
	shader_files.clear()
	errors.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHADER_ROOT))
	_scan_directory(SHADER_ROOT)

func _scan_directory(path: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		var child := path.path_join(entry)
		if directory.current_is_dir():
			if not entry.begins_with("."):
				_scan_directory(child)
		elif entry.get_extension().to_lower() == "gdshader":
			var shader_id := child.trim_prefix(SHADER_ROOT + "/").get_basename()
			shader_files[shader_id] = child
		entry = directory.get_next()
	directory.list_dir_end()

func load_shader(shader_id: String) -> Shader:
	if not shader_files.has(shader_id):
		errors.append("Shader not found: " + shader_id)
		return null
	var absolute_path := ProjectSettings.globalize_path(shader_files[shader_id])
	var shader := ResourceLoader.load(absolute_path, "Shader", ResourceLoader.CACHE_MODE_REPLACE) as Shader
	if shader == null:
		errors.append("Shader failed to compile: " + shader_id)
	return shader

func create_material(shader_id: String) -> ShaderMaterial:
	var shader := load_shader(shader_id)
	if shader == null:
		return null
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func get_shader_ids() -> Array:
	var ids := shader_files.keys()
	ids.sort()
	return ids
