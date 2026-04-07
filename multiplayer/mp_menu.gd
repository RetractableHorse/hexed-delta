extends Control
## Multiplayer menu — Host or Join via ENet or Steam.

const StyledButtonScript = preload("res://ui/styled_button.gd")

enum Backend { ENET, STEAM }

var _backend := Backend.ENET
var _ip_input: LineEdit
var _status_label: Label
var _lobby_list_box: VBoxContainer
var _gmp: Node
var _steam: Node


func _ready() -> void:
	_gmp = get_node("/root/GlobalMP")
	_steam = get_node("/root/SteamInit")
	_steam.ensure_initialized()

	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	ScreenStyle.apply(self)

	# Center container for all content
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center.offset_left = -80
	center.offset_top = 30
	center.offset_right = 80
	center.offset_bottom = 330
	center.add_theme_constant_override("separation", 8)
	add_child(center)

	# Title
	var title := Label.new()
	title.text = "MULTIPLAYER"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0, 0.9, 0.8))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	# Backend selector
	var backend_box := HBoxContainer.new()
	backend_box.alignment = BoxContainer.ALIGNMENT_CENTER
	backend_box.add_theme_constant_override("separation", 8)
	center.add_child(backend_box)

	var enet_btn := StyledButtonScript.new()
	enet_btn.text = "ENET (LAN)"
	enet_btn.pressed.connect(func(): _set_backend(Backend.ENET))
	backend_box.add_child(enet_btn)

	var steam_btn := StyledButtonScript.new()
	steam_btn.text = "STEAM"
	steam_btn.disabled = not _steam.steam_running
	steam_btn.pressed.connect(func(): _set_backend(Backend.STEAM))
	backend_box.add_child(steam_btn)

	# Host
	var host_btn := StyledButtonScript.new()
	host_btn.text = "HOST GAME"
	host_btn.pressed.connect(_on_host)
	center.add_child(host_btn)

	# Join row
	var ip_box := HBoxContainer.new()
	ip_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ip_box.add_theme_constant_override("separation", 4)
	center.add_child(ip_box)

	_ip_input = LineEdit.new()
	_ip_input.text = "127.0.0.1"
	_ip_input.placeholder_text = "IP Address"
	_ip_input.custom_minimum_size = Vector2(80, 18)
	_ip_input.add_theme_font_size_override("font_size", 9)
	ip_box.add_child(_ip_input)

	var join_btn := StyledButtonScript.new()
	join_btn.text = "JOIN"
	join_btn.pressed.connect(_on_join)
	ip_box.add_child(join_btn)

	# Steam lobby list
	_lobby_list_box = VBoxContainer.new()
	_lobby_list_box.add_theme_constant_override("separation", 2)
	center.add_child(_lobby_list_box)

	var refresh_btn := StyledButtonScript.new()
	refresh_btn.text = "FIND LOBBIES"
	refresh_btn.pressed.connect(_on_refresh_lobbies)
	center.add_child(refresh_btn)

	# Back
	var back_btn := StyledButtonScript.new()
	back_btn.text = "BACK"
	back_btn.pressed.connect(_on_back)
	center.add_child(back_btn)

	# Status at bottom
	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 8)
	_status_label.add_theme_color_override("font_color", Color(0.5, 1, 0.9, 0.5))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_status_label.offset_top = -20
	add_child(_status_label)

	if _steam.steam_running:
		Steam.lobby_match_list.connect(_on_steam_lobby_match_list)
		Steam.lobby_created.connect(_on_steam_lobby_created)
		Steam.lobby_joined.connect(_on_steam_lobby_joined)

	host_btn.call_deferred("grab_focus")


func _set_backend(b: Backend) -> void:
	_backend = b
	_status_label.text = "Backend: %s" % ("STEAM" if b == Backend.STEAM else "ENET")


func _on_host() -> void:
	match _backend:
		Backend.ENET:
			var peer := ENetMultiplayerPeer.new()
			var err := peer.create_server(7777, 4)
			if err != OK:
				_status_label.text = "Failed to create server: %s" % error_string(err)
				return
			multiplayer.multiplayer_peer = peer
			_gmp.add_local_player()
			_status_label.text = "Hosting on port 7777"
			_gmp.change_level("res://multiplayer/mp_lobby.tscn")

		Backend.STEAM:
			_status_label.text = "Creating Steam lobby..."
			Steam.createLobby(Steam.LOBBY_TYPE_PUBLIC, 4)


