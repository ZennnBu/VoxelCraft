extends CanvasLayer
class_name VoxelHud

var status_label: Label
var resonance_label: Label
var environment_label: Label
var stats_label: Label
var hotbar_label: Label
var inventory_label: Label
var inventory_panel: PanelContainer
var inventory_contents: VBoxContainer
var inventory_signature := ""
var crosshair: Label
var player
var mobile_root: Control
var death_panel: PanelContainer
var joystick_origin := Vector2.ZERO
var joystick_touch := -1
var joystick_radius := 76.0

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 28)
	crosshair.add_theme_color_override("font_color", Color.WHITE)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-12, -20)
	crosshair.size = Vector2(24, 40)
	root.add_child(crosshair)
	status_label = _make_label(root, Vector2(16, 12), 15, Color.WHITE)
	stats_label = _make_label(root, Vector2(16, 38), 16, Color(1.0, 0.55, 0.48))
	resonance_label = _make_label(root, Vector2(16, 64), 14, Color(0.35, 0.95, 1.0))
	environment_label = _make_label(root, Vector2(16, 88), 14, Color(0.82, 0.88, 1.0))
	hotbar_label = _make_label(root, Vector2(0, -42), 17, Color.WHITE)
	hotbar_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hotbar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hotbar_label.size = Vector2(900, 34)
	inventory_label = _make_label(root, Vector2(16, 92), 14, Color(0.88, 0.88, 1.0))
	_create_mobile_controls(root)
	_create_death_panel(root)
	_create_inventory_panel(root)

