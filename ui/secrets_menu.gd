extends CanvasLayer
## Secret cheats menu — wacky game modifiers for players who find it.

const StyledButtonScript = preload("res://ui/styled_button.gd")

var _panel: Control
var _visible := false
var _return_focus: Control = null

const SECRETS := [
	{"key": "secret_moon_gravity", "name": "MOON GRAVITY", "desc": "Floaty jumps"},
	{"key": "secret_mega_jump", "name": "MEGA JUMP", "desc": "Launch to the stratosphere"},
	{"key": "secret_super_speed", "name": "SUPER SPEED", "desc": "Gotta go fast"},
	{"key": "secret_infinite_dash", "name": "INFINITE DASH", "desc": "Never stop dashing"},
	{"key": "secret_invincible", "name": "INVINCIBLE", "desc": "Nothing can hurt you"},
	{"key": "secret_one_hit_kills", "name": "ONE HIT KILLS", "desc": "Everything dies instantly"},
	{"key": "secret_rapid_fire", "name": "RAPID FIRE", "desc": "Bullet hose"},
	{"key": "secret_all_upgrades", "name": "ALL UPGRADES", "desc": "Start fully loaded"},
	{"key": "secret_giant", "name": "GIANT", "desc": "B I G"},
	{"key": "secret_tiny", "name": "TINY", "desc": "smol"},
	{"key": "secret_doubletime", "name": "DOUBLETIME", "desc": "2x scroll speed"},
]

var _toggle_btns: Array[Button] = []


func _ready() -> void:
	layer = 97
	_build_ui()
	_panel.visible = false


func toggle() -> void:
	_visible = not _visible
	_panel.visible = _visible
	if _visible:
		_return_focus = get_viewport().gui_get_focus_owner()
		_update_toggles()
		if _toggle_btns.size() > 0:
			_toggle_btns[0].call_deferred("grab_focus")
	else:
		if _return_focus and is_instance_valid(_return_focus):
			_return_focus.call_deferred("grab_focus")


func _build_ui() -> void:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	# Dim
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.85)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(dim)

	# Panel
	var panel_w := 220.0
	var panel_h := 260.0
	var panel_bg := ColorRect.new()
	panel_bg.position = Vector2(vp_w * 0.5 - panel_w * 0.5, vp_h * 0.5 - panel_h * 0.5)
	panel_bg.size = Vector2(panel_w, panel_h)
	panel_bg.color = Color(0.02, 0.04, 0.03, 0.9)
	panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(panel_bg)

	# Border
	var border := Line2D.new()
	border.points = PackedVector2Array([
		panel_bg.position,
		Vector2(panel_bg.position.x + panel_bg.size.x, panel_bg.position.y),
		panel_bg.position + panel_bg.size,
		Vector2(panel_bg.position.x, panel_bg.position.y + panel_bg.size.y),
		panel_bg.position,
	])
	border.width = 1.0
	border.default_color = Color(1, 0.9, 0.2, 0.5)
	_panel.add_child(border)

	# Scroll container for the list
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(panel_bg.position.x + 8, panel_bg.position.y + 24)
	scroll.size = Vector2(panel_w - 16, panel_h - 56)
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	scroll.add_child(box)

	# Title
	var title := Label.new()
	title.text = "// SECRETS //"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(panel_bg.position.x, panel_bg.position.y + 6)
	title.size = Vector2(panel_w, 14)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(title)

	# Secret toggles
	for secret in SECRETS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		box.add_child(row)

		var btn := StyledButtonScript.new()
		btn.custom_minimum_size = Vector2(190, 14)
		btn.text = secret["name"] + ": OFF"
		var key : String = secret["key"]
		btn.pressed.connect(func(): _toggle_secret(key))
		row.add_child(btn)
		_toggle_btns.append(btn)

	# Close
	var close_btn := StyledButtonScript.new()
	close_btn.text = "CLOSE"
	close_btn.pressed.connect(toggle)
	close_btn.position = Vector2(vp_w * 0.5 - 50, panel_bg.position.y + panel_h - 24)
	close_btn.size = Vector2(100, 18)
	_panel.add_child(close_btn)


func _toggle_secret(key: String) -> void:
	var current : bool = Settings.get(key)
	Settings.set(key, not current)

	# Giant and tiny are mutually exclusive
	if key == "secret_giant" and not current:
		Settings.secret_tiny = false
	elif key == "secret_tiny" and not current:
		Settings.secret_giant = false

	_update_toggles()


func _update_toggles() -> void:
	for i in SECRETS.size():
		if i >= _toggle_btns.size():
			break
		var key : String = SECRETS[i]["key"]
		var name_text : String = SECRETS[i]["name"]
		var on : bool = Settings.get(key)
		_toggle_btns[i].text = name_text + (": ON" if on else ": OFF")