func _on_steam_lobby_created(connected: int, lobby_id: int) -> void:
	if connected != 1:
		_status_label.text = "Steam lobby creation failed"
		return
	_steam.lobby_id = lobby_id
	_steam.peer.create_host(0)
	multiplayer.multiplayer_peer = _steam.peer
	Steam.setLobbyJoinable(lobby_id, true)
	Steam.setLobbyData(lobby_id, "name", _steam.steam_name + "'s lobby")
	Steam.setLobbyData(lobby_id, "game", "HexedDelta")
	Steam.allowP2PPacketRelay(true)
	_gmp.add_local_player()
	_gmp.change_level("res://multiplayer/mp_lobby.tscn")


func _on_join() -> void:
	match _backend:
		Backend.ENET:
			var peer := ENetMultiplayerPeer.new()
			var err := peer.create_client(_ip_input.text, 7777)
			if err != OK:
				_status_label.text = "Failed to connect: %s" % error_string(err)
				return
			_gmp.ip_address = _ip_input.text
			multiplayer.multiplayer_peer = peer
			_status_label.text = "Connecting to %s..." % _ip_input.text
			var synced := false
			_gmp.players_synced.connect(func(): synced = true, CONNECT_ONE_SHOT)
			_gmp.connection_failed.connect(func(): synced = true, CONNECT_ONE_SHOT)
			for _i in 100:  # 10s timeout
				if synced:
					break
				await get_tree().create_timer(0.1).timeout
			if _gmp.players.is_empty():
				_status_label.text = "Connection failed or timed out"
				multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
				return
			_gmp.change_level("res://multiplayer/mp_lobby.tscn")
		Backend.STEAM:
			pass


func _on_refresh_lobbies() -> void:
	if not _steam.steam_running:
		_status_label.text = "Steam not available"
		return
	for child in _lobby_list_box.get_children():
		child.queue_free()
	Steam.addRequestLobbyListDistanceFilter(Steam.LOBBY_DISTANCE_FILTER_WORLDWIDE)
	Steam.addRequestLobbyListStringFilter("game", "HexedDelta", Steam.LOBBY_COMPARISON_EQUAL)
	Steam.requestLobbyList()
	_status_label.text = "Searching..."


func _on_steam_lobby_match_list(lobbies: Array) -> void:
	_status_label.text = "Found %d lobbies" % lobbies.size()
	for lobby_id in lobbies:
		var lobby_name : String = Steam.getLobbyData(lobby_id, "name")
		var lobby_players : int = Steam.getNumLobbyMembers(lobby_id)
		var btn := StyledButtonScript.new()
		btn.text = "%s (%d)" % [lobby_name, lobby_players]
		var lid : int = lobby_id
		btn.pressed.connect(func(): _join_steam_lobby(lid))
		_lobby_list_box.add_child(btn)


func _join_steam_lobby(lobby_id: int) -> void:
	_status_label.text = "Joining lobby..."
	Steam.joinLobby(lobby_id)


func _on_steam_lobby_joined(lobby_id: int, _permissions: int, _locked: bool, _response: int) -> void:
	if Steam.getLobbyOwner(lobby_id) == Steam.getSteamID():
		_gmp.change_level("res://multiplayer/mp_lobby.tscn")
		return
	_steam.lobby_id = lobby_id
	_steam.peer.connect_to_lobby(lobby_id)
	multiplayer.multiplayer_peer = _steam.peer
	var synced := false
	_gmp.players_synced.connect(func(): synced = true, CONNECT_ONE_SHOT)
	_gmp.connection_failed.connect(func(): synced = true, CONNECT_ONE_SHOT)
	for _i in 100:  # 10s timeout
		if synced:
			break
		await get_tree().create_timer(0.1).timeout
	if _gmp.players.is_empty():
		_status_label.text = "Connection failed or timed out"
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		return
	_gmp.change_level("res://multiplayer/mp_lobby.tscn")


func _on_back() -> void:
	_gmp.clear_players()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().change_scene_to_file("res://ui/title_screen.tscn")
