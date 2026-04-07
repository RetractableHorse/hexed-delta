extends Node
## Audio manager — music player + pooled SFX.

var music_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var pool_size: int = 12
var pool_index: int = 0

# Currently playing track metadata (for notification display)
var current_track: Resource = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	music_player = AudioStreamPlayer.new()
	music_player.bus = &"Music"
	add_child(music_player)

	for i in pool_size:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		sfx_pool.append(player)


func play_music(stream: AudioStream, from_position: float = 0.0) -> void:
	if music_player and music_player.stream == stream and music_player.playing:
		return
	stop_music()
	music_player = AudioStreamPlayer.new()
	music_player.stream = stream
	music_player.bus = "Music"
	add_child(music_player)
	music_player.play(from_position)


func stop_music() -> void:
	if music_player:
		music_player.stop()
		music_player.queue_free()
		music_player = null


func fade_music(duration: float = 1.0) -> void:
	if not music_player or not music_player.playing:
		return
	var tw := create_tween()
	tw.tween_property(music_player, "volume_db", -40.0, duration)
	tw.tween_callback(music_player.stop)
	tw.tween_callback(func(): music_player.volume_db = 0)


func play_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	var player := sfx_pool[pool_index]
	player.stream = stream
	player.pitch_scale = 1.0
	player.play()
	pool_index = (pool_index + 1) % pool_size


func play_sfx_pitched(stream: AudioStream, pitch: float) -> void:
	if stream == null:
		return
	var player := sfx_pool[pool_index]
	player.stream = stream
	player.pitch_scale = pitch
	player.play()
	pool_index = (pool_index + 1) % pool_size
