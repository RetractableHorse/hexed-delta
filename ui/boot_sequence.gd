extends Control
## Terminal boot sequence — you're being pulled into the machine.
## Plays once on game launch, then transitions to title screen.

var _bg: ColorRect
var _text_label: RichTextLabel
var _cursor_label: Label
var _triangle_visual: Node2D
var _scanline_overlay: Control
var _glitch_transition: CanvasLayer

var _lines: Array[Dictionary] = []  # {text, delay, color, glitch}
var _current_line := 0
var _char_index := 0
var _char_timer := 0.0
var _displayed_text := ""
var _phase := 0  # 0=typing, 1=triangle materialize, 2=transition
var _phase_timer := 0.0
var _boot_complete := false
var _cursor_visible := true
var _cursor_timer := 0.0
var _flicker_timer := 0.0

const CHAR_SPEED := 0.008  # Seconds per character
const FAST_SPEED := 0.002  # Fast lines
const LINE_PAUSE := 0.08   # Pause between lines

var _vp_w := 640.0
var _vp_h := 360.0


func _ready() -> void:
	_vp_w = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	_vp_h = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	# Black background
	_bg = ColorRect.new()
	_bg.color = Color(0.01, 0.01, 0.02)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	# Terminal text
	var terminal_font := load("res://fonts/windows_command_prompt.ttf")
	_text_label = RichTextLabel.new()
	_text_label.bbcode_enabled = true
	_text_label.position = Vector2(30, 20)
	_text_label.size = Vector2(_vp_w - 60, _vp_h - 40)
	if terminal_font:
		_text_label.add_theme_font_override("normal_font", terminal_font)
	_text_label.add_theme_font_size_override("normal_font_size", 8)
	_text_label.add_theme_color_override("default_color", Color(0, 0.8, 0.6))
	_text_label.scroll_following = true
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text_label)

	# Blinking cursor
	_cursor_label = Label.new()
	_cursor_label.text = "_"
	if terminal_font:
		_cursor_label.add_theme_font_override("font", terminal_font)
	_cursor_label.add_theme_font_size_override("font_size", 8)
	_cursor_label.add_theme_color_override("font_color", Color(0, 0.9, 0.8))
	_cursor_label.position = Vector2(30, 20)
	_cursor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cursor_label)

	# Triangle visual (hidden until materialize phase)
	_triangle_visual = Node2D.new()
	_triangle_visual.position = Vector2(_vp_w * 0.5, _vp_h * 0.55)
	_triangle_visual.visible = false
	add_child(_triangle_visual)

	# Scanline overlay
	_scanline_overlay = Control.new()
	_scanline_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scanline_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scanline_overlay.draw.connect(_draw_scanlines)
	add_child(_scanline_overlay)

	# Glitch transition
	_glitch_transition = preload("res://ui/glitch_transition.gd").new()
	add_child(_glitch_transition)

	# Build the boot log
	_build_boot_lines()
	_phase = 0


func _build_boot_lines() -> void:
	var c := "[color=#00cc99]"
	var w := "[color=#cccc33]"
	var r := "[color=#cc3333]"
	var d := "[color=#336655]"
	var bright := "[color=#00ffcc]"
	var e := "[/color]"

	_lines = [
		{"text": d + "BIOS v0.7.3 - HEXED SYSTEMS" + e, "speed": FAST_SPEED, "pause": 0.05},
		{"text": d + "MEM CHECK: 65536K .. OK" + e, "speed": FAST_SPEED, "pause": 0.05},
		{"text": d + "DISK 0: GEOMETRY_ENGINE.HEX" + e, "speed": FAST_SPEED, "pause": 0.1},
		{"text": c + "HEXED DELTA SYSTEM v2.2" + e, "speed": CHAR_SPEED, "pause": 0.15},
		{"text": c + "  > Triangle core:  " + bright + "ONLINE" + e + e, "speed": FAST_SPEED, "pause": 0.05},
		{"text": c + "  > Physics:        " + bright + "ACTIVE" + e + e, "speed": FAST_SPEED, "pause": 0.1},
		{"text": r + "  !! CIRCLE THREAT: MAXIMUM" + e, "speed": CHAR_SPEED, "pause": 0.15, "glitch": true},
		{"text": c + "RPS Protocol: " + w + "LOADED" + e + e, "speed": FAST_SPEED, "pause": 0.1},
		{"text": bright + "> NEURAL LINK ESTABLISHED" + e, "speed": CHAR_SPEED, "pause": 0.15},
		{"text": bright + "> YOU ARE THE TRIANGLE" + e, "speed": 0.02, "pause": 0.3, "glitch": true},
		{"text": bright + "> ENTERING THE MACHINE..." + e, "speed": 0.02, "pause": 0.2, "glitch": true},
	]


func _process(delta: float) -> void:
	# Skip on any input
	if _phase < 2 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("pause")):
		_start_transition()
		return

	# Hide cursor once typing starts
	if _phase == 0 and _current_line > 0:
		_cursor_label.visible = false
	elif _phase >= 1:
		_cursor_label.visible = false

	# Screen flicker
	_flicker_timer += delta
	if _flicker_timer >= randf_range(2.0, 5.0):
		_flicker_timer = 0.0
		_do_flicker()

	match _phase:
		0:
			_process_typing(delta)
		1:
			_process_materialize(delta)
		2:
			pass  # transitioning


