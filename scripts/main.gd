extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const WorldScript = preload("res://scripts/voxel_world.gd")
const HudScript = preload("res://scripts/game_hud.gd")
const ModManagerScript = preload("res://scripts/mod_manager.gd")
const ResourcePackManagerScript = preload("res://scripts/resource_pack_manager.gd")
const ShaderPackManagerScript = preload("res://scripts/shader_pack_manager.gd")
const NetworkManagerScript = preload("res://scripts/network_manager.gd")
const SupabaseAuthScript = preload("res://scripts/supabase_auth.gd")
const WorldLifeScript = preload("res://scripts/world_life.gd")

var world
var player
var hud
var mod_manager
var resource_pack_manager
var shader_pack_manager
var network_manager
var supabase_auth
var world_life
var account_status_label: Label
var game_mode := "Survival"
var hardcore_locked := false
var world_started := false
var selected_dimension := "Overworld"
var menu_layer: CanvasLayer
var active_environment: Environment
var atmosphere
var multiplayer_chat_layer: CanvasLayer
var multiplayer_chat_log: RichTextLabel
var multiplayer_chat_input: LineEdit

func _ready() -> void:
	mod_manager = ModManagerScript.new()
	mod_manager.scan()
	resource_pack_manager = ResourcePackManagerScript.new()
	resource_pack_manager.scan()
	shader_pack_manager = ShaderPackManagerScript.new()
	shader_pack_manager.scan()
	network_manager = NetworkManagerScript.new()
	network_manager.name = "NetworkManager"
	add_child(network_manager)
	network_manager.status_changed.connect(_update_hud)
	network_manager.chat_received.connect(_on_multiplayer_chat_received)
	supabase_auth = SupabaseAuthScript.new()
	supabase_auth.name = "SupabaseAuth"
	add_child(supabase_auth)
	supabase_auth.auth_result.connect(_on_account_auth_result)
	supabase_auth.cloud_save_result.connect(_on_cloud_save_result)
	supabase_auth.cloud_save_received.connect(_on_cloud_save_received)
	_setup_environment()
	_create_world_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(_delta: float) -> void:
	if not world_started or player == null:
		return
	if hud != null and atmosphere != null:
		hud.set_world_status(atmosphere.get_status())
	if player.dead and game_mode == "Hardcore" and not hardcore_locked:
		hardcore_locked = true
		_save_world()
		_update_hud("HARDCORE WORLD LOST — This world is locked.")

func _setup_environment() -> void:
	var environment := Environment.new()
	active_environment = environment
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
	var atmosphere_script = load("res://scripts/world_atmosphere.gd")
	atmosphere = atmosphere_script.new()
	atmosphere.name = "WorldAtmosphere"
	atmosphere.configure(environment, sun)
	add_child(atmosphere)

func _apply_dimension_environment() -> void:
	if active_environment == null or active_environment.sky == null:
		return
	var sky_material := active_environment.sky.sky_material as ProceduralSkyMaterial
	if sky_material == null:
		return
	match selected_dimension:
		"Hell":
			sky_material.sky_top_color = Color(0.20, 0.035, 0.045)
			sky_material.sky_horizon_color = Color(0.72, 0.16, 0.07)
			active_environment.ambient_light_color = Color(0.72, 0.22, 0.13)
		"Skyreach":
			sky_material.sky_top_color = Color(0.24, 0.42, 0.72)
			sky_material.sky_horizon_color = Color(0.78, 0.84, 0.98)
			active_environment.ambient_light_color = Color(0.72, 0.78, 0.95)
		"Deepwild":
			sky_material.sky_top_color = Color(0.018, 0.035, 0.055)
			sky_material.sky_horizon_color = Color(0.08, 0.18, 0.20)
			active_environment.ambient_light_color = Color(0.16, 0.28, 0.30)
		_:
			sky_material.sky_top_color = Color(0.12, 0.32, 0.62)
			sky_material.sky_horizon_color = Color(0.65, 0.78, 0.9)
			active_environment.ambient_light_color = Color(0.62, 0.68, 0.78)

