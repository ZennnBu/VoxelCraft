extends Node3D
class_name VoxelWorldLife

## Lightweight local creature and recipe prototype.
const MAX_CREATURES := 8
var world
var player
var creatures: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var spawn_clock := 0.0
var attack_cooldown := 0.0
var crop_clock := 0.0
var crop_timers: Dictionary = {}
var villagers: Array[Dictionary] = []
var villager_clock := 0.0
var recipes := {
	"stone_tool": {"cost": {3: 3, 8: 1}, "output": 22, "amount": 1},
	"resonance_lamp": {"cost": {7: 2, 8: 2}, "output": 23, "amount": 1},
	"travel_rations": {"cost": {9: 2, 4: 1}, "output": 24, "amount": 3},
	"seed_bundle": {"cost": {9: 1, 8: 1}, "output": 34, "amount": 4},
	"field_armor": {"cost": {3: 5, 8: 3}, "output": 35, "amount": 1},
	"wood_tool": {"cost": {5: 3, 8: 2}, "output": 25, "amount": 1},
	"ember_tool": {"cost": {11: 4, 8: 2}, "output": 26, "amount": 1},
	"resonance_pickaxe": {"cost": {7: 5, 11: 2, 8: 2}, "output": 27, "amount": 1}
}

func configure(target_world, target_player, _mode: String, saved_crop_growth: Array = [], saved_villagers: Array = []) -> void:
	world = target_world
	player = target_player
	rng.seed = int(world.world_seed) + 44091
	for crop_pos in world.edits:
		var crop_id := int(world.edits[crop_pos])
		if crop_id == 41 or crop_id == 42:
			crop_timers[crop_pos] = 0.0
	for row in saved_crop_growth:
		if not (row is Dictionary):
			continue
		var saved_pos := Vector3i(int(row.get("x", 0)), int(row.get("y", -1)), int(row.get("z", 0)))
		var saved_progress := float(row.get("progress", 0.0))
		if saved_pos.y < 0 or saved_pos.y >= world.WORLD_HEIGHT or not world._is_inside_world(saved_pos.x, saved_pos.z):
			continue
		if world.get_block(saved_pos) in [41, 42] and is_finite(saved_progress):
			crop_timers[saved_pos] = clampf(saved_progress, 0.0, 2.99)
	for index in range(5):
		_spawn_creature(index >= 3)
	for row in saved_villagers:
		if row is Dictionary:
			_spawn_villager(row)
	for attempt in range(4):
		if villagers.size() >= 2:
			break
		_spawn_villager()

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.dead:
		return
	spawn_clock += delta
	crop_clock += delta
	if crop_clock >= 12.0:
		crop_clock = 0.0
		_grow_crops()
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	villager_clock += delta
	if villager_clock >= 45.0 and villagers.size() < 4:
		villager_clock = 0.0
		_spawn_villager()
	if spawn_clock >= 18.0 and creatures.size() < MAX_CREATURES:
		spawn_clock = 0.0
		_spawn_creature(rng.randf() < 0.35)
	for index in range(creatures.size() - 1, -1, -1):
		var data: Dictionary = creatures[index]
		var actor: Node3D = data.get("node")
		if actor == null or not is_instance_valid(actor):
			creatures.remove_at(index)
			continue
		var hostile := bool(data.get("hostile", false))
		var distance := actor.global_position.distance_to(player.global_position)
		var direction := Vector3.ZERO
		if hostile and distance < 15.0:
			direction = (player.global_position - actor.global_position).normalized()
		elif not hostile and float(data.get("flee_timer", 0.0)) > 0.0:
			data["flee_timer"] = maxf(0.0, float(data["flee_timer"]) - delta)
			direction = (actor.global_position - player.global_position).normalized()
		else:
			var target: Vector3 = data.get("target", actor.global_position)
			if actor.global_position.distance_to(target) < 1.2:
				target = actor.global_position + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
				data["target"] = target
			direction = (target - actor.global_position).normalized()
		if direction.length() > 0.1:
			var creature_speed := 2.8 if hostile else (2.2 if float(data.get("flee_timer", 0.0)) > 0.0 else 1.0)
			_walk_actor(actor, direction, creature_speed, delta)
		if hostile and distance < 1.7:
			var timer := float(data.get("damage_timer", 0.0)) + delta
			if timer >= 1.5:
				player.take_damage(1.0)
				timer = 0.0
			data["damage_timer"] = timer
		creatures[index] = data
	for index in range(villagers.size() - 1, -1, -1):
		var villager: Dictionary = villagers[index]
		var actor: Node3D = villager.get("node")
		if actor == null or not is_instance_valid(actor):
			villagers.remove_at(index)
			continue
		var target: Vector3 = villager.get("target", actor.global_position)
		if actor.global_position.distance_to(target) < 1.0:
			target = actor.global_position + Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(-3.0, 3.0))
			villager["target"] = target
		var direction := target - actor.global_position
		direction.y = 0.0
		if direction.length() > 0.1:
			_walk_actor(actor, direction, 0.65, delta)
		villager["trade_cooldown"] = maxf(0.0, float(villager.get("trade_cooldown", 0.0)) - delta)
		villagers[index] = villager

