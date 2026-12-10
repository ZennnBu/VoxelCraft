extends CharacterBody3D
class_name VoxelPlayer

const MOVE_SPEED := 6.0
const SPRINT_SPEED := 9.0
const JUMP_VELOCITY := 6.5
const REACH := 6.0

var voxel_world: Node3D
var game_mode := "Survival"
var selected_block := 1
var look_sensitivity := 0.0025
var yaw := 0.0
var pitch := 0.0
var third_person := false
var gravity := 18.0
var pivot: Node3D
var camera: Camera3D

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

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * look_sensitivity
		pitch = clampf(pitch - event.relative.y * look_sensitivity, deg_to_rad(-88), deg_to_rad(88))
		rotation.y = yaw
		pivot.rotation.x = pitch
	if event.is_action_pressed("toggle_camera"):
		third_person = not third_person
		_update_camera()
	if event.is_action_pressed("break_block"):
		_interact_block(false)
	if event.is_action_pressed("place_block"):
		_interact_block(true)
	if event is InputEventScreenTouch and event.pressed:
		pass

func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else MOVE_SPEED
	if game_mode == "Creative" and Input.is_action_pressed("jump"):
		velocity.y = speed
	elif game_mode == "Creative" and Input.is_key_pressed(KEY_CTRL):
		velocity.y = -speed
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	move_and_slide()

func _interact_block(place: bool) -> void:
	if voxel_world == null:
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
	var target := Vector3i(floori(point.x + (normal.x * (0.02 if place else -0.02))), floori(point.y + (normal.y * (0.02 if place else -0.02))), floori(point.z + (normal.z * (0.02 if place else -0.02))))
	if place:
		if game_mode == "Creative" or selected_block > 0:
			voxel_world.set_block(target, selected_block)
	else:
		voxel_world.set_block(target, 0)

func set_selected_block(block_id: int) -> void:
	selected_block = clampi(block_id, 1, 6)
