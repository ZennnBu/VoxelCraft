extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const WorldScript = preload("res://scripts/voxel_world.gd")
const HudScript = preload("res://scripts/game_hud.gd")

var world: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var game_mode := "Survival"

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
	player.game_mode = game_mode
	world.player = player
	hud = HudScript.new()
	add_child(hud)
	hud.set_status("VoxelCraft | Survival | WASD move • Mouse look • LMB break • RMB place • F5 camera")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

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