func _create_world_menu() -> void:
	menu_layer = CanvasLayer.new()
	add_child(menu_layer)
	var background := ColorRect.new()
	background.color = Color(0.035, 0.045, 0.075, 0.96)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 560)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "VOXELCRAFT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Create a new world"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	var name_label := Label.new()
	name_label.text = "World name"
	box.add_child(name_label)
	var world_name := LineEdit.new()
	world_name.name = "WorldName"
	world_name.text = "My Voxel World"
	box.add_child(world_name)
	var seed_label := Label.new()
	seed_label.text = "World seed (blank = random)"
	box.add_child(seed_label)
	var seed_input := LineEdit.new()
	seed_input.name = "WorldSeed"
	seed_input.placeholder_text = "Enter seed"
	box.add_child(seed_input)
	var dimension_label := Label.new()
	dimension_label.text = "Starting dimension"
	box.add_child(dimension_label)
	var dimension_picker := OptionButton.new()
	dimension_picker.name = "DimensionPicker"
	dimension_picker.add_item("Overworld")
	dimension_picker.add_item("Hell")
	dimension_picker.add_item("Skyreach")
	dimension_picker.add_item("Deepwild")
	box.add_child(dimension_picker)
	var mode_label := Label.new()
	mode_label.text = "Game mode"
	box.add_child(mode_label)
	var mode_picker := OptionButton.new()
	mode_picker.name = "ModePicker"
	mode_picker.add_item("Survival")
	mode_picker.add_item("Creative")
	mode_picker.add_item("Hardcore")
	box.add_child(mode_picker)
	var create_button := Button.new()
	create_button.text = "CREATE WORLD"
	create_button.custom_minimum_size.y = 48
	create_button.pressed.connect(func():
		var seed_text := seed_input.text.strip_edges()
		var seed_value := int(seed_text) if not seed_text.is_empty() else int(Time.get_unix_time_from_system())
		selected_dimension = dimension_picker.get_item_text(dimension_picker.selected)
		game_mode = mode_picker.get_item_text(mode_picker.selected)
		_start_world(false, seed_value, world_name.text.strip_edges())
	)
	box.add_child(create_button)
	var load_button := Button.new()
	load_button.text = "LOAD SAVED WORLD"
	load_button.pressed.connect(func(): _start_world(true, 0, ""))
	box.add_child(load_button)
	var packs_button := Button.new()
	packs_button.text = "MODS & PACKS"
	packs_button.pressed.connect(_show_extensions_dialog)
	box.add_child(packs_button)
	var account_button := Button.new()
	account_button.text = "ACCOUNT / LOGIN"
	account_button.pressed.connect(_show_account_dialog)
	box.add_child(account_button)
	var multiplayer_button := Button.new()
	multiplayer_button.text = "MULTIPLAYER"
	multiplayer_button.pressed.connect(_show_multiplayer_dialog)
	box.add_child(multiplayer_button)
	var settings_button := Button.new()
	settings_button.text = "SETTINGS"
	settings_button.pressed.connect(_show_settings_dialog)
	box.add_child(settings_button)

func _apply_graphics_preset(index: int) -> void:
	var preset := clampi(index, 0, 2)
	Engine.max_fps = [45, 60, 90][preset]
	if world != null:
		world.set_performance_preset(preset)

