extends PlayerState


func enter() -> void:
	player.velocity = Vector2.ZERO
	_digital_death()
	# Only rumble for the local player
	if not player.multiplayer.has_multiplayer_peer() or player.is_multiplayer_authority():
		player.rumble(0.5, 1.0, 0.4)


func _digital_death() -> void:
	player.visual.visible = false

	if player.sfx_death:
		Audio.play_sfx(player.sfx_death)

	var cam := player.get_node_or_null("Camera2D")
	if cam and cam.has_method("shake"):
		cam.shake(14.0, 0.6)

	var pos := player.global_position
	var parent := player.get_parent()

	# === GLITCH RECTANGLES — digital corruption burst ===
	var glitch_colors := [
		Color(0, 1, 0.8, 0.9), Color(1, 0, 0.4, 0.8),
		Color(0, 0.5, 1, 0.7), Color(1, 1, 0, 0.6),
		Color(1, 0, 0, 0.8), Color(0, 1, 0.3, 0.7),
	]
	for i in range(25):
		var rect := Polygon2D.new()
		var w := randf_range(2, 20)
		var h := randf_range(1, 4)
		rect.polygon = PackedVector2Array([
			Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)
		])
		rect.color = glitch_colors[i % glitch_colors.size()]
		rect.global_position = pos + Vector2(randf_range(-6, 6), randf_range(-12, 6))
		rect.z_index = 10
		parent.add_child(rect)

		# Scatter horizontally like corrupted scan lines
		var dir := Vector2(randf_range(-1, 1), randf_range(-0.3, 0.3)).normalized()
		var spd := randf_range(100, 350)
		var life := randf_range(0.3, 0.7)
		var tw := rect.create_tween()
		tw.set_parallel(true)
		tw.tween_property(rect, "position:x", rect.position.x + dir.x * spd * life, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(rect, "position:y", rect.position.y + dir.y * spd * life * 0.3, life)
		tw.tween_property(rect, "scale:x", 0.0, life * 0.8).set_delay(life * 0.2).set_ease(Tween.EASE_IN)
		tw.tween_property(rect, "modulate:a", 0.0, life * 0.5).set_delay(life * 0.5)
		tw.chain().tween_callback(rect.queue_free)

	# === TRIANGLE SHARDS — the actual body fragments ===
	var tri_colors := [player.player_color, player.outline_color, player.player_color.darkened(0.3)]
	for i in range(10):
		var shard := Polygon2D.new()
		var s := randf_range(3, 7)
		shard.polygon = PackedVector2Array([
			Vector2(0, -s), Vector2(-s * 0.6, s * 0.5), Vector2(s * 0.6, s * 0.5)
		])
		shard.color = tri_colors[i % tri_colors.size()]
		shard.global_position = pos + Vector2(randf_range(-3, 3), randf_range(-6, 3))
		shard.z_index = 11
		parent.add_child(shard)

		var dir := Vector2.from_angle(TAU * i / 10.0 + randf_range(-0.4, 0.4))
		var spd := randf_range(120, 300)
		var life := randf_range(0.5, 1.0)
		var tw := shard.create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + dir * spd * life * 0.4, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "position:y", shard.position.y + 80, life).set_ease(Tween.EASE_IN).set_delay(life * 0.3)
		tw.tween_property(shard, "rotation", randf_range(-TAU * 4, TAU * 4), life)
		tw.tween_property(shard, "scale", Vector2(0.02, 0.02), life * 0.7).set_ease(Tween.EASE_IN).set_delay(life * 0.3)
		tw.tween_property(shard, "modulate:a", 0.0, life * 0.3).set_delay(life * 0.7)
		tw.chain().tween_callback(shard.queue_free)

	# === PIXEL SCATTER — tiny 1-2px squares like data fragments ===
	for i in range(30):
		var px := Polygon2D.new()
		var s := randf_range(0.5, 1.5)
		px.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
		px.color = Color(randf_range(0, 1), randf_range(0.5, 1), randf_range(0.5, 1), 0.8)
		px.global_position = pos + Vector2(randf_range(-4, 4), randf_range(-10, 4))
		px.z_index = 12
		parent.add_child(px)

		var dir := Vector2.from_angle(randf_range(0, TAU))
		var spd := randf_range(40, 200)
		var life := randf_range(0.4, 0.9)
		var tw := px.create_tween()
		tw.set_parallel(true)
		tw.tween_property(px, "position", px.position + dir * spd * life, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(px, "modulate:a", 0.0, life * 0.4).set_delay(life * 0.6)
		tw.chain().tween_callback(px.queue_free)

	# === GLITCH FLASH — rapid color flicker, not just white ===
	var flash := ColorRect.new()
	flash.color = Color(0, 1, 0.8, 0.8)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var canvas := CanvasLayer.new()
	canvas.layer = 80
	canvas.add_child(flash)
	parent.add_child(canvas)
	var flash_tw := canvas.create_tween()
	# Cyan flash
	flash_tw.tween_property(flash, "color", Color(1, 0, 0.5, 0.6), 0.05)
	# Magenta
	flash_tw.tween_property(flash, "color", Color(0, 0.8, 1, 0.4), 0.05)
	# Cyan again
	flash_tw.tween_property(flash, "color", Color(0, 1, 0.5, 0.2), 0.05)
	# Fade
	flash_tw.tween_property(flash, "color:a", 0.0, 0.3).set_ease(Tween.EASE_OUT)
	flash_tw.tween_callback(canvas.queue_free)

	# === SHOCKWAVE RING — digital hex shape ===
	var ring := _create_hex_ring()
	ring.global_position = pos
	ring.z_index = 11
	parent.add_child(ring)
	var ring_tw := ring.create_tween()
	ring_tw.set_parallel(true)
	ring_tw.tween_property(ring, "scale", Vector2(10, 10), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	ring_tw.tween_property(ring, "modulate:a", 0.0, 0.3).set_delay(0.05)
	ring_tw.chain().tween_callback(ring.queue_free)


func _create_hex_ring() -> Line2D:
	# Hexagonal ring — more digital than a circle
	var ring := Line2D.new()
	var points := PackedVector2Array()
	var segments := 6
	for i in segments + 1:
		var angle := TAU * i / segments
		points.append(Vector2(cos(angle), sin(angle)) * 6.0)
	ring.points = points
	ring.width = 2.0
	ring.default_color = Color(0, 1, 0.8, 0.9)
	return ring


func physics(_delta: float) -> void:
	pass
