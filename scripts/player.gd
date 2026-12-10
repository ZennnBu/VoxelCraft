extends CharacterBody3D
class_name VoxelPlayer

signal stats_changed
signal player_died

const MOVE_SPEED := 6.0
const SPRINT_SPEED := 9.0
const JUMP_VELOCITY := 6.5
const REACH := 6.0
const HOTBAR_SIZE := 9
const MAX_HEALTH := 20.0
const MAX_HUNGER := 20.0
const MAX_OXYGEN := 10.0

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
var dead := false
var health := MAX_HEALTH
var hunger := MAX_HUNGER
var oxygen := MAX_OXYGEN
var drowning_clock := 0.0
var inventory_ids: Array[int] = [1,2,3,4,5,6,7,8,9,10,11,12,13,14,22,23,24,34,35,25,26,27]
var inventory_counts: Array[int] = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,0,0,0,0]
var armor_equipped := false
var swimming := false
var interaction_message := ""
var selected_slot := 0
var hunger_clock := 0.0
var damage_clock := 0.0
var previous_y := 30.0
var inventory_open := false
var crafting_open := false
var gameplay_manager
var tool_max_durability := 100
var tool_durability := 100
var tool_durability_by_id: Dictionary = {22: 100, 25: 80, 26: 160, 27: 240}
var armor_max_durability := 120
var armor_durability := 120
var bed_spawn_position := Vector3.ZERO
var has_bed_spawn := false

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
	previous_y = global_position.y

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
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			select_hotbar_slot(event.keycode - KEY_1)
		elif event.keycode == KEY_E:
			inventory_open = not inventory_open
		elif event.keycode == KEY_C:
			crafting_open = not crafting_open
			inventory_open = false
		elif event.keycode == KEY_F:
			eat_food()
		elif event.keycode == KEY_G and gameplay_manager != null:
			gameplay_manager.player_attack()
		elif event.keycode == KEY_T and gameplay_manager != null:
			gameplay_manager.till_target(_get_target_block())
		elif event.keycode == KEY_P and gameplay_manager != null:
			gameplay_manager.plant_target(_get_target_block())
		elif event.keycode == KEY_U:
			toggle_armor()
		elif event.keycode == KEY_V and gameplay_manager != null:
			interaction_message = gameplay_manager.trade_with_villager()
		elif event.keycode == KEY_B:
			_set_bed_spawn()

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
	swimming = _is_in_water()
	if game_mode == "Creative":
		velocity.y = speed if jumping else (-speed if touch_fly_down else 0.0)
	elif swimming:
		velocity.y = move_toward(velocity.y, 1.8 if jumping else 0.35, 7.0 * delta)
		if not jumping:
			velocity.y -= gravity * 0.16 * delta
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif jumping:
			velocity.y = JUMP_VELOCITY
	var water_speed := 0.62 if swimming else 1.0
	velocity.x = move_dir.x * speed * water_speed
	velocity.z = move_dir.z * speed * water_speed
	move_and_slide()
	if touch_break:
		_interact_block(false)
		touch_break = false
	if touch_place:
		_interact_block(true)
		touch_place = false
	_update_survival(delta)

func _is_in_water() -> bool:
	if voxel_world == null:
		return false
	var feet := Vector3i(floori(global_position.x), floori(global_position.y + 0.25), floori(global_position.z))
	var torso := Vector3i(floori(global_position.x), floori(global_position.y + 1.0), floori(global_position.z))
	return voxel_world.get_block(feet) == 18 or voxel_world.get_block(torso) == 18

func _update_survival(delta: float) -> void:
	if game_mode == "Creative":
		previous_y = global_position.y
		return
	if is_on_floor():
		var fall_distance := previous_y - global_position.y
		if fall_distance > 4.0:
			take_damage((fall_distance - 3.0) * 1.5)
		previous_y = global_position.y
	else:
		previous_y = maxf(previous_y, global_position.y)
	if swimming:
		oxygen = maxf(0.0, oxygen - delta)
		if oxygen <= 0.0:
			drowning_clock += delta
			if drowning_clock >= 2.0:
				drowning_clock = 0.0
				take_damage(1.0)
	else:
		oxygen = minf(MAX_OXYGEN, oxygen + delta * 2.5)
		drowning_clock = 0.0
	hunger_clock += delta
	if hunger_clock >= 18.0:
		hunger_clock = 0.0
		hunger = maxi(0, hunger - 1)
		if hunger == 0:
			take_damage(1.0)
		elif hunger >= 17 and health < MAX_HEALTH:
			health = minf(MAX_HEALTH, health + 1.0)
		stats_changed.emit()


