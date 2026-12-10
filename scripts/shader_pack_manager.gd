extends RefCounted
class_name VoxelShaderPackManager

## Discovers built-in and user Godot shader files and compiles them on demand.
const SHADER_ROOT := "user://shader_packs"
const BUILTIN_ROOT := "res://shader_packs"
var shader_files: Dictionary = {}
var errors: Array[String] = []

func scan() -> void:
	shader_files.clear()
	errors.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHADER_ROOT))
	_scan_directory(BUILTIN_ROOT, BUILTIN_ROOT)
	_scan_directory(SHADER_ROOT, SHADER_ROOT)

func _scan_directory(path: String, root: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		var child := path.path_join(entry)
		if directory.current_is_dir():
			if not entry.begins_with("."):
				_scan_directory(child, root)
		elif entry.get_extension().to_lower() == "gdshader":
			var shader_id := child.trim_prefix(root + "/").get_basename()
			shader_files[shader_id] = child
		entry = directory.get_next()
	directory.list_dir_end()

func load_shader(shader_id: String) -> Shader:
	if not shader_files.has(shader_id):
		errors.append("Shader not found: " + shader_id)
		return null
	var shader_path := str(shader_files[shader_id])
	var shader := Shader.new()
	if shader_path.begins_with("res://"):
		shader = load(shader_path) as Shader
	else:
		var source := FileAccess.get_file_as_string(shader_path)
		if source.is_empty():
			errors.append("Shader file is empty or unreadable: " + shader_id)
			return null
		shader.code = source
	if shader == null:
		errors.append("Shader failed to load: " + shader_id)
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
