extends Node
class_name VoxelNetworkManager

signal status_changed(message: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal chat_received(sender_name: String, message: String)
signal remote_stats_changed(peer_id: int, stats: Dictionary)

const DEFAULT_PORT := 24567
const MAX_PLAYERS := 8
const SYNC_INTERVAL := 0.05
const STATS_SYNC_INTERVAL := 0.5
const BLOCK_EDIT_REACH := 7.0
const BLOCK_EDIT_INTERVAL_MS := 80
const MAX_SYNC_COORDINATE := 100000.0
var remote_players: Dictionary = {}
var local_player: Node3D
var sync_clock := 0.0
var connected := false
var applying_remote_edit := false
var pending_world_info: Dictionary = {}
var display_name := "Player"
var player_names: Dictionary = {}
var remote_player_stats: Dictionary = {}
var stats_clock := 0.0
var pending_edit_rows: Array = []
var last_block_edit_msec: Dictionary = {}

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
	player_names.clear()
	remote_player_stats.clear()
	last_block_edit_msec.clear()
	pending_edit_rows.clear()
	pending_world_info.clear()
	status_changed.emit("Disconnected")

func set_local_player(value: Node3D) -> void:
	local_player = value
	if not pending_world_info.is_empty():
		_apply_world_info(pending_world_info)
		pending_world_info.clear()
	if not pending_edit_rows.is_empty() and local_player.get("voxel_world") != null:
		local_player.voxel_world.apply_network_edit_snapshot(pending_edit_rows)
		pending_edit_rows.clear()
	if connected and multiplayer.is_server():
		_set_profile(multiplayer.get_unique_id(), display_name)
		_broadcast_profile(multiplayer.get_unique_id(), display_name)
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
	stats_clock += SYNC_INTERVAL
	if stats_clock >= STATS_SYNC_INTERVAL:
		stats_clock = 0.0
		_send_player_stats()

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
	if not (data["p"] is Array) or data["p"].size() != 3 or not (data["r"] is Array) or data["r"].size() != 3:
		return false
	for value in data["p"]:
		if not (value is int or value is float) or not is_finite(float(value)) or absf(float(value)) > MAX_SYNC_COORDINATE:
			return false
	for value in data["r"]:
		if not (value is int or value is float) or not is_finite(float(value)) or absf(float(value)) > TAU * 4.0:
			return false
	return true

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
	label.name = "NameLabel"
	label.text = str(player_names.get(peer_id, "Player %d" % peer_id))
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
		for existing_id in player_names.keys():
			_receive_profile.rpc_id(peer_id, int(existing_id), str(player_names[existing_id]))

func _on_peer_disconnected(peer_id: int) -> void:
	if remote_players.has(peer_id):
		remote_players[peer_id].queue_free()
		remote_players.erase(peer_id)
	player_names.erase(peer_id)
	remote_player_stats.erase(peer_id)
	last_block_edit_msec.erase(peer_id)
	peer_left.emit(peer_id)
	status_changed.emit("Player %d left" % peer_id)

func _on_connected() -> void:
	connected = true
	status_changed.emit("Connected to multiplayer server")
	_submit_profile.rpc_id(1, {"name": display_name})

func _on_connection_failed() -> void:
	connected = false
	status_changed.emit("Connection failed. Check IP, port, and firewall/NAT settings.")

func _on_server_disconnected() -> void:
	disconnect_from_game()
	status_changed.emit("Server disconnected")

func request_block_change(block_position: Vector3i, block_id: int) -> void:
	if not connected or applying_remote_edit:
		return
	var peer_id := multiplayer.get_unique_id()
	if multiplayer.is_server():
		if _can_peer_edit_block(peer_id, block_position, block_id):
			_broadcast_block_change(block_position, block_id)
	else:
		var payload := {"p": [block_position.x, block_position.y, block_position.z], "id": block_id}
		_request_block_change.rpc_id(1, payload)

@rpc("any_peer", "call_remote", "reliable")
func _request_block_change(payload: Dictionary) -> void:
	if not multiplayer.is_server() or not payload.has("p") or not (payload["p"] is Array) or payload["p"].size() != 3:
		return
	var p: Array = payload["p"]
	for value in p:
		if not (value is int or value is float) or not is_finite(float(value)):
			return
	var raw_id = payload.get("id", -1)
	if not (raw_id is int or raw_id is float) or not is_finite(float(raw_id)):
		return
	var pos := Vector3i(int(p[0]), int(p[1]), int(p[2]))
	var block_id := int(raw_id)
	var sender := multiplayer.get_remote_sender_id()
	if not _can_peer_edit_block(sender, pos, block_id):
		return
	_broadcast_block_change(pos, block_id)

func _can_peer_edit_block(peer_id: int, pos: Vector3i, block_id: int) -> bool:
	if pos.y < 0 or pos.y >= 48 or block_id < 0 or block_id > 64:
		return false
	var now := Time.get_ticks_msec()
	var previous := int(last_block_edit_msec.get(peer_id, 0))
	if now - previous < BLOCK_EDIT_INTERVAL_MS:
		return false
	var player_position := Vector3.ZERO
	if peer_id == multiplayer.get_unique_id():
		if local_player == null:
			return false
		player_position = local_player.global_position
	elif remote_players.has(peer_id):
		player_position = (remote_players[peer_id] as Node3D).global_position
	else:
		return false
	var block_center := Vector3(pos) + Vector3(0.5, 0.5, 0.5)
	if player_position.distance_to(block_center) > BLOCK_EDIT_REACH:
		return false
	last_block_edit_msec[peer_id] = now
	return true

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
	_send_world_edits_to_peer(peer_id)

@rpc("authority", "call_remote", "reliable")
func _receive_world_info(info: Dictionary) -> void:
	if not info.has("seed") or not info.has("dimension"):
		return
	pending_world_info = info.duplicate(true)
	if local_player != null:
		_apply_world_info(pending_world_info)
		pending_world_info.clear()


func _send_world_edits_to_peer(peer_id: int) -> void:
	if not multiplayer.is_server() or local_player == null:
		return
	var world = local_player.get("voxel_world")
	if world == null:
		return
	var rows: Array = []
	for pos in world.edits:
		rows.append({"x": pos.x, "y": pos.y, "z": pos.z, "id": int(world.edits[pos])})
	if rows.is_empty():
		_receive_world_edit_batch.rpc_id(peer_id, [], true)
		return
	for start in range(0, rows.size(), 80):
		var batch: Array = rows.slice(start, mini(start + 80, rows.size()))
		_receive_world_edit_batch.rpc_id(peer_id, batch, start + 80 >= rows.size())

@rpc("authority", "call_remote", "reliable")
func _receive_world_edit_batch(rows: Array, is_last: bool) -> void:
	if rows.size() > 80:
		return
	for row in rows:
		if row is Dictionary:
			pending_edit_rows.append(row)
	if is_last and local_player != null and local_player.get("voxel_world") != null:
		local_player.voxel_world.apply_network_edit_snapshot(pending_edit_rows)
		pending_edit_rows.clear()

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

func set_display_name(value: String) -> void:
	display_name = value.strip_edges().substr(0, 16)
	if display_name.is_empty():
		display_name = "Player"
	if connected:
		if multiplayer.is_server():
			_set_profile(multiplayer.get_unique_id(), display_name)
			_broadcast_profile(multiplayer.get_unique_id(), display_name)
		else:
			_submit_profile.rpc_id(1, {"name": display_name})

@rpc("any_peer", "call_remote", "reliable")
func _submit_profile(data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	var name_value := str(data.get("name", "Player")).strip_edges().substr(0, 16)
	if name_value.is_empty():
		name_value = "Player %d" % sender
	_set_profile(sender, name_value)
	_broadcast_profile(sender, name_value)

func _set_profile(peer_id: int, name_value: String) -> void:
	player_names[peer_id] = name_value
	if remote_players.has(peer_id):
		var label := remote_players[peer_id].get_node_or_null("NameLabel") as Label3D
		if label != null:
			label.text = name_value

func _broadcast_profile(peer_id: int, name_value: String) -> void:
	_set_profile(peer_id, name_value)
	_receive_profile.rpc(peer_id, name_value)

@rpc("authority", "call_remote", "reliable")
func _receive_profile(peer_id: int, name_value: String) -> void:
	_set_profile(peer_id, name_value)

func send_chat(message: String) -> void:
	var clean := message.strip_edges().substr(0, 160)
	if clean.is_empty() or not connected:
		return
	if multiplayer.is_server():
		_broadcast_chat(multiplayer.get_unique_id(), clean)
	else:
		_submit_chat.rpc_id(1, clean)

@rpc("any_peer", "call_remote", "reliable")
func _submit_chat(message: String) -> void:
	if not multiplayer.is_server():
		return
	_broadcast_chat(multiplayer.get_remote_sender_id(), message.strip_edges().substr(0, 160))

func _broadcast_chat(peer_id: int, message: String) -> void:
	if message.is_empty():
		return
	var sender_name := str(player_names.get(peer_id, "Player %d" % peer_id))
	chat_received.emit(sender_name, message)
	_receive_chat.rpc(sender_name, message)

@rpc("authority", "call_remote", "reliable")
func _receive_chat(sender_name: String, message: String) -> void:
	chat_received.emit(sender_name.substr(0, 16), message.substr(0, 160))

func _send_player_stats() -> void:
	if local_player == null:
		return
	var stats := {
		"health": float(local_player.get("health")),
		"hunger": float(local_player.get("hunger")),
		"resonance": int(local_player.get("resonance_shards")),
		"inventory": local_player.get("inventory_counts").duplicate()
	}
	if multiplayer.is_server():
		_receive_player_stats(multiplayer.get_unique_id(), stats)
		_server_broadcast_stats.rpc(multiplayer.get_unique_id(), stats)
	else:
		_submit_player_stats.rpc_id(1, stats)

@rpc("any_peer", "call_remote", "unreliable")
func _submit_player_stats(stats: Dictionary) -> void:
	if not multiplayer.is_server() or not _valid_stats(stats):
		return
	var sender := multiplayer.get_remote_sender_id()
	_receive_player_stats(sender, stats)
	_server_broadcast_stats.rpc(sender, stats)

@rpc("authority", "call_remote", "unreliable")
func _server_broadcast_stats(peer_id: int, stats: Dictionary) -> void:
	if _valid_stats(stats):
		_receive_player_stats(peer_id, stats)

func _valid_stats(stats: Dictionary) -> bool:
	if not stats.has("health") or not stats.has("hunger") or not stats.has("inventory") or not stats.has("resonance"):
		return false
	if not (stats["inventory"] is Array) or stats["inventory"].size() != 19:
		return false
	for key in ["health", "hunger", "resonance"]:
		var value = stats[key]
		if not (value is int or value is float) or not is_finite(float(value)):
			return false
	if float(stats["health"]) < 0.0 or float(stats["health"]) > 20.0:
		return false
	if float(stats["hunger"]) < 0.0 or float(stats["hunger"]) > 20.0:
		return false
	if int(stats["resonance"]) < 0 or int(stats["resonance"]) > 1000000:
		return false
	for count in stats["inventory"]:
		if not (count is int or count is float) or not is_finite(float(count)) or float(count) < 0.0 or float(count) > 1000000.0:
			return false
	return true

func _receive_player_stats(peer_id: int, stats: Dictionary) -> void:
	if peer_id == multiplayer.get_unique_id():
		return
	remote_player_stats[peer_id] = stats.duplicate(true)
	remote_stats_changed.emit(peer_id, remote_player_stats[peer_id])
