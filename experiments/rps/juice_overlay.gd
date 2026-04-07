extends CanvasLayer
## Neon atmosphere overlay — bloom shader, ambient particles, speed lines.
## Hong Kong neon + computer terminal aesthetic.

var _particles: Control
var _speed_lines: Control
var _bloom_rect: ColorRect
var _player: CharacterBody2D

var _ambient_dots: Array = []
var _speed_line_alpha := 0.0

const AMBIENT_COUNT := 40
const SPEED_LINE_THRESHOLD := 150.0

# Neon particle colors — vibrant, saturated
const NEON_COLORS := [
	Color(0, 1, 0.9, 0.2),    # Cyan
	Color(1, 0.1, 0.5, 0.15), # Hot pink
	Color(0.3, 0.5, 1, 0.15), # Electric blue
	Color(0, 1, 0.4, 0.12),   # Neon green
	Color(1, 0.6, 0, 0.1),    # Amber
	Color(0.7, 0.2, 1, 0.12), # Purple
]


func _ready() -> void:
	layer = 40

	# Ambient neon particles
	_particles = Control.new()
	_particles.set_anchors_preset(Control.PRESET_FULL_RECT)
	_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_particles.draw.connect(_draw_particles)
	add_child(_particles)

	# Speed lines
	_speed_lines = Control.new()
	_speed_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_lines.draw.connect(_draw_speed_lines)
	add_child(_speed_lines)

	# Seed particles
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	for i in AMBIENT_COUNT:
		_ambient_dots.append({
			"pos": Vector2(randf_range(0, vp_w), randf_range(0, vp_h)),
			"vel": Vector2(randf_range(-6, -1), randf_range(-2, 2)),
			"life": randf_range(0, 1),
			"color": NEON_COLORS.pick_random(),
			"size": randf_range(0.5, 2.5),
		})


func set_player(p: CharacterBody2D) -> void:
	_player = p


func enable_bloom() -> void:
	# Neon bloom post-process — applied on a higher layer
	var bloom_layer := CanvasLayer.new()
	bloom_layer.layer = 90
	add_child(bloom_layer)

	_bloom_rect = ColorRect.new()
	_bloom_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bloom_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bloom_shader := load("res://shaders/neon_bloom.gdshader")
	if bloom_shader:
		var mat := ShaderMaterial.new()
		mat.shader = bloom_shader
		mat.set_shader_parameter("bloom_threshold", 0.35)
		mat.set_shader_parameter("bloom_intensity", 0.7)
		mat.set_shader_parameter("bloom_spread", 2.5)
		_bloom_rect.material = mat
	bloom_layer.add_child(_bloom_rect)


func _process(delta: float) -> void:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	for dot in _ambient_dots:
		dot["pos"] += dot["vel"] * delta * 60.0
		dot["life"] -= delta * 0.25
		if dot["life"] <= 0 or dot["pos"].x < -10:
			dot["pos"] = Vector2(vp_w + 10, randf_range(0, vp_h))
			dot["vel"] = Vector2(randf_range(-6, -1), randf_range(-2, 2))
			dot["life"] = 1.0
			dot["size"] = randf_range(0.5, 2.5)
			dot["color"] = NEON_COLORS.pick_random()
	_particles.queue_redraw()

	var target_alpha := 0.0
	if _player and is_instance_valid(_player) and not _player.is_dead:
		var spd := absf(_player.velocity.x)
		if spd > SPEED_LINE_THRESHOLD:
			target_alpha = clampf((spd - SPEED_LINE_THRESHOLD) / 200.0, 0.0, 0.5)
	_speed_line_alpha = move_toward(_speed_line_alpha, target_alpha, delta * 3.0)
	_speed_lines.queue_redraw()


func _draw_particles() -> void:
	for dot in _ambient_dots:
		var alpha : float = dot["life"] * dot["color"].a
		var c := Color(dot["color"].r, dot["color"].g, dot["color"].b, alpha)
		var s : float = dot["size"]
		# Mix of squares and small lines for variety
		if s > 1.5:
			_particles.draw_rect(Rect2(dot["pos"], Vector2(s, s * 0.3)), c)
		else:
			_particles.draw_rect(Rect2(dot["pos"], Vector2(s, s)), c)


func _draw_speed_lines() -> void:
	if _speed_line_alpha < 0.01:
		return
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	# Neon-colored speed lines
	var line_colors := [Color(0, 1, 0.9), Color(1, 0.1, 0.5), Color(0.3, 0.5, 1)]
	for i in 14:
		var y := fmod(float(i) / 14.0 * vp_h + Time.get_ticks_msec() * 0.3, vp_h)
		var length := randf_range(50, 140)
		var x := randf_range(0, vp_w - length)
		var c : Color = line_colors[i % line_colors.size()]
		c.a = _speed_line_alpha * randf_range(0.2, 0.8)
		_speed_lines.draw_line(Vector2(x, y), Vector2(x + length, y), c, 0.5)