func _make_label(parent: Control, pos: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label

func _create_death_panel(root: Control) -> void:
	death_panel = PanelContainer.new()
	death_panel.set_anchors_preset(Control.PRESET_CENTER)
	death_panel.position = Vector2(-180, -100)
	death_panel.custom_minimum_size = Vector2(360, 200)
	death_panel.visible = false
	root.add_child(death_panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	death_panel.add_child(box)
	var title := Label.new()
	title.text = "YOU DIED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	var respawn_button := Button.new()
	respawn_button.text = "RESPAWN"
	respawn_button.pressed.connect(_respawn)
	box.add_child(respawn_button)

func _respawn() -> void:
	if player != null and player.game_mode != "Hardcore":
		player.respawn(player.get_respawn_position(player.voxel_world.get_spawn_position()))
		death_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func set_player(value: Node) -> void:
	player = value
	if player != null:
		player.player_died.connect(_on_player_died)

func _on_player_died() -> void:
	if death_panel != null:
		death_panel.visible = true
		var box := death_panel.get_child(0)
		if player.game_mode == "Hardcore":
			box.get_child(0).text = "HARDCORE WORLD LOST"
			box.get_child(1).visible = false
		else:
			box.get_child(0).text = "YOU DIED"
			box.get_child(1).visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(_delta: float) -> void:
	if player == null:
		return
	stats_label.text = "Health: %d/20    Hunger: %d/20" % [roundi(player.health), roundi(player.hunger)]
	if player.swimming:
		stats_label.text += "    Air: %d/10" % ceili(player.oxygen)
	if not player.interaction_message.is_empty():
		status_label.text = player.interaction_message
	resonance_label.text = "Resonance Shards: %d" % int(player.resonance_shards)
	if player.tool_durability_by_id.has(player.selected_block) and player.has_item(player.selected_block, 1):
		var maximum := int({22: 100, 25: 80, 26: 160, 27: 240}[player.selected_block])
		resonance_label.text += "    Tool: %d/%d" % [int(player.tool_durability_by_id[player.selected_block]), maximum]
	var slots := PackedStringArray()
	for i in range(player.HOTBAR_SIZE):
		var marker := "[" if i == player.selected_slot else " "
		var close := "]" if i == player.selected_slot else " "
		slots.append("%s%d:%d%s" % [marker, i + 1, player.inventory_counts[i], close])
	hotbar_label.text = "   ".join(slots)
	var inventory_text := "Inventory: "
	for i in range(player.inventory_ids.size()):
		inventory_text += "%d×%d  " % [player.inventory_ids[i], player.inventory_counts[i]]
	inventory_label.text = inventory_text + "\nT: Till soil | P: Plant seed | U: Equip armor | V: Trade | B: Bed spawn | F: Eat"
	inventory_label.visible = false
	if inventory_panel != null:
		var panel_open: bool = player.inventory_open or player.crafting_open
		inventory_panel.visible = panel_open
		if panel_open:
			var signature := str(player.inventory_open, "|", player.crafting_open, "|", player.inventory_counts, "|", player.inventory_ids, "|", player.selected_slot, "|", player.armor_equipped, "|", player.game_mode, "|", player.tool_durability, "|", player.tool_durability_by_id, "|", player.armor_durability)
			if signature != inventory_signature:
				inventory_signature = signature
				_refresh_inventory_panel()
	if death_panel != null and player.dead and player.game_mode == "Hardcore":
		death_panel.visible = true


func _create_inventory_panel(root: Control) -> void:
	inventory_panel = PanelContainer.new()
	inventory_panel.set_anchors_preset(Control.PRESET_CENTER)
	inventory_panel.position = Vector2(-280, -250)
	inventory_panel.custom_minimum_size = Vector2(560, 500)
	inventory_panel.visible = false
	root.add_child(inventory_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 480)
	inventory_panel.add_child(scroll)
	inventory_contents = VBoxContainer.new()
	inventory_contents.add_theme_constant_override("separation", 8)
	inventory_contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inventory_contents)

func _refresh_inventory_panel() -> void:
	if player == null or inventory_contents == null:
		return
	for child in inventory_contents.get_children():
		child.queue_free()
	var heading := Label.new()
	heading.text = "VOXELCRAFT • CRAFTING" if player.crafting_open else "VOXELCRAFT • INVENTORY"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	inventory_contents.add_child(heading)
	var tabs := HBoxContainer.new()
	var inventory_tab := Button.new()
	inventory_tab.text = "INVENTORY"
	inventory_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_tab.pressed.connect(func():
		player.inventory_open = true
		player.crafting_open = false
	)
	tabs.add_child(inventory_tab)
	var crafting_tab := Button.new()
	crafting_tab.text = "CRAFTING"
	crafting_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crafting_tab.pressed.connect(func():
		player.inventory_open = false
		player.crafting_open = true
	)
	tabs.add_child(crafting_tab)
	inventory_contents.add_child(tabs)
	var hint := Label.new()
	hint.text = "Tap an item to move it into the selected hotbar slot." if not player.crafting_open else "Recipes consume ingredients only when all costs are available."
	if not player.crafting_open and player.tool_durability_by_id.has(player.selected_block) and player.has_item(player.selected_block, 1):
		var maximum := int({22: 100, 25: 80, 26: 160, 27: 240}[player.selected_block])
		hint.text += "  Selected tool durability: %d/%d" % [int(player.tool_durability_by_id[player.selected_block]), maximum]
	if not player.crafting_open and player.armor_equipped:
		hint.text += "  Armor durability: %d/%d" % [player.armor_durability, player.armor_max_durability]
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inventory_contents.add_child(hint)
	if not player.crafting_open:
		var armor_row := HBoxContainer.new()
		var armor_label := Label.new()
		armor_label.text = "Armor: " + ("Field Armor equipped" if player.armor_equipped else "Empty")
		armor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		armor_row.add_child(armor_label)
		var armor_button := Button.new()
		armor_button.text = "UNEQUIP" if player.armor_equipped else "EQUIP"
		armor_button.disabled = not player.armor_equipped and not player.has_item(35, 1)
		armor_button.pressed.connect(func():
			player.toggle_armor()
			inventory_signature = ""
		)
		armor_row.add_child(armor_button)
		inventory_contents.add_child(armor_row)
		var hotbar_title := Label.new()
		hotbar_title.text = "HOTBAR • Selected slot: %d" % (player.selected_slot + 1)
		inventory_contents.add_child(hotbar_title)
		var hotbar_grid := GridContainer.new()
		hotbar_grid.columns = 3
		for index in range(player.HOTBAR_SIZE):
			var hotbar_button := Button.new()
			hotbar_button.custom_minimum_size = Vector2(155, 52)
			hotbar_button.text = "%s%d  %s\n×%d" % ["▶ " if index == player.selected_slot else "", index + 1, _item_name(player.inventory_ids[index]), player.inventory_counts[index]]
			hotbar_button.pressed.connect(func(): player.select_hotbar_slot(index))
			hotbar_grid.add_child(hotbar_button)
		inventory_contents.add_child(hotbar_grid)
		var items_title := Label.new()
		items_title.text = "BACKPACK ITEMS"
		inventory_contents.add_child(items_title)
		var item_grid := GridContainer.new()
		item_grid.columns = 4
		for index in range(player.inventory_ids.size()):
			if index < player.HOTBAR_SIZE:
				continue
			var item_id: int = player.inventory_ids[index]
			var count: int = player.inventory_counts[index]
			var item_button := Button.new()
			item_button.custom_minimum_size = Vector2(122, 58)
			item_button.text = "%s\n×%d" % [_item_name(item_id), count]
			item_button.disabled = count <= 0
			item_button.pressed.connect(func():
				player.swap_inventory_slots(index, player.selected_slot)
				inventory_signature = ""
			)
			item_grid.add_child(item_button)
		inventory_contents.add_child(item_grid)
	else:
		_add_recipe_button("Stone Tool  •  3 Stone + 1 Plank", "stone_tool")
		_add_recipe_button("Resonance Lamp  •  2 Resonance + 2 Planks", "resonance_lamp")
		_add_recipe_button("Travel Rations  •  2 Food + 1 Soil", "travel_rations")
		_add_recipe_button("Seed Bundle  •  1 Food + 1 Plank", "seed_bundle")
		_add_recipe_button("Field Armor  •  5 Stone + 3 Planks", "field_armor")
		_add_recipe_button("Wood Tool  •  3 Wood + 2 Planks", "wood_tool")
		_add_recipe_button("Ember Tool  •  4 Ember Ore + 2 Planks", "ember_tool")
		_add_recipe_button("Resonance Pickaxe  •  5 Resonance + 2 Ember Ore + 2 Planks", "resonance_pickaxe")
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.pressed.connect(func():
		player.inventory_open = false
		player.crafting_open = false
	)
	inventory_contents.add_child(close_button)

func _item_name(item_id: int) -> String:
	var names := {
		1: "Grass", 2: "Dirt", 3: "Stone", 4: "Sand", 5: "Wood",
		6: "Leaves", 7: "Resonance", 8: "Planks", 9: "Food", 10: "Ash",
		11: "Ember Ore", 12: "Cloudstone", 13: "Sky Crystal", 14: "Deepstone",
		15: "Snow", 16: "Forest Grass", 17: "Waymarker", 18: "Water",
		19: "Log", 20: "Foliage", 22: "Stone Tool", 23: "Resonance Lamp",
		25: "Wood Tool", 26: "Ember Tool", 27: "Resonance Pickaxe",
		24: "Travel Rations", 31: "Cottage Stone", 32: "Roof", 33: "Table",
		34: "Seeds", 35: "Field Armor", 37: "Bed", 40: "Farmland",
		41: "Sprout", 42: "Growing Crop", 43: "Mature Crop"
	}
	return str(names.get(item_id, "Unknown Item %d" % item_id))

func _add_recipe_button(caption: String, recipe_id: String) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func():
		if player != null and player.gameplay_manager != null:
			var crafted: bool = player.gameplay_manager.craft_recipe(player, recipe_id)
			set_status("Crafted: " + recipe_id if crafted else "Missing ingredients: " + recipe_id)
			inventory_signature = ""
	)
	inventory_contents.add_child(button)

