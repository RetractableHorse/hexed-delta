extends MultiplayerSpawner
## Spawns networked players. Server spawns all, Godot replicates to clients.

const PLAYER_SCENE := preload("res://player/player.tscn")

@onready var players_node: Node = $Players
var spawn_x_start := 60.0
var _gmp: Node


func _ready() -> void:
	_gmp = get_node("/root/GlobalMP")
	spawn_function = spawn_player
	spawn_path = NodePath("Players")

	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	if multiplayer.is_server():
		for peer_id in _gmp.players:
			call_deferred("spawn", peer_id)


func spawn_player(peer_id: int) -> CharacterBody2D:
	var player : CharacterBody2D = PLAYER_SCENE.instantiate()

	player.set_multiplayer_authority(peer_id)
	player.name = str(peer_id)
	player.position = Vector2(spawn_x_start, 305)
	spawn_x_start += 20.0

	player.player_color = _gmp.get_player_color(peer_id)
	player.outline_color = _gmp.get_outline_color(peer_id)
	player.player_index = 0

	player.input_enabled = (peer_id == multiplayer.get_unique_id())

	if peer_id != multiplayer.get_unique_id():
		player.set_physics_interpolation_mode(Node.PHYSICS_INTERPOLATION_MODE_ON)
		var cam := player.get_node_or_null("Camera2D")
		if cam:
			cam.queue_free()

	return player


func _on_peer_disconnected(peer_id: int) -> void:
	var player := players_node.get_node_or_null(str(peer_id))
	if player:
		player.queue_free()


func get_all_players() -> Array[CharacterBody2D]:
	var result : Array[CharacterBody2D] = []
	for child in players_node.get_children():
		if child is CharacterBody2D:
			result.append(child)
	return result


func get_local_player() -> CharacterBody2D:
	var local_id := multiplayer.get_unique_id()
	return players_node.get_node_or_null(str(local_id))
