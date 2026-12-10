extends Node
class_name VoxelNetworkManager

signal status_changed(message: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

const DEFAULT_PORT := 24567
const MAX_PLAYERS := 8
const SYNC_INTERVAL := 0.05
var remote_players: Dictionary = {}
var local_player: Node3D
var sync_clock := 0.0
var connected := false
var applying_remote_edit := false
var pending_world_info: Dictionary = {}

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func host_game(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(port, MAX_PLAYERS - 1)
	if result != OK:
		status_changed.emit("Could not host server: %s" % error_string(result))
		return result
	multiplayer.multiplayer_peer = peer
	connected = true
	status_changed.emit("Hosting on port %d. Share your public IP with friends." % port)
	return OK

func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address.strip_edges(), port)
	if result != OK:
		status_changed.emit("Could not start connection: %s" % error_string(result))
		return result
	multiplayer.multiplayer_peer = peer
	status_changed.emit("Connecting to %s:%d..." % [address, port])
	return OK

func disconnect_from_game() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	connected = false
	for peer_id in remote_players.keys():
		remote_players[peer_id].queue_free()
	remote_players.clear()
	status_changed.emit("Disconnected")

func set_local_player(value: Node3D) -> void:
	local_player = value
	if not pending_world_info.is_empty():
		_apply_world_info(pending_world_info)
		pending_world_info.clear()
	if connected and multiplayer.is_server():
		for peer_id in multiplayer.get_peers():
			_spawn_remote_avatar(peer_id)
		_sync_world_info_to_peers()

func _process(delta: float) -> void:
	if not connected or local_player == null:
		return
	sync_clock += delta
	if sync_clock < SYNC_INTERVAL:
		return
	sync_clock = 0.0
	var transform_data := {
		"p": [local_player.global_position.x, local_player.global_position.y, local_player.global_position.z],
		"r": [local_player.rotation.x, local_player.rotation.y, local_player.rotation.z]
	}
	if multiplayer.is_server():
		_receive_state(multiplayer.get_unique_id(), transform_data)
		_server_broadcast_state.rpc(multiplayer.get_unique_id(), transform_data)
	else:
		_submit_state.rpc_id(1, transform_data)

@rpc("any_peer", "call_remote", "unreliable")
func _submit_state(data: Dictionary) -> void:
	if not multiplayer.is_server() or not _valid_transform_data(data):
		return
	var sender := multiplayer.get_remote_sender_id()
	_receive_state(sender, data)
	_server_broadcast_state.rpc(sender, data)

@rpc("authority", "call_remote", "unreliable")
func _server_broadcast_state(peer_id: int, data: Dictionary) -> void:
	if _valid_transform_data(data):
		_receive_state(peer_id, data)

func _valid_transform_data(data: Dictionary) -> bool:
	if not data.has("p") or not data.has("r"):
		return false
	return data["p"] is Array and data["p"].size() == 3 and data["r"] is Array and data["r"].size() == 3

func _receive_state(peer_id: int, data: Dictionary) -> void:
	if peer_id == multiplayer.get_unique_id():
		return
	if not remote_players.has(peer_id):
		_spawn_remote_avatar(peer_id)
	var avatar: Node3D = remote_players[peer_id]
	var p: Array = data["p"]
	var r: Array = data["r"]
	avatar.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	avatar.rotation = Vector3(float(r[0]), float(r[1]), float(r[2]))

func _spawn_remote_avatar(peer_id: int) -> void:
	if remote_players.has(peer_id):
		return
	var avatar := Node3D.new()
	avatar.name = "RemotePlayer_%d" % peer_id
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.34
	mesh.height = 1.7
	body.mesh = mesh
	body.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.20, 0.68, 0.82)
	body.material_override = material
	avatar.add_child(body)
	var label := Label3D.new()
	label.text = "Player %d" % peer_id
	label.position.y = 2.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	avatar.add_child(label)
	get_tree().current_scene.add_child(avatar)
	remote_players[peer_id] = avatar
	peer_joined.emit(peer_id)

