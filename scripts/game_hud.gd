extends CanvasLayer
class_name VoxelHud

var status_label: Label
var resonance_label: Label
var crosshair: Label
var player
var mobile_root: Control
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
	status_label = Label.new()
	status_label.position = Vector2(16, 14)
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", Color.WHITE)
	status_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	status_label.add_theme_constant_override("shadow_offset_x", 2)
	status_label.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(status_label)
	resonance_label = Label.new()
	resonance_label.position = Vector2(16, 39)
	resonance_label.add_theme_font_size_override("font_size", 14)
	resonance_label.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	resonance_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	resonance_label.add_theme_constant_override("shadow_offset_x", 2)
	resonance_label.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(resonance_label)
	_create_mobile_controls(root)

func set_player(value: Node) -> void:
	player = value

func _process(_delta: float) -> void:
	if player != null and resonance_label != null:
		resonance_label.text = "Resonance Shards: %d" % int(player.resonance_shards)

func set_status(value: String) -> void:
	if status_label:
		status_label.text = value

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
	_add_action_button(mobile_root, "JUMP", Vector2(-180, -190), "jump", true)
	_add_action_button(mobile_root, "BREAK", Vector2(-100, -110), "break", true)
	_add_action_button(mobile_root, "PLACE", Vector2(-100, -190), "place", true)
	_add_action_button(mobile_root, "SPRINT", Vector2(-260, -100), "sprint", true)
	_add_action_button(mobile_root, "CAM", Vector2(-100, -275), "camera", false)

func _add_action_button(parent: Control, caption: String, offset: Vector2, action: String, bottom_right: bool) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(76, 64)
	button.position = offset
	if bottom_right:
		button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	else:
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
		var delta := event.position - joystick_origin
		player.set_move_input(Vector2(delta.x, delta.y) / joystick_radius)
		get_viewport().set_input_as_handled()