func _process_typing(delta: float) -> void:
	if _current_line >= _lines.size():
		_phase = 1
		_phase_timer = 0.0
		return

	var line_data := _lines[_current_line]
	var full_text : String = line_data["text"]
	var spd : float = line_data.get("speed", CHAR_SPEED)
	var should_glitch : bool = line_data.get("glitch", false)
	var plain := _strip_bbcode(full_text)

	if spd <= 0 or plain.length() == 0:
		# Empty/instant line — just pause
		_phase_timer += delta
		if _phase_timer >= line_data.get("pause", 0.2):
			_displayed_text += full_text + "\n"
			_text_label.text = _displayed_text
			_current_line += 1
			_char_index = 0
			_phase_timer = 0.0
		return

	if _char_index < plain.length():
		_char_timer += delta
		if _char_timer >= spd:
			_char_timer = 0.0
			_char_index += 1
			# Show all text, use visible_characters to reveal (counts non-BBCode chars)
			_text_label.text = _displayed_text + full_text
			var prev_visible := _strip_bbcode(_displayed_text).length()
			_text_label.visible_characters = prev_visible + _char_index

			if should_glitch and randi() % 5 == 0:
				_do_glitch_flash()
	else:
		# Line fully revealed — pause then advance
		_phase_timer += delta
		if _phase_timer >= line_data.get("pause", LINE_PAUSE):
			_displayed_text += full_text + "\n"
			_text_label.text = _displayed_text
			_text_label.visible_characters = -1
			_current_line += 1
			_char_index = 0
			_phase_timer = 0.0


func _process_materialize(delta: float) -> void:
	_phase_timer += delta

	if not _triangle_visual.visible:
		_triangle_visual.visible = true
		_text_label.visible = false
		_cursor_label.visible = false
		_build_triangle()

	# Triangle materializes from static
	if _phase_timer < 0.6:
		# Glitchy formation — scale and alpha
		var t := _phase_timer / 0.6
		_triangle_visual.scale = Vector2(t * 1.2, t * 1.2)
		_triangle_visual.modulate.a = t
		# Random offset jitter decreasing over time
		var jitter := (1.0 - t) * 8.0
		_triangle_visual.position = Vector2(_vp_w * 0.5 + randf_range(-jitter, jitter), _vp_h * 0.55 + randf_range(-jitter, jitter))
	elif _phase_timer < 1.0:
		_triangle_visual.scale = Vector2(1.2, 1.2)
		_triangle_visual.modulate.a = 1.0
		_triangle_visual.position = Vector2(_vp_w * 0.5, _vp_h * 0.55)
	else:
		_start_transition()


func _start_transition() -> void:
	if _phase == 2:
		return
	_phase = 2
	_glitch_transition.glitch_in(func():
		get_tree().change_scene_to_file("res://ui/title_screen.tscn")
	, 0.4)


func _build_triangle() -> void:
	# The player triangle — big, centered, glowing
	var size := 40.0
	var pts := PackedVector2Array([Vector2(0, -size), Vector2(-size * 0.6, size * 0.3), Vector2(size * 0.6, size * 0.3)])

	var body := Polygon2D.new()
	body.polygon = pts
	body.color = Color(0, 0.9, 0.8, 0.8)
	_triangle_visual.add_child(body)

	var outline := Line2D.new()
	var ol_pts := pts.duplicate()
	ol_pts.append(ol_pts[0])
	outline.points = ol_pts
	outline.width = 2.0
	outline.default_color = Color(0, 1, 0.9, 1.0)
	var glow_shader := load("res://shaders/digital_glow.gdshader")
	if glow_shader:
		var mat := ShaderMaterial.new()
		mat.shader = glow_shader
		mat.set_shader_parameter("glow_color", Color(0, 0.9, 0.8))
		mat.set_shader_parameter("glow_intensity", 3.0)
		mat.set_shader_parameter("pulse_speed", 4.0)
		outline.material = mat
	_triangle_visual.add_child(outline)

	# Static/noise particles around the triangle during formation
	for i in 20:
		var p := Polygon2D.new()
		var s := randf_range(1, 3)
		p.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
		p.color = Color(0, randf_range(0.5, 1.0), randf_range(0.5, 0.9), 0.4)
		p.position = Vector2(randf_range(-50, 50), randf_range(-50, 30))
		_triangle_visual.add_child(p)
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + Vector2(randf_range(-20, 20), randf_range(-30, -10)), 1.2)
		tw.tween_property(p, "modulate:a", 0.0, 0.8).set_delay(0.4)
		tw.chain().tween_callback(p.queue_free)


func _do_flicker() -> void:
	_bg.color = Color(0.04, 0.04, 0.06)
	var tw := create_tween()
	tw.tween_property(_bg, "color", Color(0.01, 0.01, 0.02), 0.05)


func _do_glitch_flash() -> void:
	_bg.color = Color(0, 0.15, 0.1)
	var tw := create_tween()
	tw.tween_property(_bg, "color", Color(0.01, 0.01, 0.02), 0.03)


func _draw_scanlines() -> void:
	for y in range(0, int(_vp_h), 2):
		_scanline_overlay.draw_line(
			Vector2(0, y), Vector2(_vp_w, y),
			Color(0, 0, 0, 0.08), 1.0
		)


func _strip_bbcode(text: String) -> String:
	var result := ""
	var in_tag := false
	for ch in text:
		if ch == "[":
			in_tag = true
		elif ch == "]":
			in_tag = false
		elif not in_tag:
			result += ch
	return result