func set_status(value: String) -> void:
	if status_label:
		status_label.text = value

func set_world_status(value: String) -> void:
	if environment_label != null:
		environment_label.text = value

func _create_mobile_controls(root: Control) -> void:
	mobile_root = Control.new()
	mobile_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mobile_root.mouse_filter = Control.MOUSE_FILTER_PASS
	mobile_root.visible = OS.has_feature("mobile")
	root.add_child(mobile_root)
	var joy := ColorRect.new()
	joy.color = Color(0.12, 0.16, 0.2, 0.34)
	joy.size = Vector2(150, 150)
	joy.position = Vector2(35, -185)
	joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mobile_root.add_child(joy)
	var joy_label := Label.new()
	joy_label.text = "MOVE"
	joy_label.position = Vector2(44, 59)
	joy_label.add_theme_font_size_override("font_size", 17)
	joy_label.add_theme_color_override("font_color", Color(1,1,1,0.8))
	joy.add_child(joy_label)
	_add_action_button(mobile_root, "JUMP", Vector2(-180, -190), "jump")
	_add_action_button(mobile_root, "BREAK", Vector2(-100, -110), "break")
	_add_action_button(mobile_root, "PLACE", Vector2(-100, -190), "place")
	_add_action_button(mobile_root, "SPRINT", Vector2(-260, -100), "sprint")
	_add_action_button(mobile_root, "CAM", Vector2(-100, -275), "camera")
	_add_action_button(mobile_root, "CRAFT", Vector2(-190, -275), "craft")
	_add_action_button(mobile_root, "BAG", Vector2(-280, -275), "inventory")
	_add_action_button(mobile_root, "EAT", Vector2(-370, -190), "eat")
	_add_action_button(mobile_root, "NEXT", Vector2(-370, -110), "hotbar_next")
	_add_action_button(mobile_root, "TILL", Vector2(-450, -275), "till")
	_add_action_button(mobile_root, "PLANT", Vector2(-450, -190), "plant")
	_add_action_button(mobile_root, "ARMOR", Vector2(-450, -110), "armor")
	_add_action_button(mobile_root, "TALK", Vector2(-540, -190), "talk")

func _add_action_button(parent: Control, caption: String, offset: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(76, 64)
	button.position = offset
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	button.modulate = Color(1,1,1,0.82)
	button.button_down.connect(func(): _handle_mobile_action(action, true))
	button.button_up.connect(func(): _handle_mobile_action(action, false))
	parent.add_child(button)

func _handle_mobile_action(action: String, pressed: bool) -> void:
	if player == null:
		return
	if action == "camera":
		if pressed:
			player.set_camera_mode(not player.third_person)
	else:
		player.set_touch_action(action, pressed)

func _input(event: InputEvent) -> void:
	if player == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var joy_center := Vector2(110, viewport_size.y - 110)
	if event is InputEventScreenTouch:
		if event.pressed and event.position.distance_to(joy_center) <= joystick_radius * 1.7 and joystick_touch == -1:
			joystick_touch = event.index
			joystick_origin = event.position
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == joystick_touch:
			joystick_touch = -1
			player.set_move_input(Vector2.ZERO)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == joystick_touch:
		var delta: Vector2 = event.position - joystick_origin
		player.set_move_input(Vector2(delta.x, delta.y) / joystick_radius)
		get_viewport().set_input_as_handled()
