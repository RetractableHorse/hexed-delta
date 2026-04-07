extends Node2D

const PLAYER_SCENE := preload("res://player/player.tscn")
const PLAYER_COLORS := [
	[Color(0, 0.9, 0.8), Color(0.4, 1, 0.95)],      # Cyan
	[Color(0.9, 0, 0.8), Color(1, 0.4, 0.95)],       # Magenta
	[Color(0.9, 0.8, 0), Color(1, 0.95, 0.4)],       # Yellow
	[Color(0, 0.9, 0.4), Color(0.4, 1, 0.6)],        # Green
]

var player_count := 1

@onready var scroll_manager: Node2D = $ScrollManager
@onready var platform_spawner: Node2D = $PlatformSpawner
@onready var score_hud: CanvasLayer = $ScoreHUD

var players: Array[CharacterBody2D] = []
var cam: Camera2D
var stage_mgr: Node
var dead := false
var _touch_restart := false
var _death_lockout := 0.0
var _touch_controls: CanvasLayer
var _glitch_transition: CanvasLayer
var _plat_shader: Shader
var _glow_shader: Shader


func _ready() -> void:
	Engine.time_scale = 1.0
	player_count = Settings.player_count

	# Remove the scene-instanced Player FIRST before spawning
	var scene_player := get_node_or_null("Player")
	if scene_player:
		remove_child(scene_player)
		scene_player.queue_free()

	# Spawn players with unique names
	var spawn_x := 60.0
	for i in player_count:
		var p := PLAYER_SCENE.instantiate()
		p.name = "P%d" % i
		p.player_index = i
		p.player_color = PLAYER_COLORS[i][0]
		p.outline_color = PLAYER_COLORS[i][1]
		p.position = Vector2(spawn_x + i * 20, 305)
		if i > 0:
			var cam_node := p.get_node_or_null("Camera2D")
			if cam_node:
				cam_node.queue_free()
		add_child(p)
		players.append(p)

	# Disable collision between players
	for i2 in players.size():
		for j in range(i2 + 1, players.size()):
			players[i2].add_collision_exception_with(players[j])

	# Camera from first player
	cam = players[0].get_node("Camera2D")

	# Start scroll
	scroll_manager.start(players[0], cam, platform_spawner)
	scroll_manager.set_players(players)
	platform_spawner.set_players(players)
	scroll_manager.player_died.connect(_on_player_died)
	cam.make_current()

	# Background
	var bg := get_node_or_null("Background")
	if bg:
		bg.z_index = -10

	# Parallax depth layers (behind everything)
	var parallax := preload("res://levels/parallax_bg.gd").new()
	add_child(parallax)
	parallax.set_camera(cam)

	# Grid (near layer, on top of parallax)
	var grid := preload("res://levels/grid_background.gd").new()
	add_child(grid)
	grid.set_camera(cam)

	# Neon juice — glows, shaders, bloom (all modes)
	_glow_shader = load("res://shaders/digital_glow.gdshader")
	_plat_shader = load("res://shaders/digital_platform.gdshader")
	var glow_shader := _glow_shader
	var plat_shader := _plat_shader

	# Player outline glow
	for p in players:
		var p_outline := p.visual.get_node_or_null("Outline") as Line2D
		if p_outline and glow_shader:
			p_outline.width = 2.0
			var mat := ShaderMaterial.new()
			mat.shader = glow_shader
			mat.set_shader_parameter("glow_color", Color(0, 1, 0.9))
			mat.set_shader_parameter("glow_intensity", 3.5)
			mat.set_shader_parameter("pulse_speed", 3.0)
			p_outline.material = mat

	# Platform shaders — apply to existing + start platform
	if plat_shader and glow_shader:
		for child in platform_spawner.get_children():
			if child is StaticBody2D:
				_apply_neon_platform(child, plat_shader, glow_shader)
		var start_plat := get_node_or_null("StartPlatform")
		if start_plat:
			_apply_neon_platform(start_plat, plat_shader, glow_shader)

	# Juice overlay — ambient particles, speed lines, bloom
	var juice := preload("res://experiments/rps/juice_overlay.gd").new()
	add_child(juice)
	if players.size() > 0:
		juice.set_player(players[0])
	juice.enable_bloom()

	# Stage manager
	var body := players[0].visual.get_node_or_null("Body") as Polygon2D
	var outline := players[0].visual.get_node_or_null("Outline") as Line2D
	stage_mgr = preload("res://levels/stage_manager.gd").new()
	add_child(stage_mgr)
	stage_mgr.setup(get_node_or_null("Background"), body, outline, platform_spawner)
	stage_mgr.stage_changed.connect(_on_stage_changed)

	# Pause menu
	var pause := preload("res://ui/pause_menu.gd").new()
	add_child(pause)

	# Touch controls
	_touch_controls = preload("res://ui/touch_controls.gd").new()
	add_child(_touch_controls)
	_touch_controls.set_players(players)

	# RPS combat integration (Survive mode only)
	if Settings.survive_mode:
		var rps := preload("res://experiments/rps/rps_integration.gd").new()
		rps.name = "RPSIntegration"
		add_child(rps)
		rps.setup(players, platform_spawner, scroll_manager)

	# Glitch transition
	_glitch_transition = preload("res://ui/glitch_transition.gd").new()
	add_child(_glitch_transition)
	_glitch_transition.glitch_out(0.3)

	# Music
	_start_music.call_deferred()

	print("[TestLevel] Ready — %d players, scroll running: %s" % [players.size(), scroll_manager.running])


