extends Control
## Device assignment screen for couch co-op.
## Each player slot shows their assigned device and can be changed.
## Press START or a button to begin once all players have devices.

const StyledButtonScript = preload("res://ui/styled_button.gd")

# Device types
const DEVICE_KEYBOARD := -1  # Special: keyboard+mouse
# 0, 1, 2, 3 = gamepad indices

var player_devices: Array[int] = []  # Index = player slot, value = device id
var _slot_labels: Array[Label] = []
var _slot_device_labels: Array[Label] = []
var _start_btn: Button
var _listening_slot := -1  # Which slot is waiting for input


func _ready() -> void:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	ScreenStyle.apply(self)

	# Center container
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -135
	center.offset_top = -120
	center.offset_right = 85
	center.offset_bottom = 140
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 8)
	add_child(center)

	var title := Label.new()
	title.text = "ASSIGN DEVICES"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0, 0.9, 0.8))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	# Player slots
	var count := Settings.player_count
	player_devices.resize(count)

	# Autodetect: find connected gamepads
	var connected_pads : Array[int] = []
	for joy_id in Input.get_connected_joypads():
		connected_pads.append(joy_id)

	# Smart assignment based on what's available
	if connected_pads.size() >= count:
		# Enough pads for everyone — all on gamepads
		for i in count:
			player_devices[i] = connected_pads[i]
	elif connected_pads.size() > 0:
		# Some pads — P1 keyboard, rest get pads
		player_devices[0] = DEVICE_KEYBOARD
		for i in range(1, count):
			if i - 1 < connected_pads.size():
				player_devices[i] = connected_pads[i - 1]
			else:
				player_devices[i] = DEVICE_KEYBOARD  # Fallback
	else:
		# No pads — everyone on keyboard (will overlap, but user can fix)
		for i in count:
			player_devices[i] = DEVICE_KEYBOARD

	var slot_container := VBoxContainer.new()
	slot_container.add_theme_constant_override("separation", 10)
	center.add_child(slot_container)

	for i in count:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		slot_container.add_child(row)

		var color := _get_player_color(i)

		var name_lbl := Label.new()
		name_lbl.text = "P%d:" % (i + 1)
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", color)
		name_lbl.custom_minimum_size = Vector2(30, 0)
		row.add_child(name_lbl)
		_slot_labels.append(name_lbl)

		var device_lbl := Label.new()
		device_lbl.add_theme_font_size_override("font_size", 10)
		device_lbl.add_theme_color_override("font_color", Color.WHITE)
		device_lbl.custom_minimum_size = Vector2(80, 0)
		row.add_child(device_lbl)
		_slot_device_labels.append(device_lbl)

		var change_btn := StyledButtonScript.new()
		change_btn.text = "CHANGE"
		change_btn.custom_minimum_size = Vector2(55, 16)
		var slot := i
		change_btn.pressed.connect(func(): _start_listening(slot))
		row.add_child(change_btn)

	_update_labels()

	# Instructions
	var hint := Label.new()
	hint.text = "Press CHANGE then press any key/button to assign"
	hint.add_theme_font_size_override("font_size", 7)
	hint.add_theme_color_override("font_color", Color(0.5, 0.8, 0.7, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(hint)

	# Start button
	_start_btn = StyledButtonScript.new()
	_start_btn.text = "START"
	_start_btn.pressed.connect(_start_game)
	center.add_child(_start_btn)

	# Back button
	var back_btn := StyledButtonScript.new()
	back_btn.text = "BACK"
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/title_screen.tscn"))
	center.add_child(back_btn)

	_start_btn.call_deferred("grab_focus")


func _start_listening(slot: int) -> void:
	_listening_slot = slot
	_slot_device_labels[slot].text = "PRESS ANY INPUT..."
	_slot_device_labels[slot].add_theme_color_override("font_color", Color(1, 0.9, 0.2))


func _unhandled_input(event: InputEvent) -> void:
	if _listening_slot < 0:
		return

	var device := -99

	if event is InputEventKey:
		device = DEVICE_KEYBOARD
	elif event is InputEventJoypadButton:
		device = event.device
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) > 0.5:
			device = event.device

	if device == -99:
		return

	# Check if another slot already has this device
	for i in player_devices.size():
		if i != _listening_slot and player_devices[i] == device:
			# Swap
			player_devices[i] = player_devices[_listening_slot]
			break

	player_devices[_listening_slot] = device
	_listening_slot = -1
	_update_labels()
	get_viewport().set_input_as_handled()


func _update_labels() -> void:
	for i in player_devices.size():
		_slot_device_labels[i].text = _device_name(player_devices[i])
		_slot_device_labels[i].add_theme_color_override("font_color", Color.WHITE)


func _device_name(device: int) -> String:
	if device == DEVICE_KEYBOARD:
		return "KEYBOARD"
	var joy_name := Input.get_joy_name(device)
	if joy_name.is_empty():
		return "GAMEPAD %d" % (device + 1)
	# Shorten common names
	if "Xbox" in joy_name:
		return "XBOX PAD %d" % (device + 1)
	if "PlayStation" in joy_name or "DualS" in joy_name or "PS" in joy_name:
		return "PS PAD %d" % (device + 1)
	if joy_name.length() > 15:
		return joy_name.left(12) + "..."
	return joy_name


func _get_player_color(index: int) -> Color:
	var colors := [Color(0, 0.9, 0.8), Color(0.9, 0, 0.8), Color(0.9, 0.8, 0), Color(0, 0.9, 0.4)]
	return colors[index % colors.size()]


func _start_game() -> void:
	# Store device assignments in Settings
	Settings.player_devices = player_devices.duplicate()
	get_tree().change_scene_to_file("res://levels/test_level.tscn")
