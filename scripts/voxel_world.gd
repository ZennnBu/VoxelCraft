extends Node3D
class_name VoxelWorld

const CHUNK_SIZE := 16
var view_distance := 1
const WORLD_HEIGHT := 48
const WORLD_BORDER_BLOCKS := 1_200_000
const SAVE_DIR := "user://worlds"
const SAVE_FILE := "user://worlds/default_world.json"

const FACE_DATA := [
	{"n": Vector3i(1, 0, 0), "v": [Vector3(1,0,0), Vector3(1,1,0), Vector3(1,1,1), Vector3(1,0,1)]},
	{"n": Vector3i(-1, 0, 0), "v": [Vector3(0,0,1), Vector3(0,1,1), Vector3(0,1,0), Vector3(0,0,0)]},
	{"n": Vector3i(0, 1, 0), "v": [Vector3(0,1,1), Vector3(1,1,1), Vector3(1,1,0), Vector3(0,1,0)]},
	{"n": Vector3i(0, -1, 0), "v": [Vector3(0,0,0), Vector3(1,0,0), Vector3(1,0,1), Vector3(0,0,1)]},
	{"n": Vector3i(0, 0, 1), "v": [Vector3(1,0,1), Vector3(1,1,1), Vector3(0,1,1), Vector3(0,0,1)]},
	{"n": Vector3i(0, 0, -1), "v": [Vector3(0,0,0), Vector3(0,1,0), Vector3(1,1,0), Vector3(1,0,0)]}
]

var world_seed := 481516
var dimension_id := "Overworld"
var world_name := "My Voxel World"
var noise := FastNoiseLite.new()
var resonance_noise := FastNoiseLite.new()
var biome_noise := FastNoiseLite.new()
var cave_noise := FastNoiseLite.new()
var chunks: Dictionary = {}
var pending_chunks: Array[Vector3i] = []
var edits: Dictionary = {}
var player
var last_center := Vector2i(999999, 999999)
var block_material: Material
var resource_pack_manager
var shader_pack_manager
var network_manager

func _ready() -> void:
	_configure_noise()
	_configure_block_material()


func set_extension_managers(resource_manager, shader_manager) -> void:
	resource_pack_manager = resource_manager
	shader_pack_manager = shader_manager
	_configure_block_material()

func _configure_block_material() -> void:
	if shader_pack_manager != null:
		var shader_material = shader_pack_manager.create_material()
		if shader_material != null:
			block_material = shader_material
			return
	var standard := StandardMaterial3D.new()
	standard.vertex_color_use_as_albedo = true
	standard.roughness = 0.92
	standard.cull_mode = BaseMaterial3D.CULL_DISABLED
	standard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	block_material = standard

func _configure_noise() -> void:
	noise.seed = world_seed
	resonance_noise.seed = world_seed + 9173
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.018
	resonance_noise.seed = world_seed + 9173
	resonance_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	resonance_noise.frequency = 0.075
	biome_noise.seed = world_seed + 27183
	biome_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	biome_noise.frequency = 0.006
	cave_noise.seed = world_seed + 73191
	cave_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	cave_noise.frequency = 0.043

func set_seed(value: int) -> void:
	world_seed = value
	_configure_noise()
	last_center = Vector2i(999999, 999999)

func _is_inside_world(x: int, z: int) -> bool:
	return absi(x) <= WORLD_BORDER_BLOCKS and absi(z) <= WORLD_BORDER_BLOCKS

func _process(_delta: float) -> void:
	_process_chunk_queue()
	if player == null:
		return
	var bounded_position: Vector3 = player.global_position
	var clamped_x := clampf(bounded_position.x, -float(WORLD_BORDER_BLOCKS), float(WORLD_BORDER_BLOCKS))
	var clamped_z := clampf(bounded_position.z, -float(WORLD_BORDER_BLOCKS), float(WORLD_BORDER_BLOCKS))
	if not is_equal_approx(clamped_x, bounded_position.x) or not is_equal_approx(clamped_z, bounded_position.z):
		bounded_position.x = clamped_x
		bounded_position.z = clamped_z
		player.global_position = bounded_position
		var player_velocity: Vector3 = player.velocity
		player_velocity.x = 0.0
		player_velocity.z = 0.0
		player.velocity = player_velocity
	var center := Vector2i(floori(player.global_position.x / CHUNK_SIZE), floori(player.global_position.z / CHUNK_SIZE))
	if center != last_center:
		last_center = center
		_refresh_chunks(center)

