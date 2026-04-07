extends Control
## Title screen — connects buttons, runs animations.

@onready var high_score_label: Label = %HighScore
@onready var solo_btn: Button = %Solo
@onready var coop_btn: Button = %CoOp
@onready var multi_btn: Button = %Multiplayer
@onready var audio_btn: Button = %Audio
@onready var fullscreen_btn: Button = %Fullscreen
@onready var quit_btn: Button = %Quit
@onready var title_label: Label = %Title
@onready var subtitle_label: Label = %Subtitle
@onready var hero_triangle: Node2D = %HeroTriangle
@onready var button_box: VBoxContainer = %ButtonBox

var _vol_menu: CanvasLayer
var _glitch_timer := 3.0
var _original_title := "HEXED DELTA"


func _ready() -> void:
	Engine.time_scale = 1.0
	_update_high_score()

	solo_btn.pressed.connect(func(): _start_game(1))
	coop_btn.pressed.connect(func(): _start_game(2))
	multi_btn.disabled = true
	multi_btn.tooltip_text = "Coming soon"
	multi_btn.modulate = Color(1, 1, 1, 0.4)
	fullscreen_btn.pressed.connect(_toggle_fullscreen)
	quit_btn.pressed.connect(func(): get_tree().quit())

	_vol_menu = preload("res://ui/volume_menu.gd").new()
	add_child(_vol_menu)
	audio_btn.pressed.connect(_vol_menu.toggle)

	solo_btn.call_deferred("grab_focus")
	_animate_entrance()


func _process(delta: float) -> void:
	# Spin + float the hero triangle
	if hero_triangle:
		hero_triangle.rotation += delta * 0.3
		hero_triangle.position.y += sin(Time.get_ticks_msec() * 0.001) * 0.15

	# Periodic title glitch
	_glitch_timer -= delta
	if _glitch_timer <= 0:
		_glitch_timer = randf_range(2.0, 5.0)
		_glitch_title()


func _glitch_title() -> void:
	if not title_label:
		return
	var glitch_chars := "!@#$%^&*<>{}[]|/\\~"
	var corrupted := ""
	for i in _original_title.length():
		if randf() < 0.3:
			corrupted += glitch_chars[randi() % glitch_chars.length()]
		else:
			corrupted += _original_title[i]
	title_label.text = corrupted
	title_label.add_theme_color_override("font_color", Color(1, 0.2, 0.5))

	var tw := create_tween()
	tw.tween_interval(0.06)
	tw.tween_callback(func():
		title_label.text = _original_title
		title_label.add_theme_color_override("font_color", Color(0, 0.9, 0.8))
	)


func _animate_entrance() -> void:
	# Title drops in
	if title_label:
		title_label.modulate.a = 0
		var tw := create_tween()
		tw.tween_property(title_label, "modulate:a", 1.0, 0.5).set_delay(0.2)

	# Subtitle fades
	if subtitle_label:
		subtitle_label.modulate.a = 0
		var tw := create_tween()
		tw.tween_property(subtitle_label, "modulate:a", 0.6, 0.4).set_delay(0.5)

	# High score fades
	if high_score_label:
		high_score_label.modulate.a = 0
		var tw := create_tween()
		tw.tween_property(high_score_label, "modulate:a", 1.0, 0.3).set_delay(0.7)

	# Buttons stagger in
	if button_box:
		var delay := 0.8
		for child in button_box.get_children():
			if child is Button:
				child.modulate.a = 0
				var tw := create_tween()
				tw.tween_property(child, "modulate:a", 1.0, 0.2).set_delay(delay)
				delay += 0.05

	# Triangle scales in
	if hero_triangle:
		hero_triangle.scale = Vector2.ZERO
		var tw := create_tween()
		tw.tween_property(hero_triangle, "scale", Vector2.ONE, 0.6).set_delay(0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)


func _update_high_score() -> void:
	if SaveData.high_score > 0:
		high_score_label.text = "BEST: %d  |  %dm  |  %d landings\n%d deaths" % [int(SaveData.high_score), int(SaveData.high_score_distance / 10.0), SaveData.high_score_landings, SaveData.total_deaths]
	elif SaveData.total_deaths > 0:
		high_score_label.text = "%d deaths" % SaveData.total_deaths
	else:
		high_score_label.text = ""


func _start_game(count: int) -> void:
	Settings.player_count = count
	if count > 1:
		get_tree().change_scene_to_file("res://ui/device_select.tscn")
	else:
		Settings.player_devices = [-1]
		get_tree().change_scene_to_file("res://levels/test_level.tscn")


func _start_multiplayer() -> void:
	get_tree().change_scene_to_file("res://multiplayer/mp_main.tscn")


func _toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
