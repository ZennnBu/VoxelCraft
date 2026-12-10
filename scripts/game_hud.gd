extends CanvasLayer
class_name VoxelHud

var status_label: Label
var crosshair: Label
var mode_label: Label

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	mode_label = Label.new()
	mode_label.text = "VoxelCraft • Survival"
	mode_label.position = Vector2(16, 42)
	mode_label.add_theme_font_size_override("font_size", 13)
	mode_label.add_theme_color_override("font_color", Color(0.85, 0.93, 1.0))
	root.add_child(mode_label)

func set_status(value: String) -> void:
	if status_label:
		status_label.text = value