func _refresh_chunks(center: Vector2i) -> void:
	var wanted: Dictionary = {}
	pending_chunks.clear()
	for x in range(center.x - view_distance, center.x + view_distance + 1):
		for z in range(center.y - view_distance, center.y + view_distance + 1):
			for y in range(3):
				var key := Vector3i(x, y, z)
				wanted[key] = true
				if not chunks.has(key):
					pending_chunks.append(key)
	for key in chunks.keys():
		if not wanted.has(key):
			chunks[key].queue_free()
			chunks.erase(key)


func _process_chunk_queue() -> void:
	if pending_chunks.is_empty():
		return
	var key: Vector3i = pending_chunks.pop_front()
	if not chunks.has(key):
		_build_chunk(key)


func set_performance_preset(preset: int) -> void:
	var safe_preset := clampi(preset, 0, 2)
	view_distance = [1, 2, 3][safe_preset]
	Engine.max_fps = [45, 60, 90][safe_preset]
	last_center = Vector2i(999999, 999999)
	if player != null:
		_refresh_chunks(Vector2i(floori(player.global_position.x / CHUNK_SIZE), floori(player.global_position.z / CHUNK_SIZE)))

func set_dimension(value: String) -> void:
	dimension_id = value
	pending_chunks.clear()
	for chunk in chunks.values():
		chunk.queue_free()
	chunks.clear()
	last_center = Vector2i(999999, 999999)

func get_spawn_position() -> Vector3:
	if dimension_id == "Skyreach":
		return Vector3(8, 36, 8)
	return Vector3(8, _terrain_height(8, 8) + 4, 8)

func _biome_at(x: int, z: int) -> String:
	var climate := biome_noise.get_noise_2d(x, z)
	if climate < -0.48:
		return "Frostlands"
	if climate < -0.18:
		return "Dunes"
	if climate > 0.48:
		return "Highlands"
	if climate > 0.12:
		return "Forest"
	return "Plains"

func _terrain_height(x: int, z: int) -> int:
	var broad := noise.get_noise_2d(x, z)
	var detail := noise.get_noise_2d(x * 2.7 + 91.0, z * 2.7 - 37.0)
	if dimension_id == "Hell":
		var ridges := resonance_noise.get_noise_2d(x * 0.65, z * 0.65)
		return clampi(15 + int(broad * 7.0 + detail * 2.0 + ridges * 5.0), 6, 30)
	if dimension_id == "Overworld":
		match _biome_at(x, z):
			"Highlands":
				return clampi(21 + int(broad * 15.0 + detail * 4.0), 10, 43)
			"Dunes":
				return clampi(13 + int(broad * 5.0 + detail * 2.0), 7, 23)
			"Frostlands":
				return clampi(18 + int(broad * 9.0 + detail * 3.0), 8, 36)
			"Forest":
				return clampi(17 + int(broad * 10.0 + detail * 4.0), 7, 38)
	return clampi(17 + int(broad * 11.0 + detail * 3.0), 7, 39)

func _base_block(pos: Vector3i) -> int:
	if not _is_inside_world(pos.x, pos.z):
		return 0
	if pos.y < 0 or pos.y >= WORLD_HEIGHT:
		return 0
	var height := _terrain_height(pos.x, pos.z)
	if dimension_id == "Skyreach":
		var island_noise := noise.get_noise_2d(pos.x * 0.7, pos.z * 0.7)
		if abs(pos.x - 8) < 10 and abs(pos.z - 8) < 10:
			island_noise = maxf(island_noise, 0.35)
		var island_center := 27 + int(island_noise * 8.0)
		var island_thickness := 2 + int(absf(resonance_noise.get_noise_2d(pos.x, pos.z)) * 5.0)
		if island_noise < -0.12 or abs(pos.y - island_center) > island_thickness:
			return 0
		return 12 if pos.y >= island_center + island_thickness - 1 else 13
	if pos.y > height:
		if dimension_id == "Overworld" and pos.y <= 12:
			return 18
		return 0
	if dimension_id == "Overworld" and pos.y < height - 4 and cave_noise.get_noise_3d(pos.x, pos.y, pos.z) > 0.38:
		return 0
	if dimension_id == "Deepwild":
		if pos.y > 5 and resonance_noise.get_noise_3d(pos.x * 0.6, pos.y * 0.6, pos.z * 0.6) > 0.35:
			return 0
		if pos.y == height:
			return 14
		if pos.y < height - 4 and resonance_noise.get_noise_3d(pos.x, pos.y, pos.z) > 0.68:
			return 7
		return 3
	if dimension_id == "Hell":
		if pos.y == height:
			return 10
		if pos.y < height - 5 and resonance_noise.get_noise_3d(pos.x, pos.y, pos.z) > 0.70:
			return 11
		if pos.y >= height - 3:
			return 10
		return 3
	if pos.y == height:
		if height <= 10:
			return 4
		match _biome_at(pos.x, pos.z):
			"Dunes":
				return 4
			"Frostlands":
				return 15
			"Highlands":
				return 17
			"Forest":
				return 16
			_:
				return 1
	if pos.y < height - 5 and resonance_noise.get_noise_3d(pos.x, pos.y, pos.z) > 0.78:
		return 7
	if pos.y >= height - 3:
		return 2
	return 3