func toggle_armor() -> void:
	if armor_equipped:
		armor_equipped = false
	elif remove_item(35, 1):
		armor_equipped = true

func _get_target_block() -> Vector3i:
	if voxel_world == null or camera == null:
		return Vector3i.ZERO
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * REACH)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector3i.ZERO
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	return Vector3i(floori(point.x - normal.x * 0.02), floori(point.y - normal.y * 0.02), floori(point.z - normal.z * 0.02))

func take_damage(amount: float) -> void:
	if dead or game_mode == "Creative":
		return
	var final_damage := amount
	if armor_equipped:
		final_damage *= 0.65
		armor_durability = maxi(0, armor_durability - maxi(1, ceili(amount)))
		if armor_durability <= 0:
			armor_equipped = false
			interaction_message = "Field Armor broke! Craft a replacement."
	health = maxf(0.0, health - final_damage)
	stats_changed.emit()
	if health <= 0.0:
		die()

func die() -> void:
	if dead:
		return
	dead = true
	velocity = Vector3.ZERO
	player_died.emit()

func get_respawn_position(default_position: Vector3) -> Vector3:
	return bed_spawn_position if has_bed_spawn else default_position

func _set_bed_spawn() -> void:
	if voxel_world == null:
		return
	var bed_pos := _get_target_block()
	if voxel_world.get_block(bed_pos) != 37:
		interaction_message = "Look at a bed and press B to set your spawn."
		return
	bed_spawn_position = Vector3(bed_pos.x + 0.5, bed_pos.y + 1.0, bed_pos.z + 0.5)
	has_bed_spawn = true
	interaction_message = "Bed spawn point set!"

func respawn(spawn_position: Vector3) -> void:
	if game_mode == "Hardcore":
		return
	dead = false
	health = MAX_HEALTH
	hunger = MAX_HUNGER
	oxygen = MAX_OXYGEN
	drowning_clock = 0.0
	global_position = spawn_position
	velocity = Vector3.ZERO
	previous_y = spawn_position.y
	stats_changed.emit()

func eat_food() -> bool:
	if hunger >= MAX_HUNGER:
		return false
	var index := inventory_ids.find(9)
	if index < 0 or inventory_counts[index] <= 0:
		return false
	inventory_counts[index] -= 1
	hunger = minf(MAX_HUNGER, hunger + 6.0)
	health = minf(MAX_HEALTH, health + 2.0)
	interaction_message = "Ate food: +6 hunger, +2 health."
	stats_changed.emit()
	return true

func add_item(block_id: int, amount: int = 1) -> void:
	var index := inventory_ids.find(block_id)
	if index < 0:
		return
	if block_id in tool_durability_by_id and inventory_counts[index] <= 0:
		tool_durability_by_id[block_id] = int({22: 100, 25: 80, 26: 160, 27: 240}[block_id])
		if block_id == 22:
			tool_durability = tool_max_durability
	inventory_counts[index] += amount
	stats_changed.emit()

func has_item(block_id: int, amount: int) -> bool:
	var index := inventory_ids.find(block_id)
	return index >= 0 and inventory_counts[index] >= amount

func remove_item(block_id: int, amount: int) -> bool:
	if not has_item(block_id, amount):
		return false
	var index := inventory_ids.find(block_id)
	inventory_counts[index] -= amount
	if block_id in tool_durability_by_id and inventory_counts[index] <= 0:
		tool_durability_by_id[block_id] = 0
		if block_id == 22:
			tool_durability = 0
	stats_changed.emit()
	return true

