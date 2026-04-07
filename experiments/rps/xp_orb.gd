class_name XPOrb
extends Area2D
## Tiny glowing triangle that drops from enemies. Magnetically pulled to player.

var xp_value := 1
var _color := Color(0, 1, 0.8, 0.8)
var _collected := false
var _velocity := Vector2.ZERO
var _lifetime := 8.0
var _scatter_timer := 0.35  # How long the initial scatter lasts before settling
var _settled := false
var _bob_offset := 0.0
var _rest_pos := Vector2.ZERO

const MAGNET_BASE := 40.0
const PULL_SPEED := 300.0
const COLLECT_DIST := 8.0
const SCATTER_SPEED := 120.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0  # We handle collection manually via distance

	# Visual — tiny glowing triangle with neon shader
	var size := 2.0 + xp_value * 0.5
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(0, -size), Vector2(-size * 0.6, size * 0.4), Vector2(size * 0.6, size * 0.4)
	])
	body.color = _color
	add_child(body)

	# Neon glow outline
	var outline := Line2D.new()
	outline.points = PackedVector2Array([
		Vector2(0, -size), Vector2(-size * 0.6, size * 0.4),
		Vector2(size * 0.6, size * 0.4), Vector2(0, -size)
	])
	outline.width = 1.0
	outline.default_color = Color(_color.r, _color.g, _color.b, 0.6)
	var glow_shader := load("res://shaders/digital_glow.gdshader")
	if glow_shader:
		var mat := ShaderMaterial.new()
		mat.shader = glow_shader
		mat.set_shader_parameter("glow_color", _color)
		mat.set_shader_parameter("glow_intensity", 3.0)
		mat.set_shader_parameter("pulse_speed", 6.0)
		mat.set_shader_parameter("noise_strength", 0.2)
		outline.material = mat
	add_child(outline)

	# Initial scatter velocity (burst outward from enemy death)
	_velocity = Vector2.from_angle(randf_range(0, TAU)) * randf_range(SCATTER_SPEED * 0.5, SCATTER_SPEED)
	_velocity.y -= randf_range(40, 80)  # Bias upward


func setup(value: int, color: Color) -> void:
	xp_value = value
	_color = color


func _process(delta: float) -> void:
	if _collected:
		return

	_lifetime -= delta
	if _lifetime <= 0:
		queue_free()
		return

	# Find nearest player for magnet
	var nearest := _find_nearest_player()
	var being_pulled := false

	if nearest:
		var dist := global_position.distance_to(nearest.global_position)
		var magnet_radius := MAGNET_BASE
		var tracker : Node = nearest.get("xp_tracker")
		if tracker and tracker.has_method("get_magnet_radius"):
			magnet_radius = tracker.get_magnet_radius()

		if dist < COLLECT_DIST:
			_collect(nearest)
			return
		elif dist < magnet_radius:
			# Magnetic pull — fly directly toward player, faster when closer
			being_pulled = true
			_settled = true
			var pull_strength : float = (1.0 - dist / magnet_radius) * PULL_SPEED + 80.0
			global_position = global_position.move_toward(nearest.global_position, pull_strength * delta)

	if not being_pulled:
		# Scatter phase — burst outward then settle
		if not _settled:
			_scatter_timer -= delta
			_velocity = _velocity.move_toward(Vector2.ZERO, 300.0 * delta)
			global_position += _velocity * delta
			if _scatter_timer <= 0:
				_settled = true
				_rest_pos = global_position
				_bob_offset = randf_range(0, TAU)
		else:
			# Settled — gentle bob in place
			global_position.y = _rest_pos.y + sin(Time.get_ticks_msec() * 0.004 + _bob_offset) * 2.0


func _collect(player: Node2D) -> void:
	_collected = true
	var tracker : Node = player.get("xp_tracker")
	if tracker and tracker.has_method("add_xp"):
		tracker.add_xp(xp_value)

	# Neon pop VFX — expanding ring + sparks
	var parent := get_parent()
	if parent:
		# Ring burst
		var ring := Line2D.new()
		var ring_pts := PackedVector2Array()
		for j in 12:
			var angle := TAU / 12.0 * j
			ring_pts.append(Vector2(cos(angle), sin(angle)) * 2.0)
		ring_pts.append(ring_pts[0])
		ring.points = ring_pts
		ring.width = 1.0
		ring.default_color = _color
		ring.global_position = global_position
		ring.z_index = 5
		parent.add_child(ring)
		var rtw := ring.create_tween()
		rtw.set_parallel(true)
		rtw.tween_property(ring, "scale", Vector2(3, 3), 0.12).set_ease(Tween.EASE_OUT)
		rtw.tween_property(ring, "modulate:a", 0.0, 0.1).set_delay(0.02)
		rtw.chain().tween_callback(ring.queue_free)
		# Tiny sparks
		for j in 3:
			var spark := Polygon2D.new()
			spark.polygon = PackedVector2Array([Vector2(-1, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(-1, 0.5)])
			spark.color = _color.lightened(0.3)
			spark.global_position = global_position
			spark.z_index = 5
			parent.add_child(spark)
			var sdir := Vector2.from_angle(randf_range(0, TAU))
			var stw := spark.create_tween()
			stw.set_parallel(true)
			stw.tween_property(spark, "position", spark.position + sdir * 15, 0.12)
			stw.tween_property(spark, "modulate:a", 0.0, 0.1)
			stw.chain().tween_callback(spark.queue_free)

	queue_free()


func _find_nearest_player() -> Node2D:
	var parent := get_parent()
	if not parent:
		return null
	var best : Node2D = null
	var best_dist := 9999.0
	for child in parent.get_children():
		if child is CharacterBody2D and not child.get("is_dead"):
			var d := global_position.distance_to(child.global_position)
			if d < best_dist:
				best_dist = d
				best = child
	return best