func _show_settings_dialog() -> void:
	var window := Window.new()
	window.title = "VOXELCRAFT SETTINGS"
	window.size = Vector2i(420, 330)
	window.transient = true
	add_child(window)
	window.close_requested.connect(window.queue_free)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 12)
	window.add_child(box)
	var heading := Label.new()
	heading.text = "Graphics preset"
	box.add_child(heading)
	var quality := OptionButton.new()
	quality.add_item("Performance — mobile friendly")
	quality.add_item("Balanced")
	quality.add_item("Visual quality")
	var config := ConfigFile.new()
	config.load("user://voxelcraft_settings.cfg")
	var saved_quality := clampi(int(config.get_value("graphics", "quality", 0)), 0, 2)
	quality.select(saved_quality)
	_apply_graphics_preset(saved_quality)
	quality.item_selected.connect(func(index: int):
		config.set_value("graphics", "quality", index)
		config.save("user://voxelcraft_settings.cfg")
		_apply_graphics_preset(index)
	)
	box.add_child(quality)
	var sensitivity_label := Label.new()
	sensitivity_label.text = "Look sensitivity"
	box.add_child(sensitivity_label)
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.001
	sensitivity.max_value = 0.006
	sensitivity.step = 0.0005
	sensitivity.value = player.look_sensitivity if player != null else float(config.get_value("controls", "look_sensitivity", 0.0025))
	sensitivity.value_changed.connect(func(value: float):
		if player != null:
			player.look_sensitivity = value
		config.set_value("controls", "look_sensitivity", value)
		config.save("user://voxelcraft_settings.cfg")
	)
	box.add_child(sensitivity)
	var note := Label.new()
	note.text = "Audio controls, key remapping and export profiles need platform testing."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	window.popup_centered()

func _show_extensions_dialog() -> void:
	var window := Window.new()
	window.title = "VOXELCRAFT MODS & PACKS"
	window.size = Vector2i(520, 620)
	window.min_size = Vector2i(380, 420)
	window.transient = true
	window.exclusive = true
	add_child(window)
	window.close_requested.connect(window.queue_free)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var heading := Label.new()
	heading.text = "RESOURCE PACKS"
	heading.add_theme_font_size_override("font_size", 22)
	box.add_child(heading)
	for pack in resource_pack_manager.get_pack_list():
		var pack_id := str(pack.get("id", ""))
		var toggle := CheckBox.new()
		toggle.text = "%s  v%s" % [str(pack.get("name", pack_id)), str(pack.get("version", "1.0.0"))]
		toggle.button_pressed = resource_pack_manager.active_pack_ids.has(pack_id)
		toggle.toggled.connect(func(enabled: bool):
			resource_pack_manager.set_enabled(pack_id, enabled)
			if world != null:
				world.refresh_rendering()
		)
		box.add_child(toggle)
	var shader_heading := Label.new()
	shader_heading.text = "WORLD SHADER"
	shader_heading.add_theme_font_size_override("font_size", 22)
	box.add_child(shader_heading)
	var shader_picker := OptionButton.new()
	var shader_ids: Array = shader_pack_manager.get_shader_ids()
	for shader_id in shader_ids:
		shader_picker.add_item(str(shader_id))
		if str(shader_id) == shader_pack_manager.active_shader_id:
			shader_picker.select(shader_picker.item_count - 1)
	shader_picker.item_selected.connect(func(index: int):
		var chosen := shader_picker.get_item_text(index)
		if shader_pack_manager.set_active_shader(chosen) and world != null:
			world.refresh_rendering()
	)
	box.add_child(shader_picker)
	var mod_heading := Label.new()
	mod_heading.text = "LOADED MODS"
	mod_heading.add_theme_font_size_override("font_size", 22)
	box.add_child(mod_heading)
	for mod in mod_manager.get_mod_list():
		var mod_label := Label.new()
		mod_label.text = "%s  v%s\n%s" % [str(mod.get("name", mod.get("id", ""))), str(mod.get("version", "")), str(mod.get("description", ""))]
		mod_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(mod_label)
	if mod_manager.get_mod_list().is_empty():
		var empty_mods := Label.new()
		empty_mods.text = "No mods installed. Add JSON mods to user://mods."
		box.add_child(empty_mods)
	var note := Label.new()
	note.text = "Custom block textures/models and full gameplay mod hooks are still in development. Shader compatibility depends on your device."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	window.popup_centered()

