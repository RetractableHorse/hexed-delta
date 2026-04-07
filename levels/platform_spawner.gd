extends Node2D
## Procedural platform spawner for infinite runner mode.
## Difficulty scales with distance. Color palette shifts periodically.

# Platform size ranges (base values — scaled by difficulty)
const BASE_MIN_WIDTH := 50.0
const BASE_MAX_WIDTH := 120.0
const HARD_MIN_WIDTH := 25.0
const HARD_MAX_WIDTH := 60.0
const PLATFORM_HEIGHT := 8.0

# Spacing (base values — scaled by difficulty)
const BASE_MIN_GAP_X := 50.0
const BASE_MAX_GAP_X := 110.0
const HARD_MIN_GAP_X := 90.0
const HARD_MAX_GAP_X := 180.0
const BASE_GAP_Y_RANGE := 40.0
const HARD_GAP_Y_RANGE := 80.0

const MIN_Y := 50.0
const MAX_Y := 250.0

# Difficulty ramp
const DIFFICULTY_RAMP_DIST := 8000.0  # Distance over which difficulty goes 0→1

# Cleanup
const DESPAWN_MARGIN := 100.0
const MIN_CLEARANCE := 30.0

# Color palettes: [background, platform_fill, border] — dark fills, neon borders
const PALETTES := [
	[Color(0.02, 0.02, 0.05), Color(0.06, 0.08, 0.14), Color(0.0, 1.0, 0.8, 0.5)],   # Neon Teal
	[Color(0.04, 0.01, 0.06), Color(0.10, 0.05, 0.16), Color(0.8, 0.2, 1.0, 0.5)],    # Neon Purple
	[Color(0.05, 0.02, 0.01), Color(0.14, 0.08, 0.04), Color(1.0, 0.6, 0.0, 0.5)],    # Neon Amber
	[Color(0.01, 0.03, 0.05), Color(0.04, 0.10, 0.14), Color(0.1, 0.7, 1.0, 0.5)],    # Neon Blue
	[Color(0.05, 0.01, 0.02), Color(0.16, 0.04, 0.06), Color(1.0, 0.15, 0.3, 0.5)],   # Neon Red
	[Color(0.01, 0.04, 0.01), Color(0.04, 0.12, 0.06), Color(0.2, 1.0, 0.4, 0.5)],    # Neon Green
]
const PALETTE_CHANGE_DIST := 3000.0  # Distance between palette shifts
const PALETTE_TRANSITION_DIST := 500.0  # How far the transition takes

var next_spawn_x := 0.0
var last_spawn_y := 200.0
var player: CharacterBody2D
var all_players: Array[CharacterBody2D] = []
var platforms: Array[StaticBody2D] = []
var chunks: Array[Node2D] = []  # Active chunk containers
var rng := RandomNumberGenerator.new()
var total_distance := 0.0
var background: ColorRect
var _platforms_since_chunk := 0
var _total_platforms_spawned := 0
const EASY_START_COUNT := 8  # First N platforms are guaranteed easy
var _chunk_gen: Node
var is_client_mode := false  # When true, only create platforms from RPCs

# Current colors (lerped)
var current_bg_color := PALETTES[0][0]
var current_plat_color := PALETTES[0][1]
var current_border_color := PALETTES[0][2]
var current_palette_index := 0


func _ready() -> void:
	rng.randomize()
	_chunk_gen = preload("res://levels/chunk_generator.gd").new()
	add_child(_chunk_gen)


func set_players(p_players: Array[CharacterBody2D]) -> void:
	all_players = p_players


func initialize(start_x: float, start_y: float, p_player: CharacterBody2D) -> void:
	next_spawn_x = start_x
	last_spawn_y = start_y
	player = p_player
	if all_players.is_empty():
		all_players = [p_player]
	# Find the background ColorRect in the level
	var parent := get_parent()
	if parent:
		background = parent.get_node_or_null("Background") as ColorRect
	for i in range(15):
		_spawn_next_platform()


func update(camera_x: float, viewport_width: float, distance: float) -> void:
	total_distance = distance
	var right_edge := camera_x + viewport_width
	var left_edge := camera_x - DESPAWN_MARGIN

	# Spawn ahead (host only — clients receive via RPC)
	if not is_client_mode:
		while next_spawn_x < right_edge + viewport_width:
			_spawn_next_platform()

	# Despawn behind
	var i := 0
	while i < platforms.size():
		var plat := platforms[i]
		if not is_instance_valid(plat):
			platforms.remove_at(i)
			continue
		var plat_right := plat.global_position.x + BASE_MAX_WIDTH
		if plat_right < left_edge:
			plat.queue_free()
			platforms.remove_at(i)
		else:
			i += 1

	# Clean up chunks behind camera
	_cleanup_chunks(left_edge)

	# Check spike collisions (both on platforms and in chunks)
	_check_spikes()
	_check_chunk_spikes()

	# Trigger falling platforms when player stands on them
	_check_falling_platforms()

	# Update palette
	# Palette is now managed by StageManager — no longer self-cycling


