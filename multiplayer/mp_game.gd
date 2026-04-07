extends Node2D
## Multiplayer game scene — host drives scroll, all players share the same run.

@onready var player_spawner = $PlayerSpawner
@onready var scroll_manager: Node2D = $ScrollManager
@onready var platform_spawner: Node2D = $PlatformSpawner
@onready var score_hud: CanvasLayer = $ScoreHUD

var cam: Camera2D
var stage_mgr: Node
var dead := false
var _gmp: Node


func _ready() -> void:
	Engine.time_scale = 1.0
	_gmp = get_node("/root/GlobalMP")

	# Wait for players to actually spawn (up to 5s)
	for _i in 50:
		if not player_spawner.get_all_players().is_empty():
			break
		await get_tree().create_timer(0.1).timeout

	var all_players : Array[CharacterBody2D] = player_spawner.get_all_players()
	var local_player : CharacterBody2D = player_spawner.get_local_player()

	if all_players.is_empty():
		push_error("[MPGame] No players spawned")
		return

	cam = local_player.get_node_or_null("Camera2D") if local_player else null
	if not cam:
		cam = Camera2D.new()
		cam.position_smoothing_enabled = false
		add_child(cam)

	# Detach camera from player for all peers
	if cam.get_parent() != self and cam.get_parent() != get_parent():
		var cam_global := cam.global_position
		cam.get_parent().remove_child(cam)
		add_child(cam)
		cam.global_position = cam_global
	cam.position_smoothing_enabled = false
	if "cutscene_active" in cam:
		cam.cutscene_active = true

	if multiplayer.is_server():
		scroll_manager.start(all_players[0], cam, platform_spawner)
		scroll_manager.set_players(all_players)
		platform_spawner.set_players(all_players)
		scroll_manager.player_died.connect(_on_player_died)
	else:
		# Client: platforms arrive via RPC from host, don't generate locally
		platform_spawner.is_client_mode = true
		scroll_manager.running = false

	var bg := get_node_or_null("Background")
	if bg:
		bg.z_index = -10

	var grid := preload("res://levels/grid_background.gd").new()
	add_child(grid)
	grid.set_camera(cam)

	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = load("res://shaders/glow_outline.gdshader")
	for p in all_players:
		var outline := p.visual.get_node_or_null("Outline") as Line2D
		if outline:
			outline.material = glow_mat

	if not all_players.is_empty():
		var body := all_players[0].visual.get_node_or_null("Body") as Polygon2D
		var outline := all_players[0].visual.get_node_or_null("Outline") as Line2D
		stage_mgr = preload("res://levels/stage_manager.gd").new()
		add_child(stage_mgr)
		stage_mgr.setup(bg, body, outline, platform_spawner)
		stage_mgr.stage_changed.connect(_on_stage_changed)

	var pause := preload("res://ui/pause_menu.gd").new()
	add_child(pause)

	_start_music.call_deferred()

	for i in all_players.size():
		for j in range(i + 1, all_players.size()):
			all_players[i].add_collision_exception_with(all_players[j])


func _start_music() -> void:
	await get_tree().create_timer(0.1).timeout
	if MusicManager.playlist.size() > 0 and (not Audio.music_player or not Audio.music_player.playing):
		MusicManager.play_random_track()


func _physics_process(_delta: float) -> void:
	if not dead:
		if stage_mgr:
			stage_mgr.update(_delta)
			score_hud.update_stage_timer(stage_mgr.STAGE_DURATION - stage_mgr.stage_timer)

		# Clients: drive camera from synced scroll_x, track local player Y
		if not multiplayer.is_server() and cam:
			var target_x : float = scroll_manager.scroll_x
			var diff_x := absf(cam.global_position.x - target_x)
			if diff_x > 50.0:
				cam.global_position.x = target_x  # Snap if too far behind
			else:
				cam.global_position.x = lerpf(cam.global_position.x, target_x, 12.0 * _delta)
			var local_p : CharacterBody2D = player_spawner.get_local_player()
			if local_p and local_p.is_on_floor():
				cam.global_position.y = lerpf(cam.global_position.y, local_p.global_position.y, 4.0 * _delta)
			# Client cleanup only — platforms arrive via RPC, but old ones need despawning
			var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
			var left_edge : float = scroll_manager.scroll_x - vp_w * 0.5 - 100.0
			var ci := 0
			while ci < platform_spawner.platforms.size():
				var plat : StaticBody2D = platform_spawner.platforms[ci]
				if not is_instance_valid(plat):
					platform_spawner.platforms.remove_at(ci)
					continue
				if plat.global_position.x + 120 < left_edge:
					plat.queue_free()
					platform_spawner.platforms.remove_at(ci)
				else:
					ci += 1

		score_hud.update_score(scroll_manager.score)
		score_hud.update_distance(scroll_manager.distance)

		var total_landings := 0
		for p in player_spawner.get_all_players():
			total_landings += p.platforms_landed
		score_hud.update_landings(total_landings)
		score_hud.update_state(_get_alive_status())
	else:
		if Input.is_action_just_pressed("jump"):
			_gmp.reset_scores()
			_gmp.change_level("res://multiplayer/mp_lobby.tscn")
		elif Input.is_action_just_pressed("back"):
			_gmp.change_level("res://multiplayer/mp_lobby.tscn")




func _get_alive_status() -> String:
	var alive := 0
	var total := 0
	for p in player_spawner.get_all_players():
		total += 1
		if not p.is_dead:
			alive += 1
	return "%d/%d alive" % [alive, total]


func _on_stage_changed(stage_num: int, stage_name: String) -> void:
	var announcement := StageAnnouncement.new()
	announcement.stage_num = stage_num
	announcement.stage_name = stage_name
	add_child(announcement)


func _on_player_died(final_distance: float) -> void:
	var all_dead := true
	for p in player_spawner.get_all_players():
		if not p.is_dead:
			all_dead = false
			break
	if not all_dead:
		return

	dead = true
	var total_landings := 0
	for p in player_spawner.get_all_players():
		total_landings += p.platforms_landed
	var is_new := SaveData.submit_score(scroll_manager.score, final_distance, total_landings)
	score_hud.show_death(scroll_manager.score, final_distance, total_landings, is_new)
	_notify_game_over.rpc(scroll_manager.score, final_distance, total_landings, is_new)


@rpc("authority", "call_remote", "reliable")
func _notify_game_over(final_score: float, final_distance: float, final_landings: int, is_new: bool) -> void:
	dead = true
	SaveData.submit_score(final_score, final_distance, final_landings)
	score_hud.show_death(final_score, final_distance, final_landings, is_new)