func _show_account_dialog() -> void:
	var window := Window.new()
	window.title = "VOXELCRAFT ACCOUNT"
	window.size = Vector2i(460, 430)
	window.min_size = Vector2i(340, 360)
	window.transient = true
	window.exclusive = true
	add_child(window)
	window.close_requested.connect(window.queue_free)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var heading := Label.new()
	heading.text = "Create or access your VoxelCraft account"
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(heading)
	var email_input := LineEdit.new()
	email_input.placeholder_text = "Email address"
	email_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	box.add_child(email_input)
	var password_input := LineEdit.new()
	password_input.placeholder_text = "Password (minimum 8 characters)"
	password_input.secret = true
	box.add_child(password_input)
	account_status_label = Label.new()
	account_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	account_status_label.text = "Not logged in." if not supabase_auth.is_logged_in() else "Logged in: " + supabase_auth.current_email + "\nPlayer ID: " + supabase_auth.current_user_id
	box.add_child(account_status_label)
	var register_button := Button.new()
	register_button.text = "CREATE ACCOUNT"
	register_button.pressed.connect(func():
		supabase_auth.sign_up(email_input.text, password_input.text)
	)
	box.add_child(register_button)
	var login_button := Button.new()
	login_button.text = "LOGIN"
	login_button.pressed.connect(func():
		supabase_auth.sign_in(email_input.text, password_input.text)
	)
	box.add_child(login_button)
	var logout_button := Button.new()
	logout_button.text = "LOGOUT"
	logout_button.pressed.connect(func(): supabase_auth.sign_out())
	box.add_child(logout_button)
	var cloud_upload_button := Button.new()
	cloud_upload_button.text = "UPLOAD CURRENT WORLD TO CLOUD"
	cloud_upload_button.pressed.connect(func():
		if world == null or player == null or not world_started:
			account_status_label.text = "Pehle world open karo, phir cloud par upload karo."
			return
		if not _save_world():
			account_status_label.text = "Local save fail hua. Cloud upload cancel kar diya."
			return
		supabase_auth.upload_cloud_save()
	)
	box.add_child(cloud_upload_button)
	var cloud_download_button := Button.new()
	cloud_download_button.text = "DOWNLOAD CLOUD WORLD"
	cloud_download_button.pressed.connect(func(): supabase_auth.download_cloud_save())
	box.add_child(cloud_download_button)
	var note := Label.new()
	note.text = "Email/password + remembered login are supported. Cloud save database setup is complete. Downloading a cloud save replaces the local default world save; load it from the main menu. Google/Facebook login is skipped for now."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	window.popup_centered()

func _on_cloud_save_result(success: bool, message: String) -> void:
	_update_hud(message)
	if account_status_label != null and is_instance_valid(account_status_label):
		account_status_label.text = message

func _on_cloud_save_received(success: bool, message: String, _save_data: Dictionary) -> void:
	_update_hud(message)
	if account_status_label != null and is_instance_valid(account_status_label):
		account_status_label.text = message

func _on_account_auth_result(success: bool, message: String, user_id: String, email: String) -> void:
	if account_status_label == null or not is_instance_valid(account_status_label):
		return
	account_status_label.text = message
	if success and not user_id.is_empty():
		account_status_label.text += "\nPlayer ID: " + user_id + "\nEmail: " + email

