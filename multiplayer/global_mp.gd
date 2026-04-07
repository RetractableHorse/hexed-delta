extends Node
## Global multiplayer state — players dict, connection signals, data sync.
## Adapted from Cooties' Global.gd pattern.

var _steam: Node  # SteamInit autoload — resolved at runtime

func _get_steam() -> Node:
	if not _steam:
		_steam = get_node_or_null("/root/SteamInit")
	return _steam

signal change_level_to(scene_path: String)
signal player_info_updated(peer_id: int)
signal players_synced
signal connection_failed

const PLAYER_COLORS := [
	Color(0, 0.9, 0.8),    # Cyan
	Color(0.9, 0, 0.8),    # Magenta
	Color(0.9, 0.8, 0),    # Yellow
	Color(0, 0.9, 0.4),    # Green
]
const OUTLINE_COLORS := [
	Color(0.4, 1, 0.95),
	Color(1, 0.4, 0.95),
	Color(1, 0.95, 0.4),
	Color(0.4, 1, 0.6),
]

var ip_address := "127.0.0.1"

# {peer_id: {name: String, color_index: int, score: float, ready: bool}}
var players: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func change_level(scene_path: String) -> void:
	change_level_to.emit(scene_path)


# ═══════════════════════════════════════════════════════
# PEER CALLBACKS
# ═══════════════════════════════════════════════════════

func _on_peer_connected(peer_id: int) -> void:
	print("[GlobalMP] Peer connected: %d (is_server: %s)" % [peer_id, multiplayer.is_server()])


func _on_peer_disconnected(peer_id: int) -> void:
	print("[GlobalMP] Peer disconnected: %d" % peer_id)
	players.erase(peer_id)
	if multiplayer.is_server():
		# Tell all remaining clients about the updated player list
		_broadcast_all_players()
	if peer_id == 1:
		change_level("res://ui/title_screen.tscn")


func _on_connected_to_server() -> void:
	# CLIENT ONLY — we just connected to the host
	var local_id := multiplayer.get_unique_id()
	print("[GlobalMP] Connected to server as peer %d" % local_id)

	var player_name := str(local_id)
	var steam := _get_steam()
	if steam and steam.steam_running:
		player_name = steam.steam_name

	# Send our info to the server
	_register_with_server.rpc_id(1, player_name)


func _on_connection_failed() -> void:
	print("[GlobalMP] Connection failed")
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	print("[GlobalMP] Server disconnected")
	clear_players()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	change_level("res://ui/title_screen.tscn")


# ═══════════════════════════════════════════════════════
# RPCs — Clean server-authoritative sync
# ═══════════════════════════════════════════════════════

@rpc("any_peer", "call_remote", "reliable")
func _register_with_server(player_name: String) -> void:
	# SERVER ONLY — a client is telling us who they are
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	print("[GlobalMP] Server: registering peer %d as '%s'" % [sender_id, player_name])
	players[sender_id] = _make_player_data(player_name)
	_assign_colors()
	# Send the COMPLETE player list to ALL clients (including the new one)
	_broadcast_all_players()
	# Also update host UI
	for pid in players:
		player_info_updated.emit(pid)


func _broadcast_all_players() -> void:
	# SERVER ONLY — sends the full player dict to every connected client
	if not multiplayer.is_server():
		return
	print("[GlobalMP] Server: broadcasting %d players to all clients" % players.size())
	_receive_all_players.rpc(players)


@rpc("authority", "call_local", "reliable")
func _receive_all_players(player_data: Dictionary) -> void:
	# ALL PEERS (including server via call_local) — receive the authoritative player list
	print("[GlobalMP] Received full player list: %d players — %s" % [player_data.size(), player_data.keys()])
	players = player_data.duplicate(true)
	for pid in players:
		player_info_updated.emit(pid)
	players_synced.emit()


@rpc("any_peer", "call_local", "reliable")
func set_player_ready(peer_id: int, is_ready: bool) -> void:
	# Server-authoritative: validate sender, update, then broadcast to all
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	if sender != peer_id:
		return  # Reject — can't set someone else's ready state
	if players.has(peer_id):
		players[peer_id]["ready"] = is_ready
		_broadcast_all_players()


# ═══════════════════════════════════════════════════════
# HELPERS
# ═══════════════════════════════════════════════════════

func add_local_player() -> void:
	var local_id := multiplayer.get_unique_id()
	var player_name := str(local_id)
	var steam := _get_steam()
	if steam and steam.steam_running:
		player_name = steam.steam_name

	if not players.has(local_id):
		players[local_id] = _make_player_data(player_name)
	else:
		players[local_id]["name"] = player_name

	_assign_colors()

	if multiplayer.is_server():
		_broadcast_all_players()
		players_synced.emit()


@rpc("any_peer", "call_local", "reliable")
func _set_player_name(peer_id: int, player_name: String) -> void:
	# Server validates sender owns this peer_id
	if multiplayer.is_server():
		var sender := multiplayer.get_remote_sender_id()
		if sender == 0:
			sender = multiplayer.get_unique_id()
		if sender != peer_id:
			return
	if players.has(peer_id):
		players[peer_id]["name"] = player_name
	if multiplayer.is_server():
		_broadcast_all_players()
	player_info_updated.emit(peer_id)


func _assign_colors() -> void:
	var idx := 0
	for pid in players:
		players[pid]["color_index"] = idx % PLAYER_COLORS.size()
		idx += 1


func _make_player_data(display_name: String) -> Dictionary:
	return {
		"name": display_name,
		"color_index": 0,
		"score": 0.0,
		"ready": false,
	}


func get_player_name(peer_id: int) -> String:
	if players.has(peer_id):
		return players[peer_id].get("name", str(peer_id))
	return str(peer_id)


func get_player_color(peer_id: int) -> Color:
	if players.has(peer_id):
		var idx : int = players[peer_id].get("color_index", 0)
		return PLAYER_COLORS[idx % PLAYER_COLORS.size()]
	return PLAYER_COLORS[0]


func get_outline_color(peer_id: int) -> Color:
	if players.has(peer_id):
		var idx : int = players[peer_id].get("color_index", 0)
		return OUTLINE_COLORS[idx % OUTLINE_COLORS.size()]
	return OUTLINE_COLORS[0]


func are_all_ready() -> bool:
	if players.size() < 2:
		return false
	for pid in players:
		if not players[pid].get("ready", false):
			return false
	return true


func clear_players() -> void:
	players.clear()


func reset_scores() -> void:
	for pid in players:
		players[pid]["score"] = 0.0
