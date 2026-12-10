extends CharacterBody3D
class_name VoxelPlayer

const MOVE_SPEED := 6.0
const SPRINT_SPEED := 9.0
const JUMP_VELOCITY := 6.5
const REACH := 6.0

var voxel_world
var game_mode := "Survival"
var selected_block := 1
var resonance_shards := 0
var look_sensitivity := 0.0025
var yaw := 0.0
var pitch := 0.0
var third_person := false
var gravity := 18.0
var pivot: Node3D
var camera: Camera3D
var touch_move := Vector2.ZERO
var touch_jump := false
var touch_sprint := false
var touch_break := false
var touch_place := false
var touch_fly_down := false
var look_touch_id := -1
var dead := false

func _ready() -> void:
	floor_snap_length = 0.25
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.9
	add_child(collider)
	pivot = Node3D.new()
	pivot.position.y = 1.55
	add_child(pivot)
	camera = Camera3D.new()
	camera.current = true
	pivot.add_child(camera)
	_update_camera()
	var body_mesh := MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.34
	body.height = 1.7
	body_mesh.mesh = body
	body_mesh.position.y = 0.9
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.18, 0.36, 0.72)
	body_mesh.material_override = body_mat
	add_child(body_mesh)

func _update_camera() -> void:
	if camera == null:
		return
	if third_person:
		camera.position = Vector3(0, 0.4, 4.2)
		camera.rotation = Vector3(0, PI, 0)
	else:
		camera.position = Vector3.ZERO
		camera.rotation = Vector3.ZERO

func set_camera_mode(use_third_person: bool) -> void:
	third_person = use_third_person
	_update_camera()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(event.relative)
	elif event is InputEventScreenDrag:
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.36:
			_apply_look(event.relative)
	if event.is_action_pressed("toggle_camera"):
		third_person = not third_person
		_update_camera()
	if event.is_action_pressed("break_block"):
		_interact_block(false)
	if event.is_action_pressed("place_block"):
		_interact_block(true)

func _apply_look(relative: Vector2) -> void:
	yaw -= relative.x * look_sensitivity
	pitch = clampf(pitch - relative.y * look_sensitivity, deg_to_rad(-88), deg_to_rad(88))
	rotation.y = yaw
	pivot.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector3.ZERO
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input_dir += touch_move
	input_dir = input_dir.limit_length(1.0)
	var move_dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var sprinting := Input.is_action_pressed("sprint") or touch_sprint
	var speed := SPRINT_SPEED if sprinting else MOVE_SPEED
	var jumping := Input.is_action_pressed("jump") or touch_jump
	if game_mode == "Creative":
		velocity.y = speed if jumping else (-speed if touch_fly_down else 0.0)
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif jumping:
			velocity.y = JUMP_VELOCITY
	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	move_and_slide()
	if touch_break:
		_interact_block(false)
		touch_break = false
	if touch_place:
		_interact_block(true)
		touch_place = false

func _interact_block(place: bool) -> void:
	if voxel_world == null or dead:
		return
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * REACH)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var normal: Vector3 = hit["normal"]
	var point: Vector3 = hit["position"]
	var offset := 0.02 if place else -0.02
	var target := Vector3i(floori(point.x + normal.x * offset), floori(point.y + normal.y * offset), floori(point.z + normal.z * offset))
	if place:
		var player_block := Vector3i(floori(global_position.x), floori(global_position.y + 0.9), floori(global_position.z))
		if target != player_block and (game_mode == "Creative" or selected_block > 0):
			voxel_world.set_block(target, selected_block)
	else:
		if voxel_world.get_block(target) == 7:
			resonance_shards += 1
		voxel_world.set_block(target, 0)

func set_selected_block(block_id: int) -> void:
	selected_block = clampi(block_id, 1, 6)

func set_move_input(value: Vector2) -> void:
	touch_move = value.limit_length(1.0)

func set_touch_action(action: String, pressed: bool) -> void:
	match action:
		"jump": touch_jump = pressed
		"sprint": touch_sprint = pressed
		"break": touch_break = pressed
		"place": touch_place = pressed
		"fly_down": touch_fly_down = pressed

func set_game_mode(value: String) -> void:
	game_mode = value