func _show_multiplayer_dialog() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "VOXELCRAFT MULTIPLAYER"
	dialog.dialog_text = "Host a LAN/online session or join a friend's server. Default port: 24567. For internet play, the host may need router port forwarding or a VPN/LAN tunnel."
	add_child(dialog)
	var panel := VBoxContainer.new()
	var name_input := LineEdit.new()
	name_input.placeholder_text = "Your player name (max 16 characters)"
	name_input.text = network_manager.display_name
	panel.add_child(name_input)
	var address := LineEdit.new()
	address.placeholder_text = "Server IP / hostname"
	address.text = "127.0.0.1"
	panel.add_child(address)
	var port_input := SpinBox.new()
	port_input.min_value = 1024
	port_input.max_value = 65535
	port_input.value = 24567
	port_input.step = 1
	panel.add_child(port_input)
	var host_button := Button.new()
	host_button.text = "HOST GAME"
	host_button.pressed.connect(func():
		network_manager.set_display_name(name_input.text)
		var result: Error = network_manager.host_game(int(port_input.value))
		_update_hud("Hosting failed" if result != OK else "Multiplayer host started • Port %d" % int(port_input.value))
		dialog.queue_free()
	)
	panel.add_child(host_button)
	var join_button := Button.new()
	join_button.text = "JOIN GAME"
	join_button.pressed.connect(func():
		network_manager.set_display_name(name_input.text)
		var result: Error = network_manager.join_game(address.text, int(port_input.value))
		_update_hud("Could not start connection" if result != OK else "Connecting to %s..." % address.text)
		dialog.queue_free()
	)
	panel.add_child(join_button)
	var disconnect_button := Button.new()
	disconnect_button.text = "DISCONNECT"
	disconnect_button.pressed.connect(func():
		network_manager.disconnect_from_game()
		dialog.queue_free()
	)
	panel.add_child(disconnect_button)
	dialog.add_child(panel)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(440, 360))

func _start_world(load_existing: bool, seed_value: int, world_name: String) -> void:
	if world_started:
		return
	world = WorldScript.new()
	world.name = "VoxelWorld"
	var graphics_config := ConfigFile.new()
	graphics_config.load("user://voxelcraft_settings.cfg")
	world.set_performance_preset(int(graphics_config.get_value("graphics", "quality", 0)))
	world.set_extension_managers(resource_pack_manager, shader_pack_manager)
	world.network_manager = network_manager
	add_child(world)
	var saved: Dictionary = {}
	if load_existing:
		saved = world.load_world()
		if saved.is_empty():
			world.queue_free()
			world = null
			return
		game_mode = str(saved.get("game_mode", "Survival"))
		selected_dimension = str(saved.get("dimension", "Overworld"))
		hardcore_locked = bool(saved.get("hardcore_locked", false))
	else:
		world.set_seed(seed_value)
		world.set_dimension(selected_dimension)
		world.world_name = world_name if not world_name.is_empty() else "My Voxel World"
	_apply_dimension_environment()
	if atmosphere != null:
		atmosphere.set_dimension(selected_dimension)
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = world.get_spawn_position()
	if load_existing:
		var saved_position: Array = saved.get("player_position", [8.0, 30.0, 8.0])
		if saved_position.size() == 3:
			player.global_position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
	player.voxel_world = world
	player.set_game_mode(game_mode)
	network_manager.set_local_player(player)
	if load_existing:
		player.health = float(saved.get("player_health", 20.0))
		player.hunger = float(saved.get("player_hunger", 20.0))
		player.resonance_shards = int(saved.get("resonance_shards", 0))
		player.tool_durability = clampi(int(saved.get("tool_durability", 100)), 0, player.tool_max_durability)
		var saved_tool_durability: Dictionary = saved.get("tool_durability_by_id", {})
		for tool_id in player.tool_durability_by_id.keys():
			player.tool_durability_by_id[tool_id] = clampi(int(saved_tool_durability.get(str(tool_id), saved_tool_durability.get(tool_id, player.tool_durability_by_id[tool_id]))), 0, int({22: 100, 25: 80, 26: 160, 27: 240}[tool_id]))
		player.armor_durability = clampi(int(saved.get("armor_durability", 120)), 0, player.armor_max_durability)
		player.has_bed_spawn = bool(saved.get("has_bed_spawn", false))
		var bed_spawn: Array = saved.get("bed_spawn_position", [])
		if bed_spawn.size() == 3:
			player.bed_spawn_position = Vector3(float(bed_spawn[0]), float(bed_spawn[1]), float(bed_spawn[2]))
		var saved_counts: Array = saved.get("inventory_counts", [])
		for i in range(mini(saved_counts.size(), player.inventory_counts.size())):
			player.inventory_counts[i] = int(saved_counts[i])
		player.select_hotbar_slot(int(saved.get("selected_slot", 0)))
	player.dead = hardcore_locked
	world.player = player
	world_life = WorldLifeScript.new()
	world_life.name = "WorldLife"
	add_child(world_life)
	world_life.configure(world, player, game_mode, saved.get("crop_growth", []), saved.get("villagers", []))
	player.gameplay_manager = world_life
	hud = HudScript.new()
	add_child(hud)
	hud.set_player(player)
	world_started = true
	menu_layer.queue_free()
	_update_hud("Dimension: %s • F1 Survival • F2 Creative • F3 Hardcore • F5 camera • F6 save • E inventory • C craft • G attack" % selected_dimension)
	_create_multiplayer_chat()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _create_multiplayer_chat() -> void:
	if multiplayer_chat_layer != null:
		return
	multiplayer_chat_layer = CanvasLayer.new()
	multiplayer_chat_layer.layer = 8
	add_child(multiplayer_chat_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 380)
	panel.custom_minimum_size = Vector2(340, 210)
	multiplayer_chat_layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var heading := Label.new()
	heading.text = "MULTIPLAYER CHAT"
	box.add_child(heading)
	multiplayer_chat_log = RichTextLabel.new()
	multiplayer_chat_log.custom_minimum_size = Vector2(320, 145)
	multiplayer_chat_log.scroll_following = true
	multiplayer_chat_log.bbcode_enabled = false
	box.add_child(multiplayer_chat_log)
	multiplayer_chat_input = LineEdit.new()
	multiplayer_chat_input.placeholder_text = "Press Enter to chat..."
	multiplayer_chat_input.text_submitted.connect(_send_multiplayer_chat)
	box.add_child(multiplayer_chat_input)
	panel.visible = network_manager.connected

