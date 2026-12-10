extends Node3D
class_name VoxelWorld

const CHUNK_SIZE := 16
const VIEW_DISTANCE := 2
const WORLD_HEIGHT := 48

const FACE_DATA := [
	{"n": Vector3i(1, 0, 0), "v": [Vector3(1,0,0), Vector3(1,1,0), Vector3(1,1,1), Vector3(1,0,1)]},
	{"n": Vector3i(-1, 0, 0), "v": [Vector3(0,0,1), Vector3(0,1,1), Vector3(0,1,0), Vector3(0,0,0)]},
	{"n": Vector3i(0, 1, 0), "v": [Vector3(0,1,1), Vector3(1,1,1), Vector3(1,1,0), Vector3(0,1,0)]},
	{"n": Vector3i(0, -1, 0), "v": [Vector3(0,0,0), Vector3(1,0,0), Vector3(1,0,1), Vector3(0,0,1)]},
	{"n": Vector3i(0, 0, 1), "v": [Vector3(1,0,1), Vector3(1,1,1), Vector3(0,1,1), Vector3(0,0,1)]},
	{"n": Vector3i(0, 0, -1), "v": [Vector3(0,0,0), Vector3(0,1,0), Vector3(1,1,0), Vector3(1,0,0)]}
]

var noise := FastNoiseLite.new()
var chunks: Dictionary = {}
var edits: Dictionary = {}
var player: Node3D
var last_center := Vector2i(999999, 999999)
var block_material := StandardMaterial3D.new()

func _ready() -> void:
	noise.seed = 481516
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.018
	block_material.vertex_color_use_as_albedo = true
	block_material.roughness = 0.92
	block_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	block_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

func _process(_delta: float) -> void:
	if player == null:
		return
	var center := Vector2i(floori(player.global_position.x / CHUNK_SIZE), floori(player.global_position.z / CHUNK_SIZE))
	if center != last_center:
		last_center = center
		_refresh_chunks(center)

func _refresh_chunks(center: Vector2i) -> void:
	var wanted: Dictionary = {}
	for x in range(center.x - VIEW_DISTANCE, center.x + VIEW_DISTANCE + 1):
		for z in range(center.y - VIEW_DISTANCE, center.y + VIEW_DISTANCE + 1):
			for y in range(3):
				var key := Vector3i(x, y, z)
				wanted[key] = true
				if not chunks.has(key):
					_build_chunk(key)
	for key in chunks.keys():
		if not wanted.has(key):
			chunks[key].queue_free()
			chunks.erase(key)

func _terrain_height(x: int, z: int) -> int:
	var broad := noise.get_noise_2d(x, z)
	var detail := noise.get_noise_2d(x * 2.7 + 91.0, z * 2.7 - 37.0)
	return clampi(17 + int(broad * 11.0 + detail * 3.0), 7, 39)

func _base_block(pos: Vector3i) -> int:
	if pos.y < 0 or pos.y >= WORLD_HEIGHT:
		return 0
	var height := _terrain_height(pos.x, pos.z)
	if pos.y > height:
		return 0
	if pos.y == height:
		return 4 if height <= 10 else 1
	if pos.y >= height - 3:
		return 2
	return 3

func get_block(pos: Vector3i) -> int:
	if edits.has(pos):
		return int(edits[pos])
	return _base_block(pos)

func set_block(pos: Vector3i, block_id: int) -> void:
	edits[pos] = block_id
	var key := Vector3i(floori(float(pos.x) / CHUNK_SIZE), floori(float(pos.y) / CHUNK_SIZE), floori(float(pos.z) / CHUNK_SIZE))
	_rebuild_chunk(key)
	var local := Vector3i(pos.x - key.x * CHUNK_SIZE, pos.y - key.y * CHUNK_SIZE, pos.z - key.z * CHUNK_SIZE)
	if local.x == 0: _rebuild_chunk(key + Vector3i(-1,0,0))
	if local.x == CHUNK_SIZE - 1: _rebuild_chunk(key + Vector3i(1,0,0))
	if local.y == 0: _rebuild_chunk(key + Vector3i(0,-1,0))
	if local.y == CHUNK_SIZE - 1: _rebuild_chunk(key + Vector3i(0,1,0))
	if local.z == 0: _rebuild_chunk(key + Vector3i(0,0,-1))
	if local.z == CHUNK_SIZE - 1: _rebuild_chunk(key + Vector3i(0,0,1))

func _rebuild_chunk(key: Vector3i) -> void:
	if chunks.has(key):
		chunks[key].queue_free()
		chunks.erase(key)
	_build_chunk(key)

func _build_chunk(key: Vector3i) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var origin := key * CHUNK_SIZE
	for x in range(CHUNK_SIZE):
		for y in range(CHUNK_SIZE):
			for z in range(CHUNK_SIZE):
				var world_pos := origin + Vector3i(x, y, z)
				var block_id := get_block(world_pos)
				if block_id == 0:
					continue
				var color := _block_color(block_id)
				for face in FACE_DATA:
					var normal: Vector3i = face["n"]
					if get_block(world_pos + normal) != 0:
						continue
					var face_vertices: Array = face["v"]
					var start := vertices.size()
					for corner in face_vertices:
						vertices.append(Vector3(x, y, z) + corner)
						normals.append(Vector3(normal))
						colors.append(color)
					indices.append_array(PackedInt32Array([start, start+1, start+2, start, start+2, start+3]))
	if vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = block_material
	instance.position = Vector3(origin)
	instance.name = "Chunk_%d_%d_%d" % [key.x, key.y, key.z]
	add_child(instance)
	var body := StaticBody3D.new()
	body.name = "Collision"
	instance.add_child(body)
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	chunks[key] = instance

func _block_color(block_id: int) -> Color:
	match block_id:
		1: return Color(0.28, 0.58, 0.20)
		2: return Color(0.42, 0.27, 0.16)
		3: return Color(0.48, 0.50, 0.52)
		4: return Color(0.78, 0.70, 0.48)
		5: return Color(0.38, 0.24, 0.12)
		6: return Color(0.18, 0.43, 0.16)
		_: return Color.WHITE
