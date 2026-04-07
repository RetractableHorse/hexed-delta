class_name RPSBoss
extends Area2D
## Multi-phase boss. Big menacing circle that floats down from the top,
## then moves in patterns the player must dodge while dealing damage.
## Contact = death. Takes hits from player projectiles.

signal phase_changed(phase: int, phase_type: RPS.WeaponType)
signal defeated

var boss_name := ""
var phases: Array = []
var health_per_phase := 5
var current_phase := 0
var current_hp := 0
var _dead := false
var _active := false  # False during entrance, true when fighting

# Combat
var _fire_timer := 0.0
var _fire_rate := 1.0
var _player: CharacterBody2D  # Current target (nearest alive)
var _all_players: Array = []
var _bullet_age := 0.0  # For spiral rotation

# Bullet patterns
enum BulletPattern { AIMED, RING, SPIRAL, CURTAIN }
var _bullet_pattern: BulletPattern = BulletPattern.AIMED

# Movement patterns
enum Pattern { HOVER, SWEEP, DIVE, FIGURE_EIGHT, CHASE }
var _pattern: Pattern = Pattern.HOVER
var _pattern_timer := 0.0
var _pattern_duration := 3.0
var _move_origin := Vector2.ZERO  # Center point for pattern movement
var _move_time := 0.0  # Accumulated time for pattern math

# Visual
var _body: Polygon2D
var _outline: Line2D
var _inner_ring: Line2D
var _icon: RPSIcon
var _hit_flash := 0.0

const BODY_RADIUS := 40.0
const ICON_OFFSET := Vector2(0, -56)
const SEGMENTS := 36


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	monitoring = false  # Disabled during entrance

	var shape := CircleShape2D.new()
	shape.radius = BODY_RADIUS
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	add_to_group("rps_enemy")

	body_entered.connect(_on_body_entered)

	# Body
	_body = Polygon2D.new()
	_body.polygon = _circle_points(BODY_RADIUS)
	add_child(_body)

	# Outline
	_outline = Line2D.new()
	var pts := _circle_points(BODY_RADIUS)
	pts.append(pts[0])
	_outline.points = pts
	_outline.width = 2.5
	add_child(_outline)

	# Teeth ring — big menacing spikes
	var teeth := Node2D.new()
	teeth.name = "Teeth"
	var tooth_count := 16
	for i in tooth_count:
		var angle := TAU / tooth_count * i
		var tooth := Polygon2D.new()
		var t_size := BODY_RADIUS * 0.3
		tooth.polygon = PackedVector2Array([
			Vector2(0, -t_size * 0.35),
			Vector2(t_size * 1.2, 0),
			Vector2(0, t_size * 0.35),
		])
		tooth.color = RPS.get_color(get_current_type()).darkened(0.5)
		tooth.position = Vector2(cos(angle), sin(angle)) * BODY_RADIUS
		tooth.rotation = angle
		teeth.add_child(tooth)
	add_child(teeth)

	# Inner ring
	_inner_ring = Line2D.new()
	_inner_ring.points = _circle_points(BODY_RADIUS * 0.55)
	_inner_ring.points.append(_inner_ring.points[0])
	_inner_ring.width = 1.0
	_inner_ring.default_color = Color(1, 1, 1, 0.08)
	add_child(_inner_ring)

	# Boss eye — large angry slit that tracks the player
	var eye := Node2D.new()
	eye.name = "Eye"
	var eye_bg := Polygon2D.new()
	eye_bg.polygon = _circle_points(BODY_RADIUS * 0.4)
	eye_bg.color = Color(0.03, 0.03, 0.06, 0.9)
	eye.add_child(eye_bg)
	var slit := Polygon2D.new()
	var slit_h := BODY_RADIUS * 0.6
	var slit_w := BODY_RADIUS * 0.12
	slit.polygon = PackedVector2Array([
		Vector2(0, -slit_h), Vector2(slit_w, -slit_h * 0.25),
		Vector2(slit_w, slit_h * 0.25), Vector2(0, slit_h),
		Vector2(-slit_w, slit_h * 0.25), Vector2(-slit_w, -slit_h * 0.25),
	])
	slit.color = Color(1, 0.3, 0.1, 0.9)
	slit.name = "Pupil"
	eye.add_child(slit)
	add_child(eye)

	# Dark aura particles — more and bigger than regular enemies
	for i in 8:
		var particle := Polygon2D.new()
		var s := randf_range(1.5, 3.5)
		particle.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
		particle.color = Color(0.5, 0.1, 0.1, 0.3)
		particle.z_index = -1
		particle.name = "Aura%d" % i
		add_child(particle)

	# RPS icon
	_icon = RPSIcon.new()
	_icon.icon_size = 14.0
	_icon.position = ICON_OFFSET
	add_child(_icon)

	if phases.is_empty():
		phases = [RPS.WeaponType.ROCK, RPS.WeaponType.SCISSORS, RPS.WeaponType.PAPER]
	current_hp = health_per_phase
	_update_phase_visuals()