func _get_difficulty() -> float:
	return clampf(total_distance / DIFFICULTY_RAMP_DIST, 0.0, 1.0)


func _spawn_next_platform() -> void:
	var d := _get_difficulty()
	_platforms_since_chunk += 1
	_total_platforms_spawned += 1

	var is_easy_start := _total_platforms_spawned <= EASY_START_COUNT

	# Every 6-10 platforms, spawn a chunk challenge (singleplayer only — chunks not synced in MP yet)
	if not is_easy_start and not is_client_mode and not multiplayer.has_multiplayer_peer():
		if d > 0.15 and _platforms_since_chunk >= rng.randi_range(6, 10):
			_spawn_chunk(d)
			_platforms_since_chunk = 0
			return

	var width: float
	var gap_x: float
	var gap_y: float

	if is_easy_start:
		# First platforms: wide, close together, nearly flat
		width = rng.randf_range(80.0, 120.0)
		gap_x = rng.randf_range(30.0, 55.0)
		gap_y = rng.randf_range(-10.0, 10.0)
	else:
		# Width shrinks with difficulty
		var min_w : float = lerpf(BASE_MIN_WIDTH, HARD_MIN_WIDTH, d)
		var max_w : float = lerpf(BASE_MAX_WIDTH, HARD_MAX_WIDTH, d)
		width = rng.randf_range(min_w, max_w)

		# Gaps widen with difficulty
		var min_gx : float = lerpf(BASE_MIN_GAP_X, HARD_MIN_GAP_X, d)
		var max_gx : float = lerpf(BASE_MAX_GAP_X, HARD_MAX_GAP_X, d)
		gap_x = rng.randf_range(min_gx, max_gx)

		# Vertical variation increases with difficulty
		var y_range : float = lerpf(BASE_GAP_Y_RANGE, HARD_GAP_Y_RANGE, d)
		gap_y = rng.randf_range(-y_range, y_range * 0.6)

	var spawn_x := next_spawn_x + gap_x
	var spawn_y := clampf(last_spawn_y + gap_y, MIN_Y, MAX_Y)

	# Never spawn on top of player — push platform below if it overlaps
	if player and is_instance_valid(player) and not multiplayer.has_multiplayer_peer():
		var plat_center_x := spawn_x + width * 0.5
		var dist_x := absf(plat_center_x - player.global_position.x)
		var player_y := player.global_position.y
		if dist_x < width * 0.5 + 16.0:
			var player_top := player_y - 24.0
			var player_bot := player_y + 4.0
			if spawn_y > player_top - MIN_CLEARANCE and spawn_y < player_bot + MIN_CLEARANCE:
				spawn_y = player_bot + MIN_CLEARANCE
				spawn_y = clampf(spawn_y, MIN_Y, MAX_Y)
		# Never block the player's jump — no platform directly above within jump reach
		if dist_x < width * 0.5 + 20.0 and spawn_y < player_y - 10.0 and spawn_y > player_y - 120.0:
			spawn_y = player_y + 10.0
			spawn_y = clampf(spawn_y, MIN_Y, MAX_Y)

	# Early platforms are always normal, no spikes, no hazards
	var plat_type := "normal"
	var has_spikes := false

	if not is_easy_start:
		# Decide platform type — more variables stack as difficulty increases
		var roll : float = rng.randf()
		var moving_chance : float = lerpf(0.0, 0.3, clampf((d - 0.2) / 0.5, 0.0, 1.0))
		var falling_chance : float = lerpf(0.0, 0.25, clampf((d - 0.3) / 0.5, 0.0, 1.0))
		var thin_chance : float = lerpf(0.0, 0.2, clampf((d - 0.1) / 0.4, 0.0, 1.0))

		if roll < moving_chance:
			plat_type = "moving"
		elif roll < moving_chance + falling_chance:
			plat_type = "falling"
		elif roll < moving_chance + falling_chance + thin_chance:
			plat_type = "thin"

		# Chance to spawn spikes (not on moving or falling platforms)
		if plat_type == "normal" or plat_type == "thin":
			var spike_chance : float = lerpf(0.0, 0.35, d)
			if d > 0.1 and rng.randf() < spike_chance and width > 35.0:
				has_spikes = true

	var pos := Vector2(spawn_x + width * 0.5, spawn_y)

	# Create the platform locally
	_place_platform(pos, width, plat_type, has_spikes)

	# In multiplayer, broadcast to clients
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_place_platform.rpc(pos, width, plat_type, has_spikes)

	next_spawn_x = spawn_x + width
	last_spawn_y = spawn_y


