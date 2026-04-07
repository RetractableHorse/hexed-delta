class_name StageAnnouncement
extends CanvasLayer
## Full-screen stage title announcement. Slides in, holds, slides out.

var stage_num := 0
var stage_name := ""

var _num_label: Label
var _name_label: Label
var _line_top: ColorRect
var _line_bot: ColorRect
var _bg: ColorRect


func _ready() -> void:
	layer = 70

	# Dim overlay
	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0, 0.0)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	var center_y := vp_h * 0.5

	# Top accent line
	_line_top = ColorRect.new()
	_line_top.size = Vector2(0, 1)
	_line_top.position = Vector2(vp_w * 0.5, center_y - 22)
	_line_top.color = Color(0, 1, 0.8, 0.6)
	_line_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line_top)

	# Bottom accent line
	_line_bot = ColorRect.new()
	_line_bot.size = Vector2(0, 1)
	_line_bot.position = Vector2(vp_w * 0.5, center_y + 18)
	_line_bot.color = Color(0, 1, 0.8, 0.6)
	_line_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line_bot)

	# Stage number
	_num_label = Label.new()
	_num_label.text = "STAGE %d" % stage_num
	_num_label.add_theme_font_size_override("font_size", 8)
	_num_label.add_theme_color_override("font_color", Color(0.5, 1, 0.9, 0.7))
	_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_num_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_num_label.position = Vector2(-80, center_y - 20)
	_num_label.size = Vector2(160, 12)
	_num_label.modulate.a = 0.0
	_num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_num_label)

	# Stage name
	_name_label = Label.new()
	_name_label.text = stage_name
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_name_label.position = Vector2(-170, center_y - 8)
	_name_label.size = Vector2(240, 20)
	_name_label.modulate.a = 0.0
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)

	_animate()


func _animate() -> void:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var half_w := vp_w * 0.5

	var tw := create_tween()

	# Dim background
	tw.tween_property(_bg, "color:a", 0.3, 0.3)

	# Lines expand from center
	tw.parallel().tween_property(_line_top, "size:x", vp_w * 0.6, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(_line_top, "position:x", half_w - vp_w * 0.3, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(_line_bot, "size:x", vp_w * 0.6, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(_line_bot, "position:x", half_w - vp_w * 0.3, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

	# Text fades in
	tw.parallel().tween_property(_num_label, "modulate:a", 1.0, 0.2).set_delay(0.15)
	tw.parallel().tween_property(_name_label, "modulate:a", 1.0, 0.3).set_delay(0.2)

	# Hold
	tw.tween_interval(2.0)

	# Everything fades out
	tw.tween_property(_bg, "color:a", 0.0, 0.4)
	tw.parallel().tween_property(_num_label, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(_name_label, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(_line_top, "size:x", 0.0, 0.3).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_line_top, "position:x", half_w, 0.3).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_line_bot, "size:x", 0.0, 0.3).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_line_bot, "position:x", half_w, 0.3).set_ease(Tween.EASE_IN)

	tw.tween_callback(queue_free)
