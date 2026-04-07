extends Node2D
## Deep machine background — parallax grids, data streams, transmissions, pulses.
## You are INSIDE the machine. Data flows everywhere.

var _cam: Camera2D

const LAYER_DATA := [
	{"rate": 0.1, "grid": 80, "color": Color(0, 0.5, 0.4, 0.04), "accent": Color(0, 0.8, 0.6, 0.08), "shapes": true},
	{"rate": 0.35, "grid": 56, "color": Color(0, 0.5, 0.45, 0.05), "accent": Color(0, 0.9, 0.7, 0.1), "shapes": true},
]

# Neon background shapes
var _neon_shapes: Array = []
const SHAPE_COUNT := 20

# Data streams — vertical columns of scrolling hex/binary
var _data_streams: Array = []
const STREAM_COUNT := 12

# Data pulses — bright dots traveling along grid lines
var _pulses: Array = []
const PULSE_COUNT := 18

# Transmission lines — connecting random points, flickering
var _transmissions: Array = []
const TRANSMISSION_COUNT := 8

# Hex values at grid nodes
var _hex_nodes: Array = []
const HEX_NODE_COUNT := 15

var _font: Font


func _ready() -> void:
	z_index = -8
	_font = ThemeDB.fallback_font

	# Neon shapes
	var neon_colors := [
		Color(0, 1, 0.9, 0.1), Color(1, 0.1, 0.5, 0.08),
		Color(0.3, 0.5, 1, 0.08), Color(1, 0.6, 0, 0.07), Color(0.7, 0.2, 1, 0.08),
	]
	for i in SHAPE_COUNT:
		_neon_shapes.append({
			"layer": randi_range(0, 1),
			"offset": Vector2(randf_range(-800, 800), randf_range(-200, 300)),
			"size": Vector2(randf_range(8, 40), randf_range(4, 20)),
			"color": neon_colors.pick_random(),
			"type": randi_range(0, 2),
		})

	# Data streams — vertical scrolling columns
	for i in STREAM_COUNT:
		_data_streams.append({
			"x_offset": randf_range(-400, 400),
			"speed": randf_range(20, 60),
			"char_count": randi_range(6, 16),
			"color": [Color(0, 0.8, 0.6, 0.06), Color(0, 0.6, 1, 0.05), Color(0.6, 0.2, 1, 0.04)].pick_random(),
			"rate": [0.1, 0.35].pick_random(),
			"spacing": randf_range(8, 14),
		})

	# Pulses — dots moving along grid lines
	for i in PULSE_COUNT:
		_pulses.append({
			"pos": Vector2(randf_range(-400, 400), randf_range(-200, 200)),
			"dir": [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP].pick_random(),
			"speed": randf_range(30, 80),
			"color": [Color(0, 1, 0.8, 0.12), Color(1, 0.3, 0.5, 0.1), Color(0.4, 0.6, 1, 0.1)].pick_random(),
			"life": randf_range(0, 5),
			"max_life": randf_range(2, 5),
			"rate": [0.1, 0.35].pick_random(),
		})

	# Transmissions — lines between points that flicker
	for i in TRANSMISSION_COUNT:
		_transmissions.append({
			"from": Vector2(randf_range(-300, 300), randf_range(-150, 150)),
			"to": Vector2(randf_range(-300, 300), randf_range(-150, 150)),
			"color": Color(0, 0.9, 0.7, 0.0),
			"timer": randf_range(0, 4),
			"interval": randf_range(2, 6),
			"rate": 0.2,
		})

	# Hex nodes — flickering values at positions
	for i in HEX_NODE_COUNT:
		_hex_nodes.append({
			"offset": Vector2(randf_range(-500, 500), randf_range(-200, 250)),
			"value": "%04X" % randi_range(0, 65535),
			"color": Color(0, 0.7, 0.5, 0.06),
			"flicker_timer": randf_range(0, 3),
			"rate": [0.1, 0.35].pick_random(),
		})


func set_camera(cam: Camera2D) -> void:
	_cam = cam


