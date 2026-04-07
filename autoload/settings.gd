extends Node
## Persists audio volume settings.

const SAVE_PATH := "user://settings.dat"

var master_volume := 1.0  # 0.0 - 1.0
var music_volume := 0.8
var sfx_volume := 1.0
var force_touch := false  # Show touch controls on non-mobile platforms
var survive_mode := false  # RPS Survivor mode
var secrets_unlocked := false  # Hidden code unlocks this

# Secret modifiers — toggled from the secrets menu
var secret_moon_gravity := false
var secret_mega_jump := false
var secret_super_speed := false
var secret_infinite_dash := false
var secret_invincible := false
var secret_one_hit_kills := false
var secret_rapid_fire := false
var secret_all_upgrades := false
var secret_giant := false
var secret_tiny := false
var secret_doubletime := false

# Game mode — set from title screen before starting
var player_count := 1  # 1 = solo, 2-4 = couch co-op
var player_devices: Array[int] = [-1]  # -1 = keyboard, 0+ = gamepad index


func _ready() -> void:
	load_settings()
	apply_volumes()
	_apply_focus_theme()


func _apply_focus_theme() -> void:
	# Override the default focus outline to match the digital aesthetic
	var focus_style := StyleBoxFlat.new()
	focus_style.bg_color = Color(0, 0, 0, 0)  # Transparent fill
	focus_style.border_color = Color(0, 0.9, 0.8, 0.6)
	focus_style.border_width_left = 1
	focus_style.border_width_right = 1
	focus_style.border_width_top = 1
	focus_style.border_width_bottom = 1
	focus_style.corner_radius_top_left = 0
	focus_style.corner_radius_top_right = 0
	focus_style.corner_radius_bottom_left = 0
	focus_style.corner_radius_bottom_right = 0

	# Apply to all common control types
	var theme := ThemeDB.get_project_theme()
	if theme:
		theme.set_stylebox("focus", "Button", focus_style)
		theme.set_stylebox("focus", "HSlider", focus_style)
		theme.set_stylebox("focus", "CheckButton", focus_style)
		theme.set_stylebox("focus", "LineEdit", focus_style)


func set_master(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume("Master", master_volume)
	save_settings()


func set_music(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume("Music", music_volume)
	save_settings()


func set_sfx(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume("SFX", sfx_volume)
	save_settings()


func apply_volumes() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	if linear <= 0.01:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


func save_settings() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_var(master_volume)
		file.store_var(music_volume)
		file.store_var(sfx_volume)
		file.store_var(force_touch)


func load_settings() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file or file.get_length() < 12:
		return
	var v1 = file.get_var()
	var v2 = file.get_var()
	var v3 = file.get_var()
	if v1 != null:
		master_volume = v1
	if v2 != null:
		music_volume = v2
	if v3 != null:
		sfx_volume = v3
	var v4 = file.get_var()
	if v4 is bool:
		force_touch = v4