func get_block(pos: Vector3i) -> int:
	if not _is_inside_world(pos.x, pos.z) or pos.y < 0 or pos.y >= WORLD_HEIGHT:
		return 0
	if edits.has(pos):
		return int(edits[pos])
	var generated := _base_block(pos)
	if generated != 0:
		return generated
	return _generated_feature_block(pos)

func set_block(pos: Vector3i, block_id: int) -> void:
	if not _is_inside_world(pos.x, pos.z) or pos.y < 0 or pos.y >= WORLD_HEIGHT:
		return
	if network_manager != null and network_manager.connected:
		network_manager.request_block_change(pos, block_id)
		return
	apply_network_block(pos, block_id)

func apply_network_block(pos: Vector3i, block_id: int) -> void:
	if not _is_inside_world(pos.x, pos.z) or pos.y < 0 or pos.y >= WORLD_HEIGHT:
		return
	if block_id == _base_block(pos):
		edits.erase(pos)
	else:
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
	if not chunks.has(key):
		return
	chunks[key].queue_free()
	chunks.erase(key)
	_build_chunk(key)

func _chunk_data_index(x: int, y: int, z: int) -> int:
	return x * CHUNK_SIZE * CHUNK_SIZE + y * CHUNK_SIZE + z


func _build_chunk(key: Vector3i) -> void:
	# Cache generated block IDs once so terrain noise is not recalculated
	# repeatedly for every visible-face check.
	var block_data := PackedInt32Array()
	block_data.resize(CHUNK_SIZE * CHUNK_SIZE * CHUNK_SIZE)
	var origin := key * CHUNK_SIZE
	for x in range(CHUNK_SIZE):
		for y in range(CHUNK_SIZE):
			for z in range(CHUNK_SIZE):
				var world_pos := origin + Vector3i(x, y, z)
				block_data[_chunk_data_index(x, y, z)] = get_block(world_pos)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for x in range(CHUNK_SIZE):
		for y in range(CHUNK_SIZE):
			for z in range(CHUNK_SIZE):
				var block_id := block_data[_chunk_data_index(x, y, z)]
				if block_id == 0:
					continue
				var world_pos := origin + Vector3i(x, y, z)
				var color := _block_color(block_id)
				for face in FACE_DATA:
					var normal: Vector3i = face["n"]
					var nx := x + normal.x
					var ny := y + normal.y
					var nz := z + normal.z
					var neighbor_id := 0
					if nx >= 0 and nx < CHUNK_SIZE and ny >= 0 and ny < CHUNK_SIZE and nz >= 0 and nz < CHUNK_SIZE:
						neighbor_id = block_data[_chunk_data_index(nx, ny, nz)]
					else:
						neighbor_id = get_block(world_pos + normal)
					if neighbor_id != 0:
						continue
					var face_vertices: Array = face["v"]
					var vertex_start := vertices.size()
					for corner in face_vertices:
						vertices.append(Vector3(x, y, z) + corner)
						normals.append(Vector3(normal))
						colors.append(color)
					indices.append_array(PackedInt32Array([vertex_start, vertex_start + 1, vertex_start + 2, vertex_start, vertex_start + 2, vertex_start + 3]))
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