func _place_platform(pos: Vector2, width: float, plat_type: String, has_spikes: bool) -> void:
	var plat := _create_platform(width, plat_type)
	plat.position = pos
	add_child(plat)
	platforms.append(plat)
	if has_spikes:
		_spawn_spikes_on_platform(plat, width)


@rpc("authority", "call_remote", "reliable")
func _rpc_place_platform(pos: Vector2, width: float, plat_type: String, has_spikes: bool) -> void:
	_place_platform(pos, width, plat_type, has_spikes)


func _create_platform(width: float, type: String = "normal") -> StaticBody2D:
	var body := StaticBody2D.new()

	var height := PLATFORM_HEIGHT
	if type == "thin":
		height = 4.0

	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, height)
	var col := CollisionShape2D.new()
	col.shape = shape
	if type == "thin":
		col.one_way_collision = true
		col.one_way_collision_margin = 4.0
	body.add_child(col)

	var half_w := width * 0.5
	var half_h := height * 0.5

	# Color varies by type
	var fill_color := current_plat_color
	var border_col := current_border_color
	match type:
		"moving":
			fill_color = current_plat_color.lerp(Color(0.1, 0.3, 0.5), 0.4)
			border_col = Color(0.3, 0.6, 1.0, 0.4)
		"falling":
			fill_color = current_plat_color.lerp(Color(0.4, 0.2, 0.1), 0.4)
			border_col = Color(1.0, 0.5, 0.2, 0.4)
		"thin":
			fill_color = current_plat_color.lerp(Color(0.3, 0.1, 0.3), 0.3)
			border_col = Color(0.8, 0.3, 0.8, 0.3)

	var visual := ColorRect.new()
	visual.name = "Visual"
	visual.offset_left = -half_w
	visual.offset_top = -half_h
	visual.offset_right = half_w
	visual.offset_bottom = half_h
	visual.color = fill_color
	body.add_child(visual)

	var border := Line2D.new()
	border.name = "Border"
	border.points = PackedVector2Array([
		Vector2(-half_w, -half_h),
		Vector2(half_w, -half_h),
	])
	border.width = 1.0
	border.default_color = border_col
	body.add_child(border)

	# Type-specific behavior scripts
	body.set_meta("plat_type", type)

	if type == "moving":
		var script := GDScript.new()
		script.source_code = """extends StaticBody2D

var _origin_y := 0.0
var _amplitude := 0.0
var _speed := 0.0
var _phase := 0.0

func setup(amp: float, spd: float, phase: float) -> void:
	_amplitude = amp
	_speed = spd
	_phase = phase

func _ready() -> void:
	_origin_y = position.y

func _physics_process(delta: float) -> void:
	_phase += _speed * delta
	position.y = _origin_y + sin(_phase) * _amplitude
"""
		script.reload()
		body.set_script(script)
		body.setup(rng.randf_range(20.0, 50.0), rng.randf_range(2.0, 4.0), rng.randf_range(0.0, TAU))

	elif type == "falling":
		var script := GDScript.new()
		script.source_code = """extends StaticBody2D

var _triggered := false
var _shake_timer := 0.0
var _fall_timer := 0.0
var _origin := Vector2.ZERO
const SHAKE_TIME := 0.4
const FALL_SPEED := 300.0

func _ready() -> void:
	_origin = position
	set_physics_process(false)

func trigger_fall() -> void:
	if _triggered:
		return
	_triggered = true
	_shake_timer = SHAKE_TIME
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if _shake_timer > 0:
		_shake_timer -= delta
		position = _origin + Vector2(randf_range(-2, 2), randf_range(-1, 1))
		if _shake_timer <= 0:
			position = _origin
	else:
		position.y += FALL_SPEED * delta
		modulate.a = move_toward(modulate.a, 0.0, delta * 2.0)
		if modulate.a <= 0:
			queue_free()
"""
		script.reload()
		body.set_script(script)

	return body


func _spawn_chunk(d: float) -> void:
	var gap_x : float = rng.randf_range(40.0, 80.0)
	var chunk_x := next_spawn_x + gap_x
	# Center the chunk vertically around the last spawn Y
	var chunk_y : float = last_spawn_y - _chunk_gen.get_chunk_height() * 0.5

	var chunk : Node2D = _chunk_gen.generate_chunk(d, current_plat_color, current_border_color)
	chunk.position = Vector2(chunk_x, chunk_y)
	add_child(chunk)
	chunks.append(chunk)

	# Advance spawn position past the chunk
	next_spawn_x = chunk_x + _chunk_gen.get_chunk_width() + rng.randf_range(30.0, 60.0)


