extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const WorldScript = preload("res://scripts/voxel_world.gd")
const HudScript = preload("res://scripts/game_hud.gd")

var world: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var game_mode := "Survival"
var hardcore_locked := false

func _ready() -> void:
	_setup_environment()
	world = WorldScript.new()
	world.name = "VoxelWorld"
	add_child(world)
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(8, 30, 8)
	player.voxel_world = world
	player.set_game_mode(game_mode)
	world.player = player
	var saved: Dictionary = world.load_world()
	if not saved.is_empty():
		game_mode = str(saved.get("game_mode", "Survival"))
		hardcore_locked = bool(saved.get("hardcore_locked", false))
		var saved_position: Array = saved.get("player_position", [8.0, 30.0, 8.0])
		if saved_position.size() == 3:
			player.global_position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
	player.set_game_mode(game_mode)
	player.dead = hardcore_locked
	hud = HudScript.new()
	add_child(hud)
	hud.set_player(player)
	_update_hud("World loaded • F1 Survival • F2 Creative • F3 Hardcore • F5 camera • F6 save")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_delta: float) -> void:
	if player != null and game_mode == "Hardcore" and not hardcore_locked and player.global_position.y < -20.0:
		hardcore_locked = true
		player.dead = true
		_save_world()
		_update_hud("HARDCORE WORLD LOCKED — This world is complete.")

func _setup_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.32, 0.62)
	sky_material.sky_horizon_color = Color(0.65, 0.78, 0.9)
	sky_material.ground_bottom_color = Color(0.12, 0.13, 0.14)
	sky_material.ground_horizon_color = Color(0.55, 0.62, 0.66)
	environment.sky.sky_material = sky_material
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.68, 0.78)
	environment.ambient_light_energy = 0.65
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("save_world"):
		_save_world()
	if event.is_action_pressed("mode_survival"):
		_set_mode("Survival")
	if event.is_action_pressed("mode_creative"):
		_set_mode("Creative")
	if event.is_action_pressed("mode_hardcore"):
		if not hardcore_locked:
			_set_mode("Hardcore")

func _set_mode(value: String) -> void:
	if hardcore_locked:
		return
	game_mode = value
	player.set_game_mode(value)
	_update_hud("Mode: " + value + " • F6 save • F5 camera")

func _save_world() -> void:
	if world.save_world(player.global_position, game_mode, hardcore_locked):
		_update_hud("World saved • Mode: " + game_mode)
	else:
		_update_hud("Save failed • Check device storage")

func _update_hud(message: String) -> void:
	if hud != null:
		hud.set_status(message)
