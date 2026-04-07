extends Node
## Spelunky-style chunk generator for the auto-scroller.
## Generates small platforming challenge sections from grid templates.
## Templates are string arrays where each character = a tile type.
##
## Tile key:
##   0 = empty
##   1 = solid platform
##   2 = 50% chance platform
##   3 = 33% chance platform
##   S = spike (on top of platform below, or standalone)
##   L = long platform (connects with neighbors)
##   W = wall (full height block)
##   P = small platform (half-width)

const CELL_W := 24.0
const CELL_H := 24.0
const PLATFORM_H := 8.0

# ═══════════════════════════════════════════════════════
# TEMPLATES — each is an array of strings (rows top to bottom)
# Entry is left side, exit is right side.
# Templates are 10 wide × 6 tall = 240×144 px
# ═══════════════════════════════════════════════════════

# All templates guarantee a left→right path with jump + dash.
# Jump reaches ~3 cells up, ~3 cells across. Dash adds ~4 cells horizontal.
# Max gap: 3 cells without dash, 6 with dash.
# Row 0 = top, Row 5 = bottom. Entry left, exit right.

# --- EASY: forgiving, teaches patterns ---
const EASY_TEMPLATES := [
	# Mario stairs up
	[
		"0000000000",
		"0000000111",
		"0000001100",
		"0000110000",
		"0011000000",
		"1110000011",
	],
	# Mario stairs down
	[
		"1110000000",
		"0011000000",
		"0000110000",
		"0000001100",
		"0000000111",
		"0000000000",
	],
	# Mega Man flat with pits (wide platforms, small gaps)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"1110111011",
	],
	# Sonic loop ramp (ascending then flat)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000111111",
		"0011000000",
		"1100000000",
	],
	# Mario cloud platforms (floating, gentle hops)
	[
		"0000000000",
		"0000000000",
		"0000001100",
		"0011000000",
		"0000001100",
		"1100000011",
	],
	# Kirby wide bridge
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"1111101111",
	],
	# Celeste low shelf (run and hop over small bump)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0001110000",
		"1110001111",
	],
	# Two-tier easy (bottom path always works)
	[
		"0000000000",
		"0000000000",
		"0000220000",
		"0000000000",
		"0000000000",
		"1111001111",
	],
]

# --- MEDIUM: tighter, introduces spikes, needs awareness ---
const MEDIUM_TEMPLATES := [
	# Mega Man spike floor (hop between safe platforms)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"1100110011",
		"1SS1SS1SS1",
	],
	# Celeste dash gap (need dash or precise jump to cross)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"1110000111",
	],
	# Mario pipe room (up and over obstacles)
	[
		"0000000000",
		"0000000000",
		"0011111100",
		"0010000100",
		"0010000100",
		"1110000111",
	],
	# Donkey Kong conveyor (long flat with spike obstacles)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"S000S000S0",
		"1111111111",
	],
	# Shovel Knight bounce (ascending with tight spacing)
	[
		"0000000011",
		"0000000000",
		"0000110000",
		"0000000000",
		"0110000000",
		"1100000011",
	],
	# Castlevania stairway (consistent step pattern)
	[
		"0000000000",
		"0000000011",
		"0000000000",
		"0000110000",
		"0000000000",
		"1111000000",
	],
	# Hollow Knight gap-and-spike
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"11S0001S11",
		"1110001111",
	],
	# Rayman tiered descent
	[
		"1100000000",
		"0000000000",
		"0011000000",
		"0000000000",
		"0000110000",
		"0000001111",
	],
]

# --- HARD: precision, tight timing, spikes everywhere (always solvable) ---
const HARD_TEMPLATES := [
	# Celeste spike corridor (run through, don't stop)
	[
		"0000000000",
		"S0S0S0S0S0",
		"1111111111",
		"0000000000",
		"0000000000",
		"1111111111",
	],
	# Mega Man disappearing block pattern (50% tiles)
	[
		"0000000000",
		"0000000020",
		"0000000000",
		"0000200000",
		"0000000000",
		"1100000011",
	],
	# Super Meat Boy saw gauntlet (spike-spike-platform)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0000000000",
		"11S011S011",
		"1111011101",
	],
	# Celeste wall-kick climb
	[
		"0000000011",
		"0000000011",
		"0000110000",
		"0000110000",
		"1100000000",
		"1100000011",
	],
	# N++ single-tile hops (each tile within 2 cells of next)
	[
		"0000000000",
		"0000000010",
		"0000000000",
		"0001000100",
		"0000000000",
		"1100000011",
	],
	# Kaizo hop (tiny platforms over spike floor)
	[
		"0000000000",
		"0000000000",
		"0000000000",
		"0100010001",
		"S0S0S0S0S0",
		"1111111111",
	],
	# Spelunky arrow trap pattern (safe spots between dangers)
	[
		"0000000000",
		"0000000000",
		"11S0011S00",
		"1110011100",
		"0000000000",
		"0000001111",
	],
	# Ghosts 'n Goblins platform collapse (falling + spikes)
	[
		"0000000000",
		"0000000000",
		"0000000011",
		"0000S00000",
		"0011111100",
		"1100S00011",
	],
]

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()