func setup(p_phases: Array, p_hp_per_phase: int, p_player: CharacterBody2D) -> void:
	phases = p_phases
	health_per_phase = p_hp_per_phase
	current_hp = health_per_phase
	_player = p_player
	_all_players = [p_player]
	_update_phase_visuals()


func set_players(players: Array) -> void:
	_all_players = players
	if players.size() > 0:
		_player = players[0]


## Call after adding to scene. Starts the entrance animation.
func begin_entrance(target_pos: Vector2) -> void:
	_move_origin = target_pos
	# Start above the screen
	global_position = Vector2(target_pos.x, target_pos.y - 250.0)
	modulate.a = 0.0
	_active = false

	# Warning text
	var warning := Label.new()
	warning.text = "W A R N I N G"
	warning.add_theme_font_size_override("font_size", 16)
	warning.add_theme_color_override("font_color", Color(1, 0.2, 0.2, 0.9))
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	warning.position = Vector2(0, vp_h * 0.35)
	warning.size = Vector2(vp_w, 20)
	warning.z_index = 20
	var warning_layer := CanvasLayer.new()
	warning_layer.layer = 75
	warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warning_layer.add_child(warning)
	get_parent().add_child(warning_layer)
	var wtw := warning_layer.create_tween()
	# Flash red/white
	wtw.tween_property(warning, "modulate", Color(1, 1, 1, 1), 0.1)
	wtw.tween_property(warning, "modulate", Color(1, 0.2, 0.2, 1), 0.1)
	wtw.tween_property(warning, "modulate", Color(1, 1, 1, 1), 0.1)
	wtw.tween_property(warning, "modulate", Color(1, 0.2, 0.2, 1), 0.1)
	wtw.tween_interval(0.8)
	wtw.tween_property(warning, "modulate:a", 0.0, 0.3)
	wtw.tween_callback(warning_layer.queue_free)

	# Float down
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(self, "global_position", target_pos, 1.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_activate)


func _activate() -> void:
	_active = true
	monitoring = true
	_pick_new_pattern()


func get_current_type() -> RPS.WeaponType:
	if current_phase < phases.size():
		return phases[current_phase]
	return RPS.WeaponType.ROCK


func get_total_phases() -> int:
	return phases.size()


func hit(weapon_type: RPS.WeaponType) -> bool:
	if _dead or not _active:
		return false
	var matchup := RPS.get_matchup(weapon_type, get_current_type())
	if matchup < 0:
		return false

	var damage := 1
	if matchup == 1:
		damage = 2
	current_hp -= damage
	_hit_flash = 0.15

	# Juice — shake + wobble on hit
	Juice.shake(get_tree(), 3.0 + damage * 2.0)
	var htw := create_tween()
	htw.tween_property(self, "scale", Vector2(1.15, 0.85), 0.03)
	htw.tween_property(self, "scale", Vector2.ONE, 0.08).set_ease(Tween.EASE_OUT)

	if current_hp <= 0:
		_advance_phase()
	return true


func _advance_phase() -> void:
	current_phase += 1
	if current_phase >= phases.size():
		_die()
		return
	current_hp = health_per_phase
	_update_phase_visuals()
	phase_changed.emit(current_phase, get_current_type())
	_pick_new_pattern()

	# Phase shift VFX
	var color := RPS.get_color(get_current_type())
	var ring := Line2D.new()
	ring.points = _circle_points(10.0)
	ring.points.append(ring.points[0])
	ring.width = 2.5
	ring.default_color = color
	ring.global_position = global_position
	ring.z_index = 10
	get_parent().add_child(ring)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(10, 10), 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.4).set_delay(0.1)
	tw.chain().tween_callback(ring.queue_free)


func _update_phase_visuals() -> void:
	var color := RPS.get_color(get_current_type())
	if _body:
		_body.color = color
	if _outline:
		_outline.default_color = color.lightened(0.3)
	if _icon:
		_icon.type = get_current_type()


