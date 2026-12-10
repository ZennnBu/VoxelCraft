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
var recipes := {
	"stone_tool": {"cost": {3: 3, 8: 1}, "output": 22, "amount": 1},
	"resonance_lamp": {"cost": {7: 2, 8: 2}, "output": 23, "amount": 1},
	"travel_rations": {"cost": {9: 2, 4: 1}, "output": 24, "amount": 3}
}

func configure(target_world, target_player, _mode: String) -> void:
	world = target_world
	player = target_player
	rng.seed = int(world.world_seed) + 44091
	for index in range(5):
		_spawn_creature(index >= 3)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.dead:
		return
	spawn_clock += delta
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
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
		else:
			var target: Vector3 = data.get("target", actor.global_position)
			if actor.global_position.distance_to(target) < 1.2:
				target = actor.global_position + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
				data["target"] = target
			direction = (target - actor.global_position).normalized()
		actor.global_position += direction * (2.4 if hostile else 1.0) * delta
		if direction.length() > 0.1:
			actor.look_at(actor.global_position + direction, Vector3.UP)
		if hostile and distance < 1.7:
			var timer := float(data.get("damage_timer", 0.0)) + delta
			if timer >= 1.5:
				player.take_damage(1.0)
				timer = 0.0
			data["damage_timer"] = timer
		creatures[index] = data

func _spawn_creature(hostile: bool) -> void:
	if world == null or player == null or creatures.size() >= MAX_CREATURES:
		return
	var angle := rng.randf_range(0.0, TAU)
	var radius := rng.randf_range(9.0, 18.0)
	var x := floori(player.global_position.x + cos(angle) * radius)
	var z := floori(player.global_position.z + sin(angle) * radius)
	var y := world._terrain_height(x, z) + 1
	if y >= world.WORLD_HEIGHT - 2:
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
	actor.global_position = Vector3(x + 0.5, y, z + 0.5)
	add_child(actor)
	creatures.append({"node": actor, "hostile": hostile, "health": 5, "target": actor.global_position})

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
	data["health"] = int(data.get("health", 5)) - 2
	if int(data["health"]) <= 0:
		var actor: Node3D = data.get("node")
		if actor != null:
			actor.queue_free()
		player.add_item(9 if not bool(data.get("hostile", false)) else 7, 1)
		creatures.remove_at(closest_index)
	else:
		creatures[closest_index] = data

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

func get_recipe_list() -> Array[String]:
	return ["stone_tool", "resonance_lamp", "travel_rations"]