func _send_multiplayer_chat(message: String) -> void:
	if network_manager != null:
		network_manager.send_chat(message)
	if multiplayer_chat_input != null:
		multiplayer_chat_input.clear()
		multiplayer_chat_input.release_focus()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_multiplayer_chat_received(sender_name: String, message: String) -> void:
	if multiplayer_chat_log == null:
		return
	multiplayer_chat_log.append_text("[%s] %s\n" % [sender_name, message])

func _unhandled_input(event: InputEvent) -> void:
	if not world_started:
		return
	if multiplayer_chat_layer != null:
		var chat_panel := multiplayer_chat_layer.get_child(0) as PanelContainer
		chat_panel.visible = network_manager.connected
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
	if hardcore_locked or player.dead:
		return
	game_mode = value
	player.set_game_mode(value)
	_update_hud("Mode: " + value + " • F6 save • F5 camera")

func _save_world() -> bool:
	if world == null or player == null:
		_update_hud("Save failed • No active world")
		return false
	var crop_growth: Array = world_life.get_crop_save_data() if world_life != null else []
	var villager_data: Array = world_life.get_villager_save_data() if world_life != null else []
	if world.save_world(player.global_position, game_mode, hardcore_locked, crop_growth, villager_data):
		_update_hud("World saved • Mode: " + game_mode)
		return true
	_update_hud("Save failed • Check device storage")
	return false

func _update_hud(message: String) -> void:
	if hud != null:
		hud.set_status(message)
	if multiplayer_chat_layer != null and network_manager != null:
		var chat_panel := multiplayer_chat_layer.get_child(0) as PanelContainer
		chat_panel.visible = network_manager.connected