## Generate a chunk as an array of nodes, positioned relative to origin.
## Returns a Node2D containing all platforms/spikes.
## entry_y is where the player enters (world Y).
func generate_chunk(difficulty: float, plat_color: Color, border_color: Color) -> Node2D:
	# Pick template from appropriate pool
	var template : Array
	if difficulty < 0.3:
		template = EASY_TEMPLATES[rng.randi() % EASY_TEMPLATES.size()]
	elif difficulty < 0.6:
		if rng.randf() < 0.4:
			template = EASY_TEMPLATES[rng.randi() % EASY_TEMPLATES.size()]
		else:
			template = MEDIUM_TEMPLATES[rng.randi() % MEDIUM_TEMPLATES.size()]
	else:
		var roll := rng.randf()
		if roll < 0.2:
			template = MEDIUM_TEMPLATES[rng.randi() % MEDIUM_TEMPLATES.size()]
		else:
			template = HARD_TEMPLATES[rng.randi() % HARD_TEMPLATES.size()]

	# Optionally flip horizontally
	if rng.randf() < 0.5:
		template = _flip_template(template)

	var chunk := Node2D.new()

	var rows : int = template.size()
	var cols : int = template[0].length()

	for row in rows:
		var row_str : String = template[row]
		for col in cols:
			var tile : String = row_str[col]
			var pos := Vector2(col * CELL_W, row * CELL_H)

			match tile:
				"1", "L":
					chunk.add_child(_make_platform(pos, CELL_W, plat_color, border_color))
				"2":
					if rng.randf() < 0.5:
						chunk.add_child(_make_platform(pos, CELL_W, plat_color, border_color))
				"3":
					if rng.randf() < 0.33:
						chunk.add_child(_make_platform(pos, CELL_W, plat_color, border_color))
				"P":
					chunk.add_child(_make_platform(pos, CELL_W * 0.5, plat_color, border_color))
				"S":
					# Only place spike if there's a platform below it
					var has_ground := false
					if row + 1 < rows:
						var below : String = template[row + 1]
						if col < below.length() and below[col] in ["1", "L", "W"]:
							has_ground = true
					if has_ground:
						chunk.add_child(_make_spike(pos))
				"W":
					chunk.add_child(_make_wall(pos, plat_color))

	return chunk


func get_chunk_width() -> float:
	return 10.0 * CELL_W


func get_chunk_height() -> float:
	return 6.0 * CELL_H


func _flip_template(template: Array) -> Array:
	var flipped : Array = []
	for row_str in template:
		var s : String = row_str
		var reversed := ""
		for i in range(s.length() - 1, -1, -1):
			reversed += s[i]
		flipped.append(reversed)
	return flipped


func _make_platform(pos: Vector2, width: float, plat_color: Color, border_color: Color) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = pos + Vector2(width * 0.5, CELL_H * 0.5)

	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, PLATFORM_H)
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)

	var half_w := width * 0.5
	var half_h := PLATFORM_H * 0.5

	var visual := ColorRect.new()
	visual.name = "Visual"
	visual.offset_left = -half_w
	visual.offset_top = -half_h
	visual.offset_right = half_w
	visual.offset_bottom = half_h
	visual.color = plat_color
	body.add_child(visual)

	var border := Line2D.new()
	border.name = "Border"
	border.points = PackedVector2Array([Vector2(-half_w, -half_h), Vector2(half_w, -half_h)])
	border.width = 1.0
	border.default_color = border_color
	body.add_child(border)

	return body


func _make_spike(pos: Vector2) -> Area2D:
	var spike_w := 12.0
	var spike_h := 14.0
	var spike := Area2D.new()
	spike.collision_layer = 0
	spike.collision_mask = 1 | 2
	spike.monitoring = true
	spike.position = pos + Vector2(CELL_W * 0.5, CELL_H * 0.5)
	spike.set_meta("is_spike", true)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(spike_w, spike_h)
	col.shape = shape
	spike.add_child(col)

	var spike_visual := Polygon2D.new()
	spike_visual.polygon = PackedVector2Array([
		Vector2(0, -spike_h * 0.5),
		Vector2(-spike_w * 0.5, spike_h * 0.5),
		Vector2(spike_w * 0.5, spike_h * 0.5),
	])
	spike_visual.color = Color(0.9, 0.2, 0.2, 0.8)
	spike.add_child(spike_visual)

	var spike_outline := Line2D.new()
	spike_outline.points = PackedVector2Array([
		Vector2(0, -spike_h * 0.5),
		Vector2(-spike_w * 0.5, spike_h * 0.5),
		Vector2(spike_w * 0.5, spike_h * 0.5),
		Vector2(0, -spike_h * 0.5),
	])
	spike_outline.width = 1.5
	spike_outline.default_color = Color(1.0, 0.3, 0.3, 0.6)
	spike.add_child(spike_outline)

	return spike


func _make_wall(pos: Vector2, plat_color: Color) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = pos + Vector2(CELL_W * 0.5, CELL_H * 0.5)

	var shape := RectangleShape2D.new()
	shape.size = Vector2(CELL_W, CELL_H)
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)

	var visual := ColorRect.new()
	visual.name = "Visual"
	visual.offset_left = -CELL_W * 0.5
	visual.offset_top = -CELL_H * 0.5
	visual.offset_right = CELL_W * 0.5
	visual.offset_bottom = CELL_H * 0.5
	visual.color = plat_color.lightened(0.1)
	body.add_child(visual)

	return body