func save_world(player_position: Vector3, game_mode: String, hardcore_locked: bool, crop_growth: Array = [], villager_data: Array = []) -> bool:
	var directory_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("VoxelCraft: Could not create save directory.")
		return false
	var edit_rows: Array[Dictionary] = []
	for pos in edits:
		edit_rows.append({"x": pos.x, "y": pos.y, "z": pos.z, "id": int(edits[pos])})
	var payload := {
		"format_version": 1,
		"world_name": world_name,
		"dimension": dimension_id,
		"seed": world_seed,
		"game_mode": game_mode,
		"player_position": [player_position.x, player_position.y, player_position.z],
		"hardcore_locked": hardcore_locked,
		"player_health": player.health if player != null else 20.0,
		"player_hunger": player.hunger if player != null else 20.0,
		"inventory_counts": player.inventory_counts if player != null else [],
		"selected_slot": player.selected_slot if player != null else 0,
		"resonance_shards": player.resonance_shards if player != null else 0,
		"tool_durability": player.tool_durability if player != null else 100,
		"tool_durability_by_id": player.tool_durability_by_id if player != null else {22: 100, 25: 80, 26: 160, 27: 240},
		"armor_durability": player.armor_durability if player != null else 120,
		"has_bed_spawn": player.has_bed_spawn if player != null else false,
		"bed_spawn_position": [player.bed_spawn_position.x, player.bed_spawn_position.y, player.bed_spawn_position.z] if player != null else [],
		"crop_growth": crop_growth,
		"villagers": villager_data,
		"edits": edit_rows
	}
	var file := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	if file == null:
		push_error("VoxelCraft: Could not open world save file.")
		return false
	file.store_string(JSON.stringify(payload))
	file.close()
	return true

func load_world() -> Dictionary:
	if not FileAccess.file_exists(SAVE_FILE):
		return {}
	var file := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("format_version", 0)) != 1:
		push_warning("VoxelCraft: Save file is invalid or unsupported.")
		return {}
	var rows: Variant = parsed.get("edits", [])
	if typeof(rows) != TYPE_ARRAY:
		return {}
	edits.clear()
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var pos := Vector3i(int(row.get("x", 0)), int(row.get("y", 0)), int(row.get("z", 0)))
		if _is_inside_world(pos.x, pos.z):
			edits[pos] = int(row.get("id", 0))
	world_seed = int(parsed.get("seed", world_seed))
	world_name = str(parsed.get("world_name", "My Voxel World"))
	dimension_id = str(parsed.get("dimension", "Overworld"))
	_configure_noise()
	last_center = Vector2i(999999, 999999)
	return parsed


func _feature_hash(x: int, z: int) -> int:
	var value: int = x * 374761393 + z * 668265263 + world_seed * 1442695041
	value = (value ^ (value >> 13)) * 1274126177
	return absi(value ^ (value >> 16))

func _generated_feature_block(pos: Vector3i) -> int:
	if dimension_id != "Overworld" or pos.y < 1 or not _is_inside_world(pos.x, pos.z):
		return 0
	var cell_x := floori(float(pos.x) / 13.0)
	var cell_z := floori(float(pos.z) / 13.0)
	for gx in range(cell_x - 1, cell_x + 2):
		for gz in range(cell_z - 1, cell_z + 2):
			var h := _feature_hash(gx, gz)
			if h % 100 >= 48:
				continue
			var tx := gx * 13 + (h % 11) + 1
			var tz := gz * 13 + (floori(float(h) / 17.0) % 11) + 1
			var biome := _biome_at(tx, tz)
			if biome != "Forest" and biome != "Plains":
				continue
			var ground := _terrain_height(tx, tz)
			if ground < 13:
				continue
			var dx := pos.x - tx
			var dz := pos.z - tz
			var dy := pos.y - ground
			var trunk_height := 4 + (h % 3)
			if dx == 0 and dz == 0 and dy >= 1 and dy <= trunk_height:
				return 19
			if dy >= trunk_height - 1 and dy <= trunk_height + 2 and abs(dx) <= 2 and abs(dz) <= 2:
				if abs(dx) + abs(dz) <= 3 or dy == trunk_height + 2:
					return 20
	# Rare stone waymarkers: sparse landmarks, not full villages.
	var marker_x := floori(float(pos.x) / 96.0)
	var marker_z := floori(float(pos.z) / 96.0)
	for gx in range(marker_x - 1, marker_x + 2):
		for gz in range(marker_z - 1, marker_z + 2):
			var h := _feature_hash(gx + 9001, gz - 9001)
			if h % 9 != 0:
				continue
			var sx := gx * 96 + 24 + h % 43
			var sz := gz * 96 + 24 + (floori(float(h) / 23.0) % 43)
			var ground: int = _terrain_height(sx, sz)
			var dx: int = absi(pos.x - sx)
			var dz: int = absi(pos.z - sz)
			if dx <= 2 and dz <= 2 and pos.y == ground + 1 and (dx == 2 or dz == 2):
				return 17

	# Rare seeded village cottages in plains and forests.
	var village_x := floori(float(pos.x) / 320.0)
	var village_z := floori(float(pos.z) / 320.0)
	for vx in range(village_x - 1, village_x + 2):
		for vz in range(village_z - 1, village_z + 2):
			var vh := _feature_hash(vx + 41003, vz - 71009)
			if vh % 17 != 0:
				continue
			var bx := vx * 320 + 110 + vh % 70
			var bz := vz * 320 + 110 + (floori(float(vh) / 13.0) % 70)
			if _biome_at(bx, bz) not in ["Plains", "Forest"]:
				continue
			var ground := _terrain_height(bx, bz)
			var dx := pos.x - bx
			var dz := pos.z - bz
			var dy := pos.y - ground
			if abs(dx) <= 3 and abs(dz) <= 3 and dy >= 1 and dy <= 4:
				if dy == 4:
					return 32
				if abs(dx) == 3 or abs(dz) == 3:
					if dx == 0 and dz == -3 and dy == 1:
						return 0
					return 31
			if abs(dx) <= 1 and abs(dz) <= 1 and dy == 0:
				return 31
			# Furnishings inside the cottage footprint: a compact table and bed.
			if abs(dx) <= 1 and abs(dz) <= 1 and dy == 1:
				if dx == 0 and dz == 0:
					return 33
				if dx == -1 and dz == 0:
					return 37
	return 0

func _block_color(block_id: int) -> Color:
	if resource_pack_manager != null:
		var override_color: Color = resource_pack_manager.get_block_color_override(block_id)
		if override_color.a > 0.0:
			return override_color
	match block_id:
		1: return Color(0.28, 0.58, 0.20)
		2: return Color(0.42, 0.27, 0.16)
		3: return Color(0.48, 0.50, 0.52)
		4: return Color(0.78, 0.70, 0.48)
		5: return Color(0.38, 0.24, 0.12)
		6: return Color(0.18, 0.43, 0.16)
		7: return Color(0.10, 0.88, 0.92)
		8: return Color(0.72, 0.48, 0.24)
		9: return Color(0.18, 0.92, 0.76)
		10: return Color(0.24, 0.10, 0.12) if dimension_id == "Hell" else Color(0.42, 0.30, 0.24)
		11: return Color(0.95, 0.20, 0.08) if dimension_id == "Hell" else Color(0.55, 0.55, 0.55)
		12: return Color(0.56, 0.72, 0.92)
		13: return Color(0.82, 0.88, 0.94)
		14: return Color(0.16, 0.22, 0.28)
		15: return Color(0.82, 0.91, 0.98)
		16: return Color(0.24, 0.43, 0.22)
		17: return Color(0.55, 0.57, 0.61)
		18: return Color(0.20, 0.52, 0.82)
		19: return Color(0.34, 0.20, 0.10)
		20: return Color(0.18, 0.48, 0.20)
		31: return Color(0.62, 0.43, 0.25)
		32: return Color(0.30, 0.18, 0.12)
		33: return Color(0.42, 0.24, 0.12)
		37: return Color(0.72, 0.28, 0.38)
		40: return Color(0.30, 0.19, 0.12)
		41: return Color(0.32, 0.72, 0.24)
		42: return Color(0.22, 0.58, 0.18)
		43: return Color(0.88, 0.72, 0.22)
		_: return Color.WHITE

func refresh_rendering() -> void:
	_configure_block_material()
	for chunk in chunks.values():
		chunk.queue_free()
	chunks.clear()
	last_center = Vector2i(999999, 999999)

func apply_network_edit_snapshot(rows: Array) -> void:
	edits.clear()
	for row in rows:
		if not (row is Dictionary):
			continue
		var pos := Vector3i(int(row.get("x", 0)), int(row.get("y", -1)), int(row.get("z", 0)))
		var block_id := int(row.get("id", -1))
		if not _is_inside_world(pos.x, pos.z) or pos.y < 0 or pos.y >= WORLD_HEIGHT or block_id < 0 or block_id > 64:
			continue
		if block_id == _base_block(pos):
			edits.erase(pos)
		else:
			edits[pos] = block_id
	for chunk in chunks.values():
		chunk.queue_free()
	chunks.clear()
	last_center = Vector2i(999999, 999999)
	if player != null:
		_refresh_chunks(Vector2i(floori(player.global_position.x / CHUNK_SIZE), floori(player.global_position.z / CHUNK_SIZE)))