func _walk_actor(actor: Node3D, direction: Vector3, speed: float, delta: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.001:
		return
	flat = flat.normalized()
	var move_distance := speed * delta
	var candidates := [flat, flat.rotated(Vector3.UP, PI / 4.0), flat.rotated(Vector3.UP, -PI / 4.0)]
	for candidate in candidates:
		var next_position: Vector3 = actor.global_position + candidate * move_distance
		var x := floori(next_position.x)
		var z := floori(next_position.z)
		var ground: int = world._terrain_height(x, z)
		if ground <= 12 or ground >= world.WORLD_HEIGHT - 2:
			continue
		if world.get_block(Vector3i(x, ground, z)) == 18:
			continue
		if world.get_block(Vector3i(x, ground + 1, z)) != 0 or world.get_block(Vector3i(x, ground + 2, z)) != 0:
			continue
		next_position.y = move_toward(next_position.y, float(ground + 1), 8.0 * delta)
		actor.global_position = next_position
		actor.look_at(actor.global_position + candidate, Vector3.UP)
		return

func trade_with_villager() -> String:
	if player == null:
		return "No player available."
	var nearest_index := -1
	var nearest_distance := 4.5
	for index in range(villagers.size()):
		var actor: Node3D = villagers[index].get("node")
		if actor == null or not is_instance_valid(actor):
			continue
		var distance := actor.global_position.distance_to(player.global_position)
		if distance < nearest_distance:
			nearest_index = index
			nearest_distance = distance
	if nearest_index < 0:
		return "No villager nearby. Get closer."
	var villager: Dictionary = villagers[nearest_index]
	var cooldown := float(villager.get("trade_cooldown", 0.0))
	if cooldown > 0.0:
		return "This villager needs a rest: %d sec." % ceili(cooldown)
	var role := str(villager.get("role", "Farmer"))
	var cost_id := 34
	var cost_amount := 2
	var reward_id := 9
	var reward_amount := 4
	match role:
		"Miner":
			cost_id = 3
			cost_amount = 4
			reward_id = 8
			reward_amount = 2
		"Herbalist":
			cost_id = 9
			cost_amount = 2
			reward_id = 34
			reward_amount = 3
	if not player.has_item(cost_id, cost_amount):
		return "%s trade needs %d of item %d." % [role, cost_amount, cost_id]
	if not player.remove_item(cost_id, cost_amount):
		return "Trade could not be completed."
	player.add_item(reward_id, reward_amount)
	villager["trade_cooldown"] = 30.0
	villagers[nearest_index] = villager
	return "%s trade complete: received %d of item %d." % [role, reward_amount, reward_id]

func _spawn_villager(saved_row: Dictionary = {}) -> void:
	if world == null or player == null or villagers.size() >= 4:
		return
	var x: int
	var z: int
	var role: String
	var saved_cooldown := 0.0
	if not saved_row.is_empty():
		x = int(saved_row.get("x", 0))
		z = int(saved_row.get("z", 0))
		role = str(saved_row.get("role", "Farmer"))
		saved_cooldown = clampf(float(saved_row.get("trade_cooldown", 0.0)), 0.0, 30.0)
		if role not in ["Farmer", "Miner", "Herbalist"] or not world._is_inside_world(x, z):
			return
	else:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(12.0, 24.0)
		x = floori(player.global_position.x + cos(angle) * radius)
		z = floori(player.global_position.z + sin(angle) * radius)
		if world._biome_at(x, z) not in ["Plains", "Forest"]:
			return
		var roles := ["Farmer", "Miner", "Herbalist"]
		role = roles[rng.randi_range(0, roles.size() - 1)]
	var ground: int = world._terrain_height(x, z)
	var y: int = ground + 1
	if ground <= 12 or world.get_block(Vector3i(x, ground, z)) == 18 or world.get_block(Vector3i(x, ground + 1, z)) != 0 or world.get_block(Vector3i(x, ground + 2, z)) != 0:
		return
	var actor := Node3D.new()
	actor.name = "Wayfarer" + role
	var nameplate := Label3D.new()
	nameplate.text = role
	nameplate.position.y = 2.25
	nameplate.font_size = 30
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.modulate = Color(0.75, 1.0, 0.82)
	actor.add_child(nameplate)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.38
	mesh.height = 1.55
	body.mesh = mesh
	body.position.y = 0.78
	var material := StandardMaterial3D.new()
	match role:
		"Miner":
			material.albedo_color = Color(0.48, 0.52, 0.62)
		"Herbalist":
			material.albedo_color = Color(0.42, 0.68, 0.46)
		_:
			material.albedo_color = Color(0.78, 0.62, 0.38)
	body.material_override = material
	actor.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.25
	head_mesh.height = 0.5
	head.mesh = head_mesh
	head.position.y = 1.65
	var head_material := StandardMaterial3D.new()
	head_material.albedo_color = Color(0.88, 0.68, 0.52)
	head.material_override = head_material
	actor.add_child(head)
	actor.global_position = Vector3(x + 0.5, y, z + 0.5)
	add_child(actor)
	villagers.append({"node": actor, "target": actor.global_position, "role": role, "trade_cooldown": saved_cooldown})

func get_villager_save_data() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for villager in villagers:
		var actor: Node3D = villager.get("node")
		if actor == null or not is_instance_valid(actor):
			continue
		var position := actor.global_position
		rows.append({"x": floori(position.x), "z": floori(position.z), "role": str(villager.get("role", "Farmer")), "trade_cooldown": clampf(float(villager.get("trade_cooldown", 0.0)), 0.0, 30.0)})
	return rows

func _spawn_creature(hostile: bool) -> void:
	if world == null or player == null or creatures.size() >= MAX_CREATURES:
		return
	var angle := rng.randf_range(0.0, TAU)
	var radius := rng.randf_range(9.0, 18.0)
	var x := floori(player.global_position.x + cos(angle) * radius)
	var z := floori(player.global_position.z + sin(angle) * radius)
	var ground: int = world._terrain_height(x, z)
	var y: int = ground + 1
	if y >= world.WORLD_HEIGHT - 2 or ground <= 12 or world.get_block(Vector3i(x, ground, z)) == 18:
		return
	var actor := Node3D.new()
	actor.name = "AshStalker" if hostile else "MossGrazer"
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.42 if hostile else 0.5
	mesh.height = 1.35 if hostile else 1.0
	body.mesh = mesh
	body.position.y = mesh.height * 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.22, 0.12, 0.28) if hostile else Color(0.48, 0.68, 0.30)
	body.material_override = material
	actor.add_child(body)
	var health_label := Label3D.new()
	health_label.name = "HealthLabel"
	health_label.text = "♥ 5/5"
	health_label.position.y = mesh.height + 0.35
	health_label.font_size = 24
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_label.modulate = Color(1.0, 0.42, 0.42) if hostile else Color(0.72, 1.0, 0.72)
	actor.add_child(health_label)
	actor.global_position = Vector3(x + 0.5, y, z + 0.5)
	add_child(actor)
	creatures.append({"node": actor, "hostile": hostile, "health": 5, "max_health": 5, "target": actor.global_position})

