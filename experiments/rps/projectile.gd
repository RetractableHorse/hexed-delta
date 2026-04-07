class_name RPSProjectile
extends Area2D
## Weapon projectile — supports pierce, homing, and blast radius from upgrades.

var weapon_type: RPS.WeaponType = RPS.WeaponType.ROCK
var direction := Vector2.RIGHT
var speed := RPS.PROJECTILE_SPEED
var _lifetime := 2.0

# Upgrade-driven properties (set by combat.gd before adding to scene)
var pierce_count := 0
var has_homing := false
var blast_radius_val := 0.0

var _pierced := 0  # How many enemies we've already passed through


func _ready() -> void:
	collision_layer = 2
	collision_mask = 4

	var shape := CircleShape2D.new()
	shape.radius = 4.0
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	var icon := RPSIcon.new()
	icon.type = weapon_type
	icon.icon_size = 4.0
	add_child(icon)

	var trail := Line2D.new()
	trail.points = PackedVector2Array([Vector2.ZERO, -direction * 8])
	trail.width = 2.0
	trail.default_color = RPS.get_color(weapon_type)
	trail.default_color.a = 0.5
	add_child(trail)

	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	# Homing — gently curve toward nearest enemy
	if has_homing:
		var nearest := _find_nearest_enemy()
		if nearest:
			var desired := global_position.direction_to(nearest.global_position)
			direction = direction.lerp(desired, 3.0 * delta).normalized()

	position += direction * speed * delta
	_lifetime -= delta
	if _lifetime <= 0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if not area.has_method("hit"):
		return
	var did_hit : bool = area.hit(weapon_type)
	if did_hit:
		_impact_vfx(RPS.get_color(weapon_type))

		# Blast radius — damage nearby enemies too
		if blast_radius_val > 0:
			_do_blast(area)

		# Pierce — don't die, keep going
		if _pierced < pierce_count:
			_pierced += 1
			return  # Don't queue_free, keep flying
		queue_free()
	else:
		_fizzle_vfx()
		queue_free()


func _do_blast(hit_enemy: Area2D) -> void:
	for node in get_tree().get_nodes_in_group("rps_enemy"):
		if node == hit_enemy or not node is Area2D:
			continue
		if not node.has_method("hit"):
			continue
		if global_position.distance_to(node.global_position) < blast_radius_val:
			node.hit(weapon_type)
			# Small blast ring at the affected enemy
			_impact_vfx_at(node.global_position, RPS.get_color(weapon_type).darkened(0.2))


func _find_nearest_enemy() -> Area2D:
	var best : Area2D = null
	var best_dist := 200.0  # Max homing range
	for node in get_tree().get_nodes_in_group("rps_enemy"):
		if node is Area2D:
			var d := global_position.distance_to(node.global_position)
			if d < best_dist:
				best_dist = d
				best = node
	return best


func _impact_vfx(color: Color) -> void:
	_impact_vfx_at(global_position, color)


func _impact_vfx_at(pos: Vector2, color: Color) -> void:
	var parent := get_parent()
	if not parent:
		return

	var ring := Line2D.new()
	var ring_pts := PackedVector2Array()
	for i in 16:
		var angle := TAU / 16.0 * i
		ring_pts.append(Vector2(cos(angle), sin(angle)) * 3.0)
	ring_pts.append(ring_pts[0])
	ring.points = ring_pts
	ring.width = 1.5
	ring.default_color = color
	ring.global_position = pos
	ring.z_index = 6
	parent.add_child(ring)
	var rtw := ring.create_tween()
	rtw.set_parallel(true)
	rtw.tween_property(ring, "scale", Vector2(5, 5), 0.15).set_ease(Tween.EASE_OUT)
	rtw.tween_property(ring, "modulate:a", 0.0, 0.12).set_delay(0.03)
	rtw.chain().tween_callback(ring.queue_free)

	for i in 6:
		var p := Polygon2D.new()
		var s := randf_range(1, 3)
		p.polygon = PackedVector2Array([Vector2(-s, -0.5), Vector2(s, -0.5), Vector2(s, 0.5), Vector2(-s, 0.5)])
		p.color = color.lerp(Color.WHITE, 0.3)
		p.global_position = pos
		p.z_index = 5
		parent.add_child(p)
		var dir := Vector2.from_angle(randf_range(0, TAU))
		var life := randf_range(0.15, 0.3)
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + dir * 50 * life, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, life * 0.8)
		tw.chain().tween_callback(p.queue_free)


func _fizzle_vfx() -> void:
	var parent := get_parent()
	if not parent:
		return
	for i in 3:
		var p := Polygon2D.new()
		var s := randf_range(1, 2)
		p.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
		p.color = Color(0.5, 0.5, 0.5, 0.6)
		p.global_position = global_position
		p.z_index = 5
		parent.add_child(p)
		var dir := Vector2.from_angle(randf_range(0, TAU))
		var life := 0.2
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + dir * 20 * life, life)
		tw.tween_property(p, "modulate:a", 0.0, life)
		tw.chain().tween_callback(p.queue_free)
