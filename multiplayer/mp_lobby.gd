extends Control
## Multiplayer lobby — shows connected players, ready up, start game.

const StyledButtonScript = preload("res://ui/styled_button.gd")

var _players_box: VBoxContainer
var _status_label: Label
var _ready_btn: Button
var _start_btn: Button
var _gmp: Node
var _steam: Node


func _ready() -> void:
	_gmp = get_node("/root/GlobalMP")
	_steam = get_node("/root/SteamInit")

	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	ScreenStyle.apply(self)

	# Center container
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center.offset_left = -100
	center.offset_top = 30
	center.offset_right = 100
	center.offset_bottom = 330
	center.add_theme_constant_override("separation", 8)
	add_child(center)

	var title := Label.new()
	title.text = "LOBBY"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0, 0.9, 0.8))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	_players_box = VBoxContainer.new()
	_players_box.add_theme_constant_override("separation", 4)
	_players_box.custom_minimum_size = Vector2(160, 60)
	center.add_child(_players_box)

	var btn_box := HBoxContainer.new()
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_box.add_theme_constant_override("separation", 8)
	center.add_child(btn_box)

	_ready_btn = StyledButtonScript.new()
	_ready_btn.text = "READY"
	_ready_btn.pressed.connect(_on_ready_pressed)
	btn_box.add_child(_ready_btn)

	_start_btn = StyledButtonScript.new()
	_start_btn.text = "START"
	_start_btn.visible = multiplayer.is_server()
	_start_btn.pressed.connect(_on_start_pressed)
	btn_box.add_child(_start_btn)

	var disconnect_btn := StyledButtonScript.new()
	disconnect_btn.text = "LEAVE"
	disconnect_btn.pressed.connect(_on_disconnect)
	btn_box.add_child(disconnect_btn)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 8)
	_status_label.add_theme_color_override("font_color", Color(0.5, 1, 0.9, 0.5))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_status_label)

	multiplayer.peer_connected.connect(func(_id: int): _refresh_player_list())
	multiplayer.peer_disconnected.connect(func(_id: int): _refresh_player_list())
	_gmp.player_info_updated.connect(func(_id: int): _refresh_player_list())
	_gmp.players_synced.connect(_refresh_player_list)

	_refresh_player_list()
	# Safety refresh in case sync data arrives slightly late
	get_tree().create_timer(1.0).timeout.connect(_refresh_player_list)

	if _steam.steam_running and _steam.lobby_id > 0:
		if multiplayer.is_server():
			Steam.setLobbyJoinable(_steam.lobby_id, true)
		_status_label.text = "Steam Lobby: %d" % _steam.lobby_id
	elif multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		if multiplayer.is_server():
			_status_label.text = "Hosting on port 7777"
		else:
			_status_label.text = "Connected to: %s" % _gmp.ip_address

	_ready_btn.call_deferred("grab_focus")


func _refresh_player_list() -> void:
	for child in _players_box.get_children():
		child.queue_free()

	for peer_id in _gmp.players:
		var data : Dictionary = _gmp.players[peer_id]
		var lbl := Label.new()
		var ready_text := " [READY]" if data.get("ready", false) else ""
		var host_text := " (HOST)" if peer_id == 1 else ""
		var color_idx : int = data.get("color_index", 0)
		var color : Color = _gmp.PLAYER_COLORS[color_idx % _gmp.PLAYER_COLORS.size()]

		lbl.text = "%s%s%s" % [data.get("name", str(peer_id)), host_text, ready_text]
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", color)
		_players_box.add_child(lbl)

	if multiplayer.is_server():
		_start_btn.visible = true
		_start_btn.disabled = not _gmp.are_all_ready()


func _on_ready_pressed() -> void:
	var local_id := multiplayer.get_unique_id()
	var current : bool = _gmp.players.get(local_id, {}).get("ready", false)
	_gmp.set_player_ready.rpc_id(1, local_id, not current)
	_ready_btn.text = "UNREADY" if not current else "READY"


func _on_start_pressed() -> void:
	if not multiplayer.is_server():
		return
	if not _gmp.are_all_ready():
		_status_label.text = "Not all players are ready"
		return

	if _steam.steam_running and _steam.lobby_id > 0:
		Steam.setLobbyJoinable(_steam.lobby_id, false)

	_start_game.rpc()


@rpc("authority", "call_local", "reliable")
func _start_game() -> void:
	_gmp.change_level("res://multiplayer/mp_game.tscn")


func _on_disconnect() -> void:
	if _steam.steam_running and _steam.lobby_id > 0:
		Steam.leaveLobby(_steam.lobby_id)
		_steam.peer = null

	_gmp.clear_players()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_gmp.change_level("res://multiplayer/mp_menu.tscn")