func player_attack() -> void:
	if attack_cooldown > 0.0 or player == null:
		return
	attack_cooldown = 0.45
	var closest_index := -1
	var closest_distance := 4.0
	for index in range(creatures.size()):
		var actor: Node3D = creatures[index].get("node")
		if actor == null or not is_instance_valid(actor):
			continue
		var distance := actor.global_position.distance_to(player.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest_index = index
	if closest_index < 0:
		return
	var data: Dictionary = creatures[closest_index]
	var actor: Node3D = data.get("node")
	data["health"] = int(data.get("health", 5)) - 2
	if actor != null and is_instance_valid(actor):
		var health_label := actor.get_node_or_null("HealthLabel") as Label3D
		if health_label != null:
			health_label.text = "♥ %d/%d" % [maxi(0, int(data["health"])), int(data.get("max_health", 5))]
			var knockback: Vector3 = actor.global_position - player.global_position
			knockback.y = 0.0
			if knockback.length_squared() > 0.001:
				actor.global_position += knockback.normalized() * 0.9
	if int(data["health"]) <= 0:
		if actor != null:
			actor.queue_free()
		var hostile := bool(data.get("hostile", false))
		player.add_item(9 if not hostile else 7, 1)
		player.interaction_message = "Moss Grazer defeated: +1 ration." if not hostile else "Ash Stalker defeated: +1 Resonance Shard."
		creatures.remove_at(closest_index)
	else:
		if not bool(data.get("hostile", false)):
			data["flee_timer"] = 5.0
		creatures[closest_index] = data
		player.interaction_message = "Creature hit! %d/%d HP" % [int(data["health"]), int(data.get("max_health", 5))]

func craft_recipe(player_ref, recipe_id: String) -> bool:
	if not recipes.has(recipe_id):
		return false
	var recipe: Dictionary = recipes[recipe_id]
	var costs: Dictionary = recipe["cost"]
	for item_id in costs:
		if not player_ref.has_item(int(item_id), int(costs[item_id])):
			return false
	for item_id in costs:
		player_ref.remove_item(int(item_id), int(costs[item_id]))
	player_ref.add_item(int(recipe["output"]), int(recipe["amount"]))
	return true


func till_target(pos: Vector3i) -> bool:
	if world == null or world.get_block(pos) not in [1, 16]:
		return false
	world.set_block(pos, 40)
	return true

func plant_target(pos: Vector3i) -> bool:
	if world == null or not player.has_item(34, 1):
		return false
	var soil := pos
	if world.get_block(soil) != 40 or world.get_block(soil + Vector3i.UP) != 0:
		return false
	if not player.remove_item(34, 1):
		return false
	var crop_pos := soil + Vector3i.UP
	world.set_block(crop_pos, 41)
	crop_timers[crop_pos] = 0.0
	return true

func get_crop_save_data() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for pos in crop_timers:
		var stage := int(world.get_block(pos)) if world != null else 0
		if stage == 41 or stage == 42:
			rows.append({"x": pos.x, "y": pos.y, "z": pos.z, "progress": float(crop_timers[pos])})
	return rows

func _grow_crops() -> void:
	if world == null:
		return
	for pos in crop_timers.keys():
		var stage := int(world.get_block(pos))
		if stage < 41 or stage >= 43:
			crop_timers.erase(pos)
			continue
		var hydrated := false
		for offset in [Vector3i(1,0,0), Vector3i(-1,0,0), Vector3i(0,0,1), Vector3i(0,0,-1), Vector3i(0,-1,0)]:
			if world.get_block(pos + offset) == 18:
				hydrated = true
				break
		var timer := float(crop_timers[pos]) + (2.0 if hydrated else 1.0)
		if timer >= 3.0:
			world.set_block(pos, stage + 1)
			timer = 0.0
		crop_timers[pos] = timer

func harvest_target(pos: Vector3i) -> bool:
	if world == null or world.get_block(pos) != 43:
		return false
	world.set_block(pos, 0)
	var food_yield := 2
	if rng.randf() < 0.35:
		food_yield += 1
	player.add_item(9, food_yield)
	player.add_item(34, 1)
	player.interaction_message = "Harvested crop: %d food + 1 seed." % food_yield
	crop_timers.erase(pos)
	return true

func get_recipe_list() -> Array[String]:
	return ["stone_tool", "resonance_lamp", "travel_rations", "seed_bundle", "field_armor", "wood_tool", "ember_tool", "resonance_pickaxe"]