func _damage_selected_tool() -> void:
	if not tool_durability_by_id.has(selected_block) or not has_item(selected_block, 1) or game_mode == "Creative":
		return
	var durability := maxi(0, int(tool_durability_by_id[selected_block]) - 1)
	tool_durability_by_id[selected_block] = durability
	if selected_block == 22:
		tool_durability = durability
	var tool_name := _tool_name(selected_block)
	var maximum := int({22: 100, 25: 80, 26: 160, 27: 240}[selected_block])
	if durability == 0:
		remove_item(selected_block, 1)
		interaction_message = "%s broke! Craft another one." % tool_name
	else:
		interaction_message = "%s durability: %d/%d" % [tool_name, durability, maximum]
	stats_changed.emit()

func _tool_name(item_id: int) -> String:
	return str({22: "Stone Tool", 25: "Wood Tool", 26: "Ember Tool", 27: "Resonance Pickaxe"}.get(item_id, "Tool"))

func _is_placeable_block(block_id: int) -> bool:
	return block_id in [1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 31, 32, 33, 37, 40, 41, 42, 43]

func craft_basic() -> void:
	if game_mode == "Creative":
		add_item(8, 4)
	elif remove_item(3, 2):
		add_item(8, 4)
	elif remove_item(8, 2):
		add_item(9, 1)
	stats_changed.emit()

func select_hotbar_slot(slot: int) -> void:
	selected_slot = clampi(slot, 0, HOTBAR_SIZE - 1)
	selected_block = inventory_ids[selected_slot]
	stats_changed.emit()

func swap_inventory_slots(first: int, second: int) -> void:
	if first < 0 or first >= inventory_ids.size() or second < 0 or second >= inventory_ids.size():
		return
	if first == second:
		return
	var item_id := inventory_ids[first]
	inventory_ids[first] = inventory_ids[second]
	inventory_ids[second] = item_id
	var item_count := inventory_counts[first]
	inventory_counts[first] = inventory_counts[second]
	inventory_counts[second] = item_count
	selected_block = inventory_ids[selected_slot]
	stats_changed.emit()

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
		var has_block := _is_placeable_block(selected_block) and (game_mode == "Creative" or has_item(selected_block, 1))
		if target != player_block and has_block:
			voxel_world.set_block(target, selected_block)
			if game_mode != "Creative":
				remove_item(selected_block, 1)
	else:
		if gameplay_manager != null and gameplay_manager.harvest_target(target):
			return
		var mined_id: int = voxel_world.get_block(target)
		if mined_id > 0:
			if mined_id == 7:
				resonance_shards += 1
			if game_mode != "Creative":
				add_item(mined_id, 1)
				_damage_selected_tool()
			voxel_world.set_block(target, 0)
			stats_changed.emit()

func set_selected_block(block_id: int) -> void:
	selected_block = clampi(block_id, 1, 9)

func set_move_input(value: Vector2) -> void:
	touch_move = value.limit_length(1.0)

func set_touch_action(action: String, pressed: bool) -> void:
	match action:
		"jump": touch_jump = pressed
		"sprint": touch_sprint = pressed
		"break": touch_break = pressed
		"place": touch_place = pressed
		"fly_down": touch_fly_down = pressed
		"craft":
			if pressed:
				crafting_open = not crafting_open
				inventory_open = false
		"inventory":
			if pressed:
				inventory_open = not inventory_open
				crafting_open = false
		"eat":
			if pressed: eat_food()
		"hotbar_next":
			if pressed: select_hotbar_slot((selected_slot + 1) % HOTBAR_SIZE)
		"hotbar_prev":
			if pressed: select_hotbar_slot((selected_slot + HOTBAR_SIZE - 1) % HOTBAR_SIZE)
		"till":
			if pressed and gameplay_manager != null: gameplay_manager.till_target(_get_target_block())
		"plant":
			if pressed and gameplay_manager != null: gameplay_manager.plant_target(_get_target_block())
		"armor":
			if pressed: toggle_armor()
		"talk":
			if pressed and gameplay_manager != null:
				interaction_message = gameplay_manager.trade_with_villager()

func set_game_mode(value: String) -> void:
	game_mode = value
	stats_changed.emit()