# ── Movement patterns ────────────────────────────────────────────────

func _pick_new_pattern() -> void:
	var patterns := [Pattern.HOVER, Pattern.SWEEP, Pattern.DIVE, Pattern.FIGURE_EIGHT, Pattern.CHASE]
	_pattern = patterns.pick_random()
	_pattern_timer = 0.0
	_pattern_duration = randf_range(3.0, 5.0)
	_move_time = 0.0
	_move_origin = global_position

	# Pick a bullet pattern to pair with the movement
	var bullet_patterns := [BulletPattern.AIMED, BulletPattern.RING, BulletPattern.SPIRAL, BulletPattern.CURTAIN]
	_bullet_pattern = bullet_patterns.pick_random()
	# Adjust fire rate per bullet type
	match _bullet_pattern:
		BulletPattern.AIMED:
			_fire_rate = 1.2
		BulletPattern.RING:
			_fire_rate = 2.0  # Rings are dense, fire less often
		BulletPattern.SPIRAL:
			_fire_rate = 0.15  # Spirals fire rapidly, few bullets each
		BulletPattern.CURTAIN:
			_fire_rate = 1.8  # Curtains are wide, slower cadence


func _process(delta: float) -> void:
	if _dead:
		return

	# Hit flash
	if _hit_flash > 0:
		_hit_flash -= delta
		_body.modulate = Color(3, 3, 3) if fmod(Time.get_ticks_msec() / 60.0, 2.0) < 1.0 else Color.WHITE
	else:
		_body.modulate = Color.WHITE

	# Pulse
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.003) * 0.03
	_body.scale = Vector2(pulse, pulse)

	# Inner ring rotation
	if _inner_ring:
		_inner_ring.rotation += delta * 0.5

	# Teeth counter-rotate
	var teeth_node := get_node_or_null("Teeth")
	if teeth_node:
		teeth_node.rotation -= delta * 0.3

	# Eye tracks player
	var eye_node := get_node_or_null("Eye")
	if eye_node and _player and is_instance_valid(_player):
		var look := global_position.direction_to(_player.global_position)
		eye_node.rotation = look.angle() - PI * 0.5
		eye_node.position = look * BODY_RADIUS * 0.08

	# Aura particles orbit
	var t := Time.get_ticks_msec() * 0.001
	for i in 8:
		var aura := get_node_or_null("Aura%d" % i)
		if aura:
			var angle := t * (0.5 + i * 0.2) + TAU / 8.0 * i
			var dist := BODY_RADIUS * (1.4 + sin(t * 1.5 + i) * 0.3)
			aura.position = Vector2(cos(angle), sin(angle)) * dist
			aura.rotation = t * 1.5
			aura.modulate.a = 0.25 + sin(t * 2.0 + i * 1.2) * 0.15

	if not _active:
		return

	# Retarget nearest alive player
	_update_target()

	# Movement
	_move_time += delta
	_pattern_timer += delta
	_apply_pattern(delta)
	_clamp_to_screen()

	if _pattern_timer >= _pattern_duration:
		_pick_new_pattern()

	# Fire at player
	_bullet_age += delta
	if _player and is_instance_valid(_player) and not _player.is_dead:
		_fire_timer -= delta
		if _fire_timer <= 0:
			_do_bullet_pattern()
			_fire_timer = _fire_rate


func _do_bullet_pattern() -> void:
	var color := RPS.get_color(get_current_type())
	match _bullet_pattern:
		BulletPattern.AIMED:
			_fire_aimed(color)
		BulletPattern.RING:
			_fire_ring(color)
		BulletPattern.SPIRAL:
			_fire_spiral(color)
		BulletPattern.CURTAIN:
			_fire_curtain(color)


func _fire_aimed(color: Color) -> void:
	# 2-3 bullets aimed at player with slight spread
	var dir := global_position.direction_to(_player.global_position).normalized()
	var count := 2 + mini(current_phase, 2)
	var spread := deg_to_rad(8.0)
	for i in count:
		var offset_angle := (i - (count - 1) * 0.5) * spread
		_spawn_boss_projectile(dir.rotated(offset_angle), color, 80.0)


func _fire_ring(color: Color) -> void:
	# Ring of bullets expanding outward — 6-10 bullets
	var count := 6 + current_phase * 2
	for i in count:
		var angle := TAU / count * i
		var dir := Vector2.from_angle(angle)
		_spawn_boss_projectile(dir, color, 55.0)


