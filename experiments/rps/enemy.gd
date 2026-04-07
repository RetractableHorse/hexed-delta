class_name RPSEnemy
extends Area2D
## Stationary enemy that blocks a platform. Has an RPS type displayed overhead.
## Contact with player = death. Killed by matching weapon projectile.

signal died(enemy: RPSEnemy)

@export var type: RPS.WeaponType = RPS.WeaponType.ROCK
var hp_bonus := 0  # Extra HP from stage scaling

var _body: Polygon2D
var _outline: Line2D
var _icon: RPSIcon
var _eye: Node2D
var _teeth: Node2D
var _aura_particles: Array[Polygon2D] = []
var _dead := false
var _hp := 1
var _max_hp := 1
var _hit_flash := 0.0
var _actual_radius := 10.0

# Visual config
const BODY_SIZE := 10.0
const ICON_OFFSET := Vector2(0, -22)
const HP_MIN := 1
const HP_MAX := 6

# Damage values per matchup
const DMG_ADVANTAGE := 2
const DMG_NEUTRAL := 1


func _ready() -> void:
	collision_layer = 4  # Enemy layer
	collision_mask = 1   # Detect player for contact damage
	add_to_group("rps_enemy")

	# Collision shape — circular
	var shape := CircleShape2D.new()
	shape.radius = BODY_SIZE
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	body_entered.connect(_on_body_entered)

	# Random HP — higher HP = bigger enemy. Stage bonus makes later enemies tougher.
	_max_hp = randi_range(HP_MIN, HP_MAX) + hp_bonus
	_hp = _max_hp
	var size_mult : float = 1.0 + (_max_hp - 1) * 0.15
	_actual_radius = BODY_SIZE * size_mult
	shape.radius = _actual_radius

	var color := RPS.get_color(type)
	var dark_color := color.darkened(0.4)

	# Body
	_body = Polygon2D.new()
	_body.polygon = _make_circle(_actual_radius)
	_body.color = color
	add_child(_body)

	# Teeth ring — small triangles pointing outward, menacing
	_teeth = Node2D.new()
	var tooth_count := 8 + _max_hp * 2
	for i in tooth_count:
		var angle := TAU / tooth_count * i
		var tooth := Polygon2D.new()
		var t_size := _actual_radius * 0.25
		tooth.polygon = PackedVector2Array([
			Vector2(0, -t_size * 0.4),
			Vector2(t_size, 0),
			Vector2(0, t_size * 0.4),
		])
		tooth.color = dark_color
		tooth.position = Vector2(cos(angle), sin(angle)) * _actual_radius
		tooth.rotation = angle
		_teeth.add_child(tooth)
	add_child(_teeth)

	# Outline with glow
	_outline = Line2D.new()
	var pts := _body.polygon.duplicate()
	pts.append(pts[0])
	_outline.points = pts
	_outline.width = 1.5 + (_max_hp - 1) * 0.2
	_outline.default_color = color.lightened(0.3)
	var glow_shader := load("res://shaders/digital_glow.gdshader")
	if glow_shader:
		var mat := ShaderMaterial.new()
		mat.shader = glow_shader
		mat.set_shader_parameter("glow_color", color)
		mat.set_shader_parameter("glow_intensity", 2.5 + _max_hp * 0.4)
		mat.set_shader_parameter("pulse_speed", 3.5)
		mat.set_shader_parameter("noise_strength", 0.12)
		_outline.material = mat
	add_child(_outline)

	# Angry eye — vertical slit that tracks the player
	_eye = Node2D.new()
	# Eye white (small circle)
	var eye_bg := Polygon2D.new()
	eye_bg.polygon = _make_circle(_actual_radius * 0.35)
	eye_bg.color = Color(0.05, 0.05, 0.08, 0.9)
	_eye.add_child(eye_bg)
	# Pupil slit
	var slit := Polygon2D.new()
	var slit_h := _actual_radius * 0.5
	var slit_w := _actual_radius * 0.1
	slit.polygon = PackedVector2Array([
		Vector2(0, -slit_h), Vector2(slit_w, -slit_h * 0.3),
		Vector2(slit_w, slit_h * 0.3), Vector2(0, slit_h),
		Vector2(-slit_w, slit_h * 0.3), Vector2(-slit_w, -slit_h * 0.3),
	])
	slit.color = color.lightened(0.5)
	slit.name = "Pupil"
	_eye.add_child(slit)
	add_child(_eye)

	# Dark aura particles — orbiting squares
	for i in (3 + _max_hp):
		var particle := Polygon2D.new()
		var s := randf_range(1.0, 2.5)
		particle.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
		particle.color = Color(dark_color.r, dark_color.g, dark_color.b, 0.4)
		particle.z_index = -1
		add_child(particle)
		_aura_particles.append(particle)

	# RPS icon overhead
	_icon = RPSIcon.new()
	_icon.type = type
	_icon.icon_size = 7.0 + (_max_hp - 1) * 0.5
	_icon.position = Vector2(0, -(_actual_radius + 12))
	add_child(_icon)


func _make_circle(radius: float) -> PackedVector2Array:
	# All enemies are circles. We are triangle. Triangle hates circle.
	var pts := PackedVector2Array()
	var segments := 24
	for i in segments:
		var angle := TAU / segments * i
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts


## Called by projectile on hit. Returns true if enemy takes damage.
func hit(weapon_type: RPS.WeaponType) -> bool:
	if _dead:
		return false
	var matchup := RPS.get_matchup(weapon_type, type)
	if matchup < 0:
		return false

	var dmg := DMG_ADVANTAGE if matchup == 1 else DMG_NEUTRAL
	if Settings.secret_one_hit_kills:
		dmg = 9999
	_hp -= dmg
	_hit_flash = 0.12
	_spawn_damage_number(dmg, matchup)

	# Hit wobble — scale punch
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.3, 0.7), 0.04)
	tw.tween_property(self, "scale", Vector2(0.9, 1.1), 0.04)
	tw.tween_property(self, "scale", Vector2.ONE, 0.06).set_ease(Tween.EASE_OUT)

	if _hp <= 0:
		_die()
	else:
		# Small shake on hit
		Juice.shake(get_tree(), 2.0)
	return true


func _process(delta: float) -> void:
	if _dead:
		return

	# Hit flash
	if _hit_flash > 0:
		_hit_flash -= delta
		_body.modulate = Color(3, 3, 3) if fmod(Time.get_ticks_msec() / 60.0, 2.0) < 1.0 else Color.WHITE
	else:
		_body.modulate = Color.WHITE

	# Eye tracks nearest player
	if _eye:
		var nearest := _find_nearest_player()
		if nearest:
			var look_dir := global_position.direction_to(nearest.global_position)
			_eye.rotation = look_dir.angle() - PI * 0.5
			# Pupil shifts slightly toward player
			_eye.position = look_dir * _actual_radius * 0.1

	# Teeth slowly counter-rotate — menacing grinding
	if _teeth:
		_teeth.rotation += delta * 0.4

	# Aura particles orbit
	var t := Time.get_ticks_msec() * 0.001
	for i in _aura_particles.size():
		var p := _aura_particles[i]
		var angle := t * (0.8 + i * 0.3) + TAU / _aura_particles.size() * i
		var dist := _actual_radius * (1.3 + sin(t * 2.0 + i) * 0.3)
		p.position = Vector2(cos(angle), sin(angle)) * dist
		p.rotation = t * 2.0
		p.modulate.a = 0.3 + sin(t * 3.0 + i * 1.5) * 0.2


func _find_nearest_player() -> Node2D:
	var parent := get_parent()
	if not parent:
		return null
	var best : Node2D = null
	var best_dist := 9999.0
	for child in parent.get_children():
		if child is CharacterBody2D:
			var d := global_position.distance_to(child.global_position)
			if d < best_dist:
				best_dist = d
				best = child
	return best


func _spawn_damage_number(dmg: int, matchup: int) -> void:
	var lbl := Label.new()
	lbl.text = str(dmg)
	lbl.add_theme_font_size_override("font_size", 10 if matchup == 1 else 7)
	var color := Color(1, 1, 0.2) if matchup == 1 else Color(0.8, 0.8, 0.8)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-8 + randf_range(-6, 6), -BODY_SIZE - 10)
	lbl.size = Vector2(16, 12)
	lbl.z_index = 15
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)

	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - randf_range(18, 30), 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:x", lbl.position.x + randf_range(-10, 10), 0.5)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.3).set_delay(0.2)
	tw.chain().tween_callback(lbl.queue_free)


func _die() -> void:
	_dead = true
	died.emit(self)
	# Juice — hitstop + shake scaled by how beefy the enemy was
	Juice.hitstop(get_tree(), 0.03 + _max_hp * 0.01)
	Juice.shake(get_tree(), 4.0 + _max_hp * 1.5)
	# Death burst — shatter into fragments
	var color := RPS.get_color(type)
	var parent := get_parent()
	for i in 12:
		var shard := Polygon2D.new()
		var s := randf_range(2, 5)
		shard.polygon = PackedVector2Array([Vector2(0, -s), Vector2(-s * 0.5, s * 0.4), Vector2(s * 0.5, s * 0.4)])
		shard.color = color.lerp(Color.WHITE, randf_range(0.0, 0.4))
		shard.global_position = global_position + Vector2(randf_range(-6, 6), randf_range(-6, 6))
		shard.z_index = 5
		parent.add_child(shard)
		var dir := Vector2.from_angle(TAU * i / 12.0 + randf_range(-0.3, 0.3))
		var spd := randf_range(80, 200)
		var life := randf_range(0.3, 0.6)
		var tw := shard.create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + dir * spd * life, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "modulate:a", 0.0, life * 0.6).set_delay(life * 0.4)
		tw.tween_property(shard, "rotation", randf_range(-TAU * 2, TAU * 2), life)
		tw.chain().tween_callback(shard.queue_free)

	# Drop XP orbs — more orbs for beefier enemies
	var orb_count := clampi(_max_hp / 2 + 1, 1, 4)
	var orb_value := 1 + _max_hp / 3
	var orb_color := RPS.get_color(type).lightened(0.3)
	for _i in orb_count:
		var orb := XPOrb.new()
		orb.setup(orb_value, orb_color)
		orb.global_position = global_position
		parent.add_child(orb)

	queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _dead:
		return
	# Contact = instant death. Triangle hates circle.
	if body.has_method("die"):
		body.die()