func _process(delta: float) -> void:
	if not _cam or not is_instance_valid(_cam):
		return

	# Update pulses
	for pulse in _pulses:
		pulse["life"] -= delta
		pulse["pos"] += pulse["dir"] * pulse["speed"] * delta
		if pulse["life"] <= 0:
			pulse["pos"] = Vector2(randf_range(-400, 400), randf_range(-200, 200))
			pulse["dir"] = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP].pick_random()
			pulse["speed"] = randf_range(30, 80)
			pulse["life"] = pulse["max_life"]

	# Update transmissions
	for tx in _transmissions:
		tx["timer"] -= delta
		if tx["timer"] <= 0:
			tx["timer"] = tx["interval"]
			tx["from"] = Vector2(randf_range(-300, 300), randf_range(-150, 150))
			tx["to"] = Vector2(randf_range(-300, 300), randf_range(-150, 150))

	# Update hex nodes
	for node in _hex_nodes:
		node["flicker_timer"] -= delta
		if node["flicker_timer"] <= 0:
			node["flicker_timer"] = randf_range(0.5, 3.0)
			node["value"] = "%04X" % randi_range(0, 65535)

	queue_redraw()


func _draw() -> void:
	if not _cam or not is_instance_valid(_cam):
		return

	var cam_pos := _cam.global_position
	var vp_w := 640.0
	var vp_h := 360.0
	var left := cam_pos.x - vp_w * 0.5
	var top := cam_pos.y - vp_h * 0.5
	var t := Time.get_ticks_msec() * 0.001

	# Draw grid layers
	for layer_idx in LAYER_DATA.size():
		var data : Dictionary = LAYER_DATA[layer_idx]
		var rate : float = data["rate"]
		var grid_sp : float = data["grid"]
		var line_col : Color = data["color"]
		var accent_col : Color = data["accent"]
		var offset := cam_pos * rate

		var start_x := left - fmod(left - offset.x, grid_sp) - grid_sp
		var start_y := top - fmod(top - offset.y, grid_sp) - grid_sp

		var x := start_x
		while x < left + vp_w + grid_sp:
			var grid_idx := int(round((x - offset.x) / grid_sp))
			var col := accent_col if grid_idx % 4 == 0 else line_col
			draw_line(Vector2(x, top - 20), Vector2(x, top + vp_h + 20), col, 1.0)
			x += grid_sp

		var y := start_y
		while y < top + vp_h + grid_sp:
			var grid_idx := int(round((y - offset.y) / grid_sp))
			var col := accent_col if grid_idx % 4 == 0 else line_col
			draw_line(Vector2(left - 20, y), Vector2(left + vp_w + 20, y), col, 1.0)
			y += grid_sp

		# Neon shapes
		if data.get("shapes", false):
			for shape in _neon_shapes:
				if shape["layer"] != layer_idx:
					continue
				var spos : Vector2 = shape["offset"]
				var world_x := fmod(spos.x + offset.x * 3.0, 1600.0) - 800.0 + cam_pos.x
				var world_y := spos.y + offset.y * 0.5 + cam_pos.y * (1.0 - rate)
				if world_x < left - 50 or world_x > left + vp_w + 50:
					continue
				if world_y < top - 50 or world_y > top + vp_h + 50:
					continue
				var sz : Vector2 = shape["size"]
				var scol : Color = shape["color"]
				match shape["type"]:
					0:
						var pts := PackedVector2Array([
							Vector2(world_x, world_y), Vector2(world_x + sz.x, world_y),
							Vector2(world_x + sz.x, world_y + sz.y), Vector2(world_x, world_y + sz.y),
							Vector2(world_x, world_y),
						])
						draw_polyline(pts, scol, 1.0)
					1:
						draw_line(Vector2(world_x, world_y), Vector2(world_x + sz.x, world_y), scol, 1.0)
					2:
						var cx := world_x + sz.x * 0.5
						var cy := world_y + sz.y * 0.5
						draw_line(Vector2(cx - sz.x * 0.3, cy), Vector2(cx + sz.x * 0.3, cy), scol, 1.0)
						draw_line(Vector2(cx, cy - sz.y * 0.3), Vector2(cx, cy + sz.y * 0.3), scol, 1.0)

	# Data streams — vertical scrolling hex/binary columns
	for stream in _data_streams:
		var rate : float = stream["rate"]
		var sx : float = fmod(stream["x_offset"] + cam_pos.x * rate, vp_w * 2) - vp_w + cam_pos.x
		if sx < left - 20 or sx > left + vp_w + 20:
			continue
		var scroll_y : float = t * stream["speed"]
		var spacing : float = stream["spacing"]
		var col : Color = stream["color"]
		for j in stream["char_count"]:
			var cy : float = fmod(top + j * spacing + scroll_y, vp_h + spacing * 4) + top - spacing * 2
			if cy < top - 10 or cy > top + vp_h + 10:
				continue
			# Alternate between hex chars and binary nibbles
			var ch : String
			if j % 3 == 0:
				ch = "%X" % (int(t * 7 + j * 13 + stream["x_offset"]) % 16)
			elif j % 3 == 1:
				ch = "%d%d%d%d" % [int(t + j) % 2, int(t * 2 + j) % 2, int(t * 3 + j) % 2, int(t * 4 + j) % 2]
			else:
				ch = "%02X" % (int(t * 11 + j * 7) % 256)
			# Fade based on position in stream
			var fade : float = 1.0 - float(j) / float(stream["char_count"]) * 0.6
			var draw_col := Color(col.r, col.g, col.b, col.a * fade)
			draw_string(_font, Vector2(sx, cy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, draw_col)

	# Data pulses — bright dots traveling along paths
	for pulse in _pulses:
		var rate : float = pulse["rate"]
		var px : float = pulse["pos"].x + cam_pos.x * rate
		var py : float = pulse["pos"].y + cam_pos.y * rate
		# Wrap to screen
		px = fmod(px - left, vp_w + 100) + left - 50
		py = fmod(py - top, vp_h + 100) + top - 50
		if px < left - 10 or px > left + vp_w + 10:
			continue
		if py < top - 10 or py > top + vp_h + 10:
			continue
		var pcol : Color = pulse["color"]
		var life_pct : float = pulse["life"] / pulse["max_life"]
		pcol.a *= life_pct
		# Dot + small trail
		draw_circle(Vector2(px, py), 1.5, pcol)
		var trail_dir : Vector2 = -pulse["dir"]
		draw_line(Vector2(px, py), Vector2(px + trail_dir.x * 6, py + trail_dir.y * 6),
			Color(pcol.r, pcol.g, pcol.b, pcol.a * 0.4), 1.0)

	# Transmissions — lines that flash between two points
	for tx in _transmissions:
		var rate : float = tx["rate"]
		var progress : float = 1.0 - tx["timer"] / tx["interval"]
		# Only visible in first 20% of cycle (brief flash)
		if progress > 0.2:
			continue
		var flash_alpha : float = (0.2 - progress) / 0.2 * 0.08
		var f : Vector2 = tx["from"] + cam_pos * rate
		var to : Vector2 = tx["to"] + cam_pos * rate
		# Wrap
		f.x = fmod(f.x - left, vp_w) + left
		f.y = fmod(f.y - top, vp_h) + top
		to.x = fmod(to.x - left, vp_w) + left
		to.y = fmod(to.y - top, vp_h) + top
		var tcol := Color(0, 0.9, 0.7, flash_alpha)
		# Draw as right-angle path (data bus style)
		var mid := Vector2(to.x, f.y)
		draw_line(f, mid, tcol, 1.0)
		draw_line(mid, to, tcol, 1.0)
		# Bright dot at the "packet" position
		var packet_t : float = progress / 0.2
		var packet_pos := f.lerp(mid, packet_t) if packet_t < 0.5 else mid.lerp(to, (packet_t - 0.5) * 2.0)
		draw_circle(packet_pos, 2.0, Color(0, 1, 0.8, flash_alpha * 3))

	# Hex nodes — flickering values at grid intersections
	for node in _hex_nodes:
		var rate : float = node["rate"]
		var nx : float = node["offset"].x + cam_pos.x * rate
		var ny : float = node["offset"].y + cam_pos.y * rate
		nx = fmod(nx - left, vp_w) + left
		ny = fmod(ny - top, vp_h) + top
		var ncol : Color = node["color"]
		# Brighten briefly after refresh
		if node["flicker_timer"] > node.get("_last_interval", 1.0) - 0.15:
			ncol = Color(0, 1, 0.8, 0.12)
		draw_string(_font, Vector2(nx, ny), node["value"], HORIZONTAL_ALIGNMENT_LEFT, -1, 4, ncol)