func _fire_spiral(color: Color) -> void:
	# 2 bullets at a rotating angle — called rapidly, creates spiral over time
	var base_angle := _bullet_age * 3.0
	_spawn_boss_projectile(Vector2.from_angle(base_angle), color, 50.0)
	_spawn_boss_projectile(Vector2.from_angle(base_angle + PI), color, 50.0)


func _fire_curtain(color: Color) -> void:
	# Slow-moving wall of bullets dropping downward with gaps
	var count := 5 + current_phase
	var gap := randi_range(1, count - 2)  # Random gap for player to fit through
	var start_x := global_position.x - count * 14.0 * 0.5
	for i in count:
		if i == gap or i == gap + 1:
			continue  # Leave a gap
		var spawn_pos := Vector2(start_x + i * 14.0, global_position.y)
		var dir := Vector2.DOWN
		_spawn_boss_projectile_at(spawn_pos, dir, color, 40.0)


func _apply_pattern(delta: float) -> void:
	var t := _move_time
	match _pattern:
		Pattern.HOVER:
			# Gentle bob in place
			global_position.x = _move_origin.x + sin(t * 1.2) * 30.0
			global_position.y = _move_origin.y + cos(t * 0.8) * 15.0

		Pattern.SWEEP:
			# Horizontal sweep across the arena
			global_position.x = _move_origin.x + sin(t * 0.7) * 120.0
			global_position.y = _move_origin.y + cos(t * 1.5) * 10.0

		Pattern.DIVE:
			# Periodically dive down then float back up
			var cycle := fmod(t, 2.5)
			if cycle < 0.6:
				# Diving down fast
				global_position.y = _move_origin.y + (cycle / 0.6) * 100.0
			else:
				# Floating back up slowly
				var up_t := (cycle - 0.6) / 1.9
				global_position.y = _move_origin.y + (1.0 - up_t) * 100.0
			global_position.x = _move_origin.x + sin(t * 1.0) * 40.0

		Pattern.FIGURE_EIGHT:
			# Figure-8 pattern
			global_position.x = _move_origin.x + sin(t * 0.8) * 80.0
			global_position.y = _move_origin.y + sin(t * 1.6) * 35.0

		Pattern.CHASE:
			# Slowly drift toward player
			if _player and is_instance_valid(_player) and not _player.is_dead:
				var target := _player.global_position + Vector2(0, -50)
				global_position = global_position.move_toward(target, 50.0 * delta)
				# Keep updating origin so next pattern starts from here
				_move_origin = global_position


# ── Combat ───────────────────────────────────────────────────────────

func _update_target() -> void:
	var best : CharacterBody2D = null
	var best_dist := 9999.0
	for p in _all_players:
		if not is_instance_valid(p) or p.is_dead:
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	if best:
		_player = best


func _clamp_to_screen() -> void:
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	var cam := get_viewport().get_camera_2d()
	if not cam:
		return
	var cam_pos := cam.global_position
	var margin := BODY_RADIUS + 4.0
	var left := cam_pos.x - vp_w * 0.5 + margin
	var right := cam_pos.x + vp_w * 0.5 - margin
	var top := cam_pos.y - vp_h * 0.5 + margin
	var bottom := cam_pos.y + vp_h * 0.5 - margin
	global_position.x = clampf(global_position.x, left, right)
	global_position.y = clampf(global_position.y, top, bottom)


func _spawn_boss_projectile(dir: Vector2, color: Color, speed := 140.0) -> void:
	_spawn_boss_projectile_at(global_position + dir * (BODY_RADIUS + 6.0), dir, color, speed)


func _spawn_boss_projectile_at(pos: Vector2, dir: Vector2, color: Color, speed := 140.0) -> void:
	var proj := Area2D.new()
	proj.collision_layer = 0
	proj.collision_mask = 1
	proj.monitoring = true

	var shape := CircleShape2D.new()
	shape.radius = 5.0
	var col := CollisionShape2D.new()
	col.shape = shape
	proj.add_child(col)

	# Colored circle
	var vis := Polygon2D.new()
	vis.polygon = _circle_points(5.0)
	vis.color = color
	proj.add_child(vis)

	# Glow ring
	var glow := Line2D.new()
	glow.points = _circle_points(7.0)
	glow.points.append(glow.points[0])
	glow.width = 0.8
	glow.default_color = Color(color.r, color.g, color.b, 0.3)
	proj.add_child(glow)

	proj.global_position = pos
	proj.z_index = 5
	proj.add_to_group("boss_bullet")
	get_parent().add_child(proj)

	var lifetime := 4.0
	proj.body_entered.connect(func(body: Node2D):
		if body.has_method("die"):
			body.die()
		proj.queue_free()
	)
	var target := pos + dir * speed * lifetime
	var tw := proj.create_tween()
	tw.tween_property(proj, "global_position", target, lifetime)
	tw.tween_callback(proj.queue_free)


