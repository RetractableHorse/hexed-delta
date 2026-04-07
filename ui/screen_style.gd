class_name ScreenStyle
## Shared visual style for all game screens.
## Call ScreenStyle.apply(parent_control) to add background + accent lines + scanline overlay.

const SCAN_SHADER := preload("res://shaders/scanline.gdshader")

const BG_COLOR := Color(0.02, 0.02, 0.05, 1)
const ACCENT_COLOR := Color(0, 0.8, 0.6)
const TITLE_COLOR := Color(0, 0.9, 0.8)


static func apply(parent: Control) -> void:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	# Background
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = BG_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	parent.move_child(bg, 0)

	# Accent lines
	var line_h1 := Line2D.new()
	line_h1.points = PackedVector2Array([Vector2(0, vp_h * 0.25), Vector2(vp_w, vp_h * 0.25)])
	line_h1.width = 1.0
	line_h1.default_color = Color(ACCENT_COLOR, 0.06)
	parent.add_child(line_h1)
	parent.move_child(line_h1, 1)

	var line_h2 := Line2D.new()
	line_h2.points = PackedVector2Array([Vector2(0, vp_h * 0.75), Vector2(vp_w, vp_h * 0.75)])
	line_h2.width = 1.0
	line_h2.default_color = Color(ACCENT_COLOR, 0.05)
	parent.add_child(line_h2)
	parent.move_child(line_h2, 2)

	var line_v1 := Line2D.new()
	line_v1.points = PackedVector2Array([Vector2(vp_w * 0.3, 0), Vector2(vp_w * 0.3, vp_h)])
	line_v1.width = 1.0
	line_v1.default_color = Color(ACCENT_COLOR, 0.03)
	parent.add_child(line_v1)
	parent.move_child(line_v1, 3)

	var line_v2 := Line2D.new()
	line_v2.points = PackedVector2Array([Vector2(vp_w * 0.7, 0), Vector2(vp_w * 0.7, vp_h)])
	line_v2.width = 1.0
	line_v2.default_color = Color(ACCENT_COLOR, 0.03)
	parent.add_child(line_v2)
	parent.move_child(line_v2, 4)

	# Scanline overlay
	var canvas := CanvasLayer.new()
	canvas.layer = 99
	parent.add_child(canvas)

	var scan_mat := ShaderMaterial.new()
	scan_mat.shader = SCAN_SHADER
	scan_mat.set_shader_parameter("scanline_opacity", 0.06)
	scan_mat.set_shader_parameter("scanline_spacing", 2.0)
	scan_mat.set_shader_parameter("vignette_strength", 0.4)
	scan_mat.set_shader_parameter("chromatic_amount", 0.4)
	scan_mat.set_shader_parameter("flicker_strength", 0.01)
	scan_mat.set_shader_parameter("warp_amount", 0.01)
	scan_mat.set_shader_parameter("glow_strength", 0.08)

	var effect := ColorRect.new()
	effect.material = scan_mat
	effect.set_anchors_preset(Control.PRESET_FULL_RECT)
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(effect)


static func make_title(text: String, parent: Control, y_pos: float) -> Label:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", TITLE_COLOR)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, y_pos)
	lbl.size = Vector2(vp_w, 20)
	parent.add_child(lbl)
	return lbl
