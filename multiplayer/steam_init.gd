extends Node
## Steam initialization — LAZY. Does NOT init on startup.
## Call ensure_initialized() only when entering multiplayer.

var steam_running := false
var lobby_id: int = 0
var peer = null
var steam_name := "Player"
var _init_attempted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Do NOT init Steam here — it steals the controller


func ensure_initialized() -> bool:
	## Call this before any Steam operation. Returns true if Steam is available.
	if steam_running:
		return true
	if _init_attempted:
		return false
	_init_attempted = true

	if not ClassDB.class_exists(&"SteamMultiplayerPeer"):
		print("[SteamInit] SteamMultiplayerPeer not available — ENet only")
		return false

	peer = ClassDB.instantiate(&"SteamMultiplayerPeer")

	if not Engine.has_singleton("Steam"):
		print("[SteamInit] Steam singleton not available — ENet only")
		return false

	var init_result : Dictionary = Steam.steamInitEx(480)
	print("[SteamInit] Steam init: %s" % init_result)

	if init_result.get("status", -1) > 0:
		print("[SteamInit] Steam not running — ENet fallback")
		return false

	steam_running = true
	steam_name = Steam.getPersonaName()
	# Fully shut down SteamInput so it doesn't steal controllers from Godot
	Steam.inputShutdown()
	# Some GodotSteam versions need a frame before input is fully released
	if Engine.get_singleton("Steam").has_method("inputInit"):
		Engine.get_singleton("Steam").inputInit()
		Engine.get_singleton("Steam").inputShutdown()
	print("[SteamInit] Steam ready — %s (controller released)" % steam_name)
	return true


var run_callbacks := true

func _process(_delta: float) -> void:
	if steam_running and run_callbacks:
		Steam.run_callbacks()
