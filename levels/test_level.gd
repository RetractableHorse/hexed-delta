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
var _touch_controls: CanvasLayer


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

	# Grid
	var grid := preload("res://levels/grid_background.gd").new()
	add_child(grid)
	grid.set_camera(cam)

	# Glow on all player outlines
	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = load("res://shaders/glow_outline.gdshader")
	for p in players:
		var outline := p.visual.get_node_or_null("Outline") as Line2D
		if outline:
			outline.material = glow_mat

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
	if not dead:
		stage_mgr.update(_delta)
		score_hud.update_stage_timer(stage_mgr.STAGE_DURATION - stage_mgr.stage_timer)
		score_hud.update_score(scroll_manager.score)
		score_hud.update_distance(scroll_manager.distance)
		var total_landings := 0
		for p in players:
			total_landings += p.platforms_landed
		score_hud.update_landings(total_landings)
		score_hud.update_state(_get_alive_status())
	else:
		if Input.is_action_just_pressed("jump") or _touch_restart:
			get_tree().change_scene_to_file("res://levels/test_level.tscn")
		elif Input.is_action_just_pressed("back"):
			get_tree().change_scene_to_file("res://ui/title_screen.tscn")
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
	if _touch_controls:
		_touch_controls.set_hidden(true)
	var is_new := SaveData.submit_score(scroll_manager.score, final_distance, _total_landings())
	score_hud.show_death(scroll_manager.score, final_distance, _total_landings(), is_new)


func _total_landings() -> int:
	var total := 0
	for p in players:
		total += p.platforms_landed
	return total
