extends CanvasLayer
## Volume control overlay. Toggle with a button or from pause menu.

const StyledButtonScript = preload("res://ui/styled_button.gd")

var _panel: Control
var _visible := false
var _touch_btn: Button
var _return_focus: Control = null  # Node to refocus when menu closes


func _ready() -> void:
	layer = 96
	_build_ui()
	_panel.visible = false


func toggle() -> void:
	_visible = not _visible
	_panel.visible = _visible
	if _visible:
		# Remember who had focus so we can restore it
		_return_focus = get_viewport().gui_get_focus_owner()
		# Focus the first slider for controller navigation
		for child in _panel.get_children():
			if child is VBoxContainer:
				for row in child.get_children():
					if row is HBoxContainer:
						for ctrl in row.get_children():
							if ctrl is HSlider:
								ctrl.call_deferred("grab_focus")
								return
	else:
		# Restore focus to the button that opened us
		if _return_focus and is_instance_valid(_return_focus):
			_return_focus.call_deferred("grab_focus")


func _build_ui() -> void:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	# Dim background
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(dim)

	# Panel background
	var panel_bg := ColorRect.new()
	panel_bg.position = Vector2(vp_w * 0.5 - 90, vp_h * 0.5 - 95)
	panel_bg.size = Vector2(180, 189)
	panel_bg.color = Color(0.02, 0.06, 0.05, 0.85)
	panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(panel_bg)

	# Panel border
	var panel_border := Line2D.new()
	panel_border.points = PackedVector2Array([
		panel_bg.position,
		Vector2(panel_bg.position.x + panel_bg.size.x, panel_bg.position.y),
		panel_bg.position + panel_bg.size,
		Vector2(panel_bg.position.x, panel_bg.position.y + panel_bg.size.y),
		panel_bg.position,
	])
	panel_border.width = 1.0
	panel_border.default_color = Color(0, 0.8, 0.6, 0.4)
	_panel.add_child(panel_border)

	# Container
	var box := VBoxContainer.new()
	box.position = Vector2(vp_w * 0.5 - 80, vp_h * 0.5 - 87)
	box.size = Vector2(160, 173)
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)

	# Title
	var title := Label.new()
	title.text = "OPTIONS"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0, 0.9, 0.8))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	# Sliders
	_add_slider(box, "MASTER", Settings.master_volume, func(val: float): Settings.set_master(val))
	_add_slider(box, "MUSIC", Settings.music_volume, func(val: float): Settings.set_music(val))
	_add_slider(box, "SFX", Settings.sfx_volume, func(val: float): Settings.set_sfx(val))

	# Touch controls toggle
	var touch_row := HBoxContainer.new()
	touch_row.add_theme_constant_override("separation", 6)
	box.add_child(touch_row)

	var touch_lbl := Label.new()
	touch_lbl.text = "TOUCH"
	touch_lbl.add_theme_font_size_override("font_size", 8)
	touch_lbl.add_theme_color_override("font_color", Color(0.5, 1, 0.9, 0.7))
	touch_lbl.custom_minimum_size = Vector2(40, 0)
	touch_row.add_child(touch_lbl)

	_touch_btn = StyledButtonScript.new()
	_touch_btn.custom_minimum_size = Vector2(100, 14)
	_touch_btn.text = "ON" if Settings.force_touch else "OFF"
	_touch_btn.pressed.connect(_toggle_touch)
	touch_row.add_child(_touch_btn)

	# Reset data button
	var reset_btn := StyledButtonScript.new()
	reset_btn.text = "RESET DATA"
	reset_btn.add_theme_color_override("font_color", Color(1, 0.4, 0.3, 0.7))
	reset_btn.pressed.connect(func():
		SaveData.reset_all()
		Settings.force_touch = false
		Settings.master_volume = 1.0
		Settings.music_volume = 0.8
		Settings.sfx_volume = 1.0
		Settings.apply_volumes()
		Settings.save_settings()
		reset_btn.text = "DATA RESET"
		reset_btn.disabled = true
	)
	box.add_child(reset_btn)

	# Close button
	var close_btn := StyledButtonScript.new()
	close_btn.text = "CLOSE"
	close_btn.pressed.connect(toggle)
	box.add_child(close_btn)


func _toggle_touch() -> void:
	Settings.force_touch = not Settings.force_touch
	Settings.save_settings()
	_touch_btn.text = "ON" if Settings.force_touch else "OFF"


func _add_slider(parent: VBoxContainer, label_text: String, initial: float, callback: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.5, 1, 0.9, 0.7))
	lbl.custom_minimum_size = Vector2(40, 0)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial
	slider.custom_minimum_size = Vector2(100, 10)
	slider.value_changed.connect(callback)
	row.add_child(slider)
