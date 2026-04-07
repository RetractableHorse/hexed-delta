extends Node2D
## Auto-scroll manager. Supports multiple players.
## Kills individual players when they fall off. Game ends when all dead.

@export var start_speed := 70.0
@export var max_speed := 281.0
@export var acceleration := 0.86
@export var death_margin_left := 20.0
@export var speed_boost_mult := 2.0
@export var speed_boost_lerp := 2.0

var scroll_speed := 0.0
var _current_speed_mult := 1.0
var scroll_x := 0.0
var distance := 0.0
var score := 0.0
var running := false
var _paused := false
var _pause_speed := 0.0  # Speed when paused (ramps to 0)
var _resume_target_speed := 0.0  # Speed to resume to

signal scroll_paused
signal scroll_resumed
var primary_player: CharacterBody2D  # Camera follows this player's Y when grounded
var all_players: Array[CharacterBody2D] = []
var cam: Camera2D
var spawner: Node2D

var viewport_size := Vector2(640, 360)

var _left_zone: Area2D
var _bottom_zone: Area2D

signal player_died(final_distance: float)


func _ready() -> void:
	viewport_size.x = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	viewport_size.y = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	_left_zone = _create_deathzone(Vector2(16, viewport_size.y * 3))
	_bottom_zone = _create_deathzone(Vector2(viewport_size.x * 3, 16))


func set_players(players: Array[CharacterBody2D]) -> void:
	all_players = players


func start(p_player: CharacterBody2D, p_cam: Camera2D, p_spawner: Node2D) -> void:
	primary_player = p_player
	if all_players.is_empty():
		all_players = [p_player]
	cam = p_cam
	spawner = p_spawner
	scroll_speed = start_speed
	scroll_x = primary_player.global_position.x
	distance = 0.0
	running = true

	if cam.get_parent() == primary_player:
		var cam_global := cam.global_position
		cam.get_parent().remove_child(cam)
		get_parent().add_child(cam)
		cam.global_position = cam_global

	cam.position_smoothing_enabled = false
	if "cutscene_active" in cam:
		cam.cutscene_active = true

	spawner.initialize(scroll_x - viewport_size.x * 0.5, primary_player.global_position.y, primary_player)


func pause_scroll() -> void:
	if _paused:
		return
	_paused = true
	_resume_target_speed = scroll_speed
	scroll_paused.emit()


func resume_scroll(speed_bump := 0.0) -> void:
	if not _paused:
		return
	_paused = false
	scroll_speed = 0.0
	_resume_target_speed += speed_bump
	scroll_resumed.emit()


func is_scroll_paused() -> bool:
	return _paused


func _physics_process(delta: float) -> void:
	if not running:
		return

	if _paused:
		# Decelerate to stop
		scroll_speed = move_toward(scroll_speed, 0.0, 300.0 * delta)
		if scroll_speed > 0.1:
			scroll_x += scroll_speed * delta
			cam.global_position.x = scroll_x
			spawner.update(scroll_x - viewport_size.x * 0.5, viewport_size.x, distance)
		# Still kill players that fall off screen during boss fights
		var screen_bottom := cam.global_position.y + viewport_size.y * 0.5
		for p in all_players:
			if not p.is_dead and p.global_position.y > screen_bottom + 30.0:
				p.die()
			if p.is_dead:
				_check_all_dead()
		return

	# Ramp back up after resume
	if scroll_speed < _resume_target_speed:
		scroll_speed = move_toward(scroll_speed, _resume_target_speed, 120.0 * delta)
	else:
		scroll_speed = minf(scroll_speed + acceleration * delta, max_speed)

	# Speed boost — scales with how far right the furthest alive player is
	# Left half: 1.0x. Center to 75%: ramps to 1.5x. Last 25%: ramps to 2.0x.
	var boost_left := scroll_x - viewport_size.x * 0.5
	var target_mult := 1.0
	for p in all_players:
		if p.is_dead:
			continue
		var screen_pct : float = (p.global_position.x - boost_left) / viewport_size.x
		var p_mult := 1.0
		if screen_pct > 0.75:
			# Last 25% — ramp from 1.5 to 2.0
			var t : float = (screen_pct - 0.75) / 0.25
			p_mult = lerpf(1.5, speed_boost_mult, t)
		elif screen_pct > 0.5:
			# 50-75% — ramp from 1.0 to 1.5
			var t : float = (screen_pct - 0.5) / 0.25
			p_mult = lerpf(1.0, 1.5, t)
		target_mult = maxf(target_mult, p_mult)
	_current_speed_mult = lerpf(_current_speed_mult, target_mult, speed_boost_lerp * delta)

	var effective_speed := scroll_speed * _current_speed_mult
	if Settings.secret_doubletime:
		effective_speed *= 2.0
	scroll_x += effective_speed * delta
	distance += effective_speed * delta

	var score_mult := 1.0 + distance / 2000.0
	score += effective_speed * score_mult * delta * 0.1

	# Camera Y — follow the average Y of alive grounded players
	var target_y : float = cam.global_position.y
	var grounded_y_sum := 0.0
	var grounded_count := 0
	for p in all_players:
		if not p.is_dead and p.is_on_floor():
			grounded_y_sum += p.global_position.y
			grounded_count += 1
	if grounded_count > 0:
		target_y = lerpf(cam.global_position.y, grounded_y_sum / grounded_count, 4.0 * delta)
	# Clamp so the bottom death zone is never visible (30px below screen + 16px zone height)
	var max_cam_y := 250.0  # Platforms spawn between MIN_Y(50) and MAX_Y(250), cap camera here
	target_y = minf(target_y, max_cam_y)
	cam.global_position = Vector2(scroll_x, target_y)

	spawner.update(scroll_x - viewport_size.x * 0.5, viewport_size.x, distance)

	var screen_left := scroll_x - viewport_size.x * 0.5
	var screen_bottom := cam.global_position.y + viewport_size.y * 0.5

	_left_zone.global_position = Vector2(screen_left - death_margin_left - 8, cam.global_position.y)
	_bottom_zone.global_position = Vector2(scroll_x, screen_bottom + 30.0)

	# Kill individual players that fall off
	for p in all_players:
		if p.is_dead:
			continue
		if p.global_position.y > screen_bottom + 30.0:
			p.die()
			_check_all_dead()
		elif p.global_position.x < screen_left - death_margin_left:
			p.die()
			_check_all_dead()

	# Check deathzone overlaps
	_check_deathzones()

	# Catch deaths from other sources (spikes etc.)
	for p in all_players:
		if p.is_dead:
			_check_all_dead()


func _check_all_dead() -> void:
	for p in all_players:
		if not p.is_dead:
			return
	# All dead — game over
	if running:
		running = false
		player_died.emit(distance)


func _create_deathzone(size: Vector2) -> Area2D:
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 1 | 2
	area.monitoring = true

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	area.add_child(shape)

	add_child(area)
	return area


func _check_deathzones() -> void:
	for zone in [_left_zone, _bottom_zone]:
		if not zone:
			continue
		for body in zone.get_overlapping_bodies():
			for p in all_players:
				if body == p and not p.is_dead:
					p.die()
					_check_all_dead()
					return
