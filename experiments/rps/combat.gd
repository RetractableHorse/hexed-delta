class_name RPSCombat
extends Node
## Auto-fire combat system. Reads weapon + passive upgrades from XPTracker.

var weapon_manager: WeaponManager
var _fire_cooldown := 0.0
var _player: CharacterBody2D

const FIRE_RATE := 0.4
const BOSS_FIRE_RATE := 0.25


func _ready() -> void:
	_player = get_parent() as CharacterBody2D


func setup(wm: WeaponManager) -> void:
	weapon_manager = wm


func _physics_process(delta: float) -> void:
	if not weapon_manager or not weapon_manager.has_weapon():
		return
	if not _player or _player.is_dead:
		return

	_fire_cooldown -= delta
	if _fire_cooldown > 0:
		return

	var target := _find_nearest_target()
	if target:
		_fire_at(target)
		var base_rate := BOSS_FIRE_RATE if target is RPSBoss else FIRE_RATE
		var mult := weapon_manager.get_fire_rate_mult()
		# XP tracker fire rate bonus
		var tracker : Node = _player.get("xp_tracker")
		if tracker:
			mult *= maxf(1.0 - tracker.fire_rate_bonus, 0.15)
		if Settings.secret_rapid_fire:
			mult *= 0.15
		_fire_cooldown = base_rate * mult


func _find_nearest_target() -> Area2D:
	var best: Area2D = null
	var best_dist := 9999.0
	var tracker : Node = _player.get("xp_tracker")
	var bonus_range := 0.0
	if tracker:
		bonus_range = RPS.AUTO_FIRE_RANGE * tracker.range_bonus

	for node in get_tree().get_nodes_in_group("rps_enemy"):
		if not node is Area2D:
			continue
		var max_range := (250.0 if node is RPSBoss else RPS.AUTO_FIRE_RANGE) + bonus_range
		var dist := _player.global_position.distance_to(node.global_position)
		if dist < max_range and dist < best_dist:
			best_dist = dist
			best = node
	# Prioritize boss
	for node in get_tree().get_nodes_in_group("rps_enemy"):
		if node is RPSBoss:
			var dist := _player.global_position.distance_to(node.global_position)
			if dist < 250.0 + bonus_range:
				return node
	return best


func _fire_at(target: Area2D) -> void:
	var tracker : Node = _player.get("xp_tracker")
	var shot_count := 1
	var speed_mult := 1.0
	if tracker:
		shot_count += tracker.multi_shot
		speed_mult += tracker.projectile_speed_bonus

	var base_dir := (_player.global_position.direction_to(target.global_position)).normalized()
	var color := RPS.get_color(weapon_manager.get_active())

	# Fire multiple shots with slight spread
	var spread := deg_to_rad(8.0)
	var start_angle := base_dir.angle() - spread * (shot_count - 1) * 0.5
	for i in shot_count:
		var angle := start_angle + spread * i if shot_count > 1 else base_dir.angle()
		var dir := Vector2.from_angle(angle)
		var proj := RPSProjectile.new()
		proj.weapon_type = weapon_manager.get_active()
		proj.direction = dir
		proj.speed = RPS.PROJECTILE_SPEED * speed_mult
		if tracker:
			proj.pierce_count = tracker.pierce
			proj.has_homing = tracker.has_homing
			proj.blast_radius_val = tracker.blast_radius
		proj.global_position = _player.global_position + dir * 12.0
		proj.add_to_group("rps_projectile")
		_player.get_parent().add_child(proj)

	_player.spawn_particles(3, color, base_dir, 0.3)
