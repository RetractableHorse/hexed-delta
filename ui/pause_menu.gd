extends CanvasLayer
## Pause overlay with audio controls.

const StyledButtonScript = preload("res://ui/styled_button.gd")

var _active := false
var _dim: ColorRect
var _label: Label
var _vol_menu: CanvasLayer
var _btn_box: VBoxContainer


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS

	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.02, 0.05, 0.75)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	# Panel behind content
	var panel := ColorRect.new()
	panel.position = Vector2(vp_w * 0.5 - 70, vp_h * 0.25 - 5)
	panel.size = Vector2(140, vp_h * 0.5 + 10)
	panel.color = Color(0.02, 0.06, 0.05, 0.6)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	# Panel border
	var border := Line2D.new()
	border.points = PackedVector2Array([
		panel.position,
		Vector2(panel.position.x + panel.size.x, panel.position.y),
		panel.position + panel.size,
		Vector2(panel.position.x, panel.position.y + panel.size.y),
		panel.position,
	])
	border.width = 1.0
	border.default_color = Color(0, 0.8, 0.6, 0.2)
	add_child(border)

	_label = Label.new()
	_label.text = "PAUSED"
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0, 0.9, 0.8, 0.9))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(0, vp_h * 0.28)
	_label.size = Vector2(vp_w, 24)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	_btn_box = VBoxContainer.new()
	_btn_box.position = Vector2(vp_w * 0.5 - 50, vp_h * 0.5 - 10)
	_btn_box.size = Vector2(100, 60)
	_btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_box.add_theme_constant_override("separation", 4)
	add_child(_btn_box)

	var audio_btn := StyledButtonScript.new()
	audio_btn.text = "OPTIONS"
	_vol_menu = preload("res://ui/volume_menu.gd").new()
	_vol_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_vol_menu)
	audio_btn.pressed.connect(_vol_menu.toggle)
	_btn_box.add_child(audio_btn)

	var resume_btn := StyledButtonScript.new()
	resume_btn.text = "RESUME"
	resume_btn.pressed.connect(_toggle)
	_btn_box.add_child(resume_btn)

	var menu_btn := StyledButtonScript.new()
	menu_btn.text = "MENU"
	menu_btn.pressed.connect(func():
		_toggle()
		get_tree().change_scene_to_file("res://ui/title_screen.tscn")
	)
	_btn_box.add_child(menu_btn)

	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	_active = not _active
	visible = _active
	get_tree().paused = _active
	if _active:
		# Grab focus on first button for controller
		for child in _btn_box.get_children():
			if child is Button:
				child.call_deferred("grab_focus")
				break
	if not _active and _vol_menu._visible:
		_vol_menu.toggle()