func _cleanup_chunks(left_edge: float) -> void:
	var i := 0
	while i < chunks.size():
		var chunk := chunks[i]
		if not is_instance_valid(chunk):
			chunks.remove_at(i)
			continue
		if chunk.position.x + _chunk_gen.get_chunk_width() < left_edge:
			chunk.queue_free()
			chunks.remove_at(i)
		else:
			i += 1


func _check_spikes() -> void:
	for p in all_players:
		if not is_instance_valid(p) or p.is_dead:
			continue
		for plat in platforms:
			if not is_instance_valid(plat):
				continue
			for child in plat.get_children():
				if child is Area2D and child.get_meta("is_spike", false):
					if p in child.get_overlapping_bodies():
						p.die()


func _check_falling_platforms() -> void:
	for p in all_players:
		if not is_instance_valid(p) or p.is_dead or not p.is_on_floor():
			continue
		for plat in platforms:
			if not is_instance_valid(plat):
				continue
			if plat.get_meta("plat_type", "") != "falling":
				continue
			if not plat.has_method("trigger_fall"):
				continue
			var half_w : float = 60.0
			if plat.get_child_count() > 0:
				var col := plat.get_child(0) as CollisionShape2D
				if col and col.shape is RectangleShape2D:
					half_w = col.shape.size.x * 0.5
			var dx := absf(p.global_position.x - plat.global_position.x)
			var dy := p.global_position.y - plat.global_position.y
			if dx < half_w + 4.0 and dy < 0 and dy > -20.0:
				plat.trigger_fall()


func _check_chunk_spikes() -> void:
	for p in all_players:
		if not is_instance_valid(p) or p.is_dead:
			continue
		for chunk in chunks:
			if not is_instance_valid(chunk):
				continue
			for child in chunk.get_children():
				if child is Area2D and child.get_meta("is_spike", false):
					if p in child.get_overlapping_bodies():
						p.die()


func _spawn_spikes_on_platform(plat: StaticBody2D, plat_width: float) -> void:
	var spike_w := 12.0
	var spike_h := 14.0
	var half_plat := plat_width * 0.5
	var count := rng.randi_range(1, 3)
	var safe_margin := 16.0
	var min_spacing := spike_w + 4.0  # Minimum gap between spike centers
	var available := plat_width - safe_margin * 2.0
	if available < spike_w:
		return

	# Pick non-overlapping positions
	var placed_x : Array[float] = []
	for i in count:
		var attempts := 0
		var spike_x := 0.0
		var valid := false
		while attempts < 20:
			spike_x = rng.randf_range(-half_plat + safe_margin, half_plat - safe_margin)
			valid = true
			for prev_x in placed_x:
				if absf(spike_x - prev_x) < min_spacing:
					valid = false
					break
			if valid:
				break
			attempts += 1
		if not valid:
			continue

		placed_x.append(spike_x)

		var spike := Area2D.new()
		spike.collision_layer = 0
		spike.collision_mask = 1 | 2
		spike.monitoring = true
		spike.position = Vector2(spike_x, -(PLATFORM_HEIGHT * 0.5) - spike_h * 0.5)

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

		plat.add_child(spike)
		spike.set_meta("is_spike", true)


func _update_palette() -> void:
	# Which palette are we transitioning to?
	var target_index := int(total_distance / PALETTE_CHANGE_DIST) % PALETTES.size()
	if target_index != current_palette_index:
		current_palette_index = target_index

	# How far into the transition?
	var dist_into_zone := fmod(total_distance, PALETTE_CHANGE_DIST)
	var t := clampf(dist_into_zone / PALETTE_TRANSITION_DIST, 0.0, 1.0)
	var prev_index := (current_palette_index - 1 + PALETTES.size()) % PALETTES.size()

	if t < 1.0:
		current_bg_color = PALETTES[prev_index][0].lerp(PALETTES[current_palette_index][0], t)
		current_plat_color = PALETTES[prev_index][1].lerp(PALETTES[current_palette_index][1], t)
		current_border_color = PALETTES[prev_index][2].lerp(PALETTES[current_palette_index][2], t)
	else:
		current_bg_color = PALETTES[current_palette_index][0]
		current_plat_color = PALETTES[current_palette_index][1]
		current_border_color = PALETTES[current_palette_index][2]

	# Apply to background
	if background:
		background.color = current_bg_color

	# Update existing on-screen platforms (smooth transition)
	for plat in platforms:
		if not is_instance_valid(plat):
			continue
		var vis := plat.get_node_or_null("Visual") as ColorRect
		if vis:
			vis.color = current_plat_color
		var brd := plat.get_node_or_null("Border") as Line2D
		if brd:
			brd.default_color = current_border_color