func _on_peer_connected(peer_id: int) -> void:
	status_changed.emit("Player %d connected" % peer_id)
	if multiplayer.is_server():
		_spawn_remote_avatar(peer_id)
		for existing_id in remote_players.keys():
			if existing_id != peer_id:
				var avatar: Node3D = remote_players[existing_id]
				var state := {"p": [avatar.global_position.x, avatar.global_position.y, avatar.global_position.z], "r": [avatar.rotation.x, avatar.rotation.y, avatar.rotation.z]}
				_server_broadcast_state.rpc_id(peer_id, existing_id, state)
		_sync_world_info_to_peer(peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	if remote_players.has(peer_id):
		remote_players[peer_id].queue_free()
		remote_players.erase(peer_id)
	peer_left.emit(peer_id)
	status_changed.emit("Player %d left" % peer_id)

func _on_connected() -> void:
	connected = true
	status_changed.emit("Connected to multiplayer server")

func _on_connection_failed() -> void:
	connected = false
	status_changed.emit("Connection failed. Check IP, port, and firewall/NAT settings.")

func _on_server_disconnected() -> void:
	disconnect_from_game()
	status_changed.emit("Server disconnected")

func request_block_change(block_position: Vector3i, block_id: int) -> void:
	if not connected or applying_remote_edit:
		return
	var payload := {"p": [block_position.x, block_position.y, block_position.z], "id": block_id}
	if multiplayer.is_server():
		_broadcast_block_change(block_position, block_id)
	else:
		_request_block_change.rpc_id(1, payload)

@rpc("any_peer", "call_remote", "reliable")
func _request_block_change(payload: Dictionary) -> void:
	if not multiplayer.is_server() or not payload.has("p") or not (payload["p"] is Array) or payload["p"].size() != 3:
		return
	var p: Array = payload["p"]
	var pos := Vector3i(int(p[0]), int(p[1]), int(p[2]))
	var block_id := int(payload.get("id", 0))
	if pos.y < 0 or pos.y >= 48 or block_id < 0 or block_id > 64:
		return
	_broadcast_block_change(pos, block_id)

func _broadcast_block_change(pos: Vector3i, block_id: int) -> void:
	if local_player != null and local_player.get("voxel_world") != null:
		local_player.voxel_world.apply_network_block(pos, block_id)
	_apply_block_change.rpc([pos.x, pos.y, pos.z], block_id)

@rpc("authority", "call_remote", "reliable")
func _apply_block_change(position_data: Array, block_id: int) -> void:
	if position_data.size() != 3 or local_player == null:
		return
	var pos := Vector3i(int(position_data[0]), int(position_data[1]), int(position_data[2]))
	if local_player.get("voxel_world") != null:
		local_player.voxel_world.apply_network_block(pos, block_id)

func _sync_world_info_to_peers() -> void:
	if not multiplayer.is_server() or local_player == null:
		return
	for peer_id in multiplayer.get_peers():
		_sync_world_info_to_peer(peer_id)

func _sync_world_info_to_peer(peer_id: int) -> void:
	if not multiplayer.is_server() or local_player == null:
		return
	var world = local_player.get("voxel_world")
	if world == null:
		return
	var info := {
		"seed": world.world_seed,
		"dimension": world.dimension_id,
		"name": world.world_name
	}
	_receive_world_info.rpc_id(peer_id, info)

@rpc("authority", "call_remote", "reliable")
func _receive_world_info(info: Dictionary) -> void:
	if not info.has("seed") or not info.has("dimension"):
		return
	pending_world_info = info.duplicate(true)
	if local_player != null:
		_apply_world_info(pending_world_info)
		pending_world_info.clear()

func _apply_world_info(info: Dictionary) -> void:
	if local_player == null:
		return
	var world = local_player.get("voxel_world")
	if world == null:
		return
	world.set_seed(int(info.get("seed", world.world_seed)))
	world.world_name = str(info.get("name", world.world_name))
	world.set_dimension(str(info.get("dimension", world.dimension_id)))
	world._refresh_chunks(Vector2i(floori(local_player.global_position.x / world.CHUNK_SIZE), floori(local_player.global_position.z / world.CHUNK_SIZE)))