func _input(event: InputEvent) -> void:
	if dead and event is InputEventScreenTouch and event.pressed:
		_touch_restart = true


func _start_music() -> void:
	await get_tree().create_timer(0.1).timeout
	if MusicManager.playlist.size() > 0 and (not Audio.music_player or not Audio.music_player.playing):
		MusicManager.play_random_track()


func _physics_process(_delta: float) -> void:
	# Apply neon shader to new platforms as they appear
	if _plat_shader and _glow_shader:
		for child in platform_spawner.get_children():
			if child is StaticBody2D and not child.get_meta("neon_applied", false):
				_apply_neon_platform(child, _plat_shader, _glow_shader)

	if not dead:
		if not scroll_manager.is_scroll_paused():
			stage_mgr.update(_delta)
		score_hud.stage_timer_label.visible = not scroll_manager.is_scroll_paused()
		if not scroll_manager.is_scroll_paused():
			score_hud.update_stage_timer(stage_mgr.STAGE_DURATION - stage_mgr.stage_timer)
		score_hud.update_score(scroll_manager.score)
		score_hud.update_distance(scroll_manager.distance)
		var total_landings := 0
		for p in players:
			total_landings += p.platforms_landed
		score_hud.update_landings(total_landings)
		score_hud.update_state(_get_alive_status())
	else:
		_death_lockout = maxf(_death_lockout - _delta, 0.0)
		if _death_lockout <= 0:
			if Input.is_action_just_pressed("jump") or _touch_restart:
				_glitch_to("res://levels/test_level.tscn")
			elif Input.is_action_just_pressed("back"):
				_glitch_to("res://ui/title_screen.tscn")
		_touch_restart = false


func _get_alive_status() -> String:
	var alive := 0
	for p in players:
		if not p.is_dead:
			alive += 1
	return "%d/%d alive" % [alive, players.size()]


func _on_stage_changed(stage_num: int, stage_name: String) -> void:
	var announcement := StageAnnouncement.new()
	announcement.stage_num = stage_num
	announcement.stage_name = stage_name
	add_child(announcement)


func _on_player_died(final_distance: float) -> void:
	var all_dead := true
	for p in players:
		if not p.is_dead:
			all_dead = false
			break
	if not all_dead:
		return

	dead = true
	_death_lockout = 1.0
	SaveData.submit_stage(stage_mgr.current_stage)
	if _touch_controls:
		_touch_controls.set_hidden(true)
	var is_new := SaveData.submit_score(scroll_manager.score, final_distance, _total_landings())
	score_hud.show_death(scroll_manager.score, final_distance, _total_landings(), is_new)


func _total_landings() -> int:
	var total := 0
	for p in players:
		total += p.platforms_landed
	return total


func _glitch_to(scene_path: String) -> void:
	if _glitch_transition:
		_glitch_transition.glitch_in(func():
			get_tree().change_scene_to_file(scene_path)
		)
	else:
		get_tree().change_scene_to_file(scene_path)


func _apply_neon_platform(plat: Node, p_shader: Shader, g_shader: Shader) -> void:
	if plat.get_meta("neon_applied", false):
		return
	plat.set_meta("neon_applied", true)
	for child in plat.get_children():
		if child is ColorRect and p_shader:
			child.color = child.color.darkened(0.3)
			var mat := ShaderMaterial.new()
			mat.shader = p_shader
			child.material = mat
		elif child is Line2D and child.name == "Border" and g_shader:
			child.default_color = child.default_color.lightened(0.4)
			child.width = maxf(child.width, 1.5)
			var mat := ShaderMaterial.new()
			mat.shader = g_shader
			mat.set_shader_parameter("glow_color", child.default_color)
			mat.set_shader_parameter("glow_intensity", 2.0)
			mat.set_shader_parameter("pulse_speed", 1.5)
			mat.set_shader_parameter("noise_strength", 0.05)
			child.material = mat