# ── Death ────────────────────────────────────────────────────────────

func _die() -> void:
	_dead = true
	monitoring = false

	# Boss kill juice — big hitstop + slowmo + massive shake
	Juice.hitstop(get_tree(), 0.12)
	Juice.shake(get_tree(), 14.0, 0.6)

	# Destroy all boss bullets with a pop
	for bullet in get_tree().get_nodes_in_group("boss_bullet"):
		_pop_bullet(bullet)

	var parent := get_parent()
	var colors := [RPS.COLOR_ROCK, RPS.COLOR_PAPER, RPS.COLOR_SCISSORS, Color.WHITE]
	for i in 40:
		var shard := Polygon2D.new()
		var s := randf_range(3, 10)
		shard.polygon = PackedVector2Array([Vector2(0, -s), Vector2(-s * 0.6, s * 0.5), Vector2(s * 0.6, s * 0.5)])
		shard.color = colors[i % colors.size()]
		shard.global_position = global_position + Vector2(randf_range(-14, 14), randf_range(-14, 14))
		shard.z_index = 10
		parent.add_child(shard)
		var dir := Vector2.from_angle(TAU * i / 40.0 + randf_range(-0.3, 0.3))
		var spd := randf_range(150, 400)
		var life := randf_range(0.6, 1.2)
		var tw := shard.create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + dir * spd * life, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "modulate:a", 0.0, life * 0.5).set_delay(life * 0.5)
		tw.tween_property(shard, "rotation", randf_range(-TAU * 3, TAU * 3), life)
		tw.tween_property(shard, "scale", Vector2(0.05, 0.05), life).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(shard.queue_free)

	# Screen flash
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.7)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 80
	flash_layer.add_child(flash)
	parent.add_child(flash_layer)
	var ftw := flash_layer.create_tween()
	ftw.tween_property(flash, "color:a", 0.0, 0.6).set_ease(Tween.EASE_OUT)
	ftw.tween_callback(flash_layer.queue_free)

	defeated.emit()
	queue_free()


func _pop_bullet(bullet: Node2D) -> void:
	var parent := bullet.get_parent()
	if not parent:
		bullet.queue_free()
		return
	var pos := bullet.global_position
	# Expanding ring
	var ring := Line2D.new()
	ring.points = _circle_points(4.0)
	ring.points.append(ring.points[0])
	ring.width = 1.5
	ring.default_color = Color(1, 1, 1, 0.8)
	ring.global_position = pos
	ring.z_index = 8
	parent.add_child(ring)
	var rtw := ring.create_tween()
	rtw.set_parallel(true)
	rtw.tween_property(ring, "scale", Vector2(4, 4), 0.2).set_ease(Tween.EASE_OUT)
	rtw.tween_property(ring, "modulate:a", 0.0, 0.15).set_delay(0.05)
	rtw.chain().tween_callback(ring.queue_free)
	# Spark particles
	for i in 4:
		var spark := Polygon2D.new()
		var s := randf_range(1, 2.5)
		spark.polygon = PackedVector2Array([Vector2(-s, -0.5), Vector2(s, -0.5), Vector2(s, 0.5), Vector2(-s, 0.5)])
		spark.color = Color(1, 1, 1, 0.7)
		spark.global_position = pos
		spark.z_index = 8
		parent.add_child(spark)
		var dir := Vector2.from_angle(randf_range(0, TAU))
		var life := randf_range(0.1, 0.25)
		var stw := spark.create_tween()
		stw.set_parallel(true)
		stw.tween_property(spark, "position", spark.position + dir * 30 * life, life).set_ease(Tween.EASE_OUT)
		stw.tween_property(spark, "modulate:a", 0.0, life)
		stw.chain().tween_callback(spark.queue_free)
	bullet.queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _dead:
		return
	if body.has_method("die"):
		body.die()


func _circle_points(radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in SEGMENTS:
		var angle := TAU / SEGMENTS * i
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts
