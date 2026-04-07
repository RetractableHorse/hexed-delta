extends Node
## Music manager — plays random tracks from a playlist, shows notification banners.
## Register as an autoload.

## Array of TrackMetadata resources. Fill in the editor or via code.
@export var playlist: Array[TrackMetadata] = []

var _last_played_index := -1
var _notification_scene := preload("res://ui/music_notification.gd")


func play_random_track() -> void:
	if playlist.is_empty():
		return

	# Pick a random track, avoid repeating the last one
	var index := _last_played_index
	if playlist.size() > 1:
		while index == _last_played_index:
			index = randi() % playlist.size()
	else:
		index = 0

	play_track(index)


func play_track(index: int) -> void:
	if index < 0 or index >= playlist.size():
		return

	var track := playlist[index]
	if not track or not track.stream:
		return

	_last_played_index = index
	Audio.play_music(track.stream)
	Audio.current_track = track

	_show_notification(track)

	# When the track finishes, play the next random one
	if Audio.music_player:
		if not Audio.music_player.finished.is_connected(_on_track_finished):
			Audio.music_player.finished.connect(_on_track_finished)


func _on_track_finished() -> void:
	play_random_track()


func _show_notification(track: TrackMetadata) -> void:
	var notification := MusicNotification.new()
	notification.track_title = track.title
	notification.track_artist = track.artist
	notification.album_art = track.cover_art

	var canvas := CanvasLayer.new()
	canvas.layer = 50
	add_child(canvas)
	canvas.add_child(notification)

	notification.finished.connect(func(): canvas.queue_free())
