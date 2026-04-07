extends Control
## Title screen — connects buttons, runs animations.

@onready var high_score_label: Label = %HighScore
@onready var solo_btn: Button = %Solo
@onready var coop_btn: Button = %CoOp
@onready var survive_btn: Button = %Survive
@onready var survive_coop_btn: Button = %SurviveCoOp
@onready var multi_btn: Button = %Multiplayer
@onready var audio_btn: Button = %Audio
@onready var fullscreen_btn: Button = %Fullscreen
@onready var quit_btn: Button = %Quit
@onready var title_label: Label = %Title
@onready var subtitle_label: Label = %Subtitle
@onready var hero_triangle: Node2D = %HeroTriangle
@onready var button_box: VBoxContainer = %ButtonBox

var _vol_menu: CanvasLayer
var _glitch_transition: CanvasLayer
var _glitch_timer := 3.0
var _original_title := "HEXED DELTA"
var _secrets_btn: Button
var _secrets_menu: CanvasLayer


func _ready() -> void:
	Engine.time_scale = 1.0

	# Glitch transition overlay
	_glitch_transition = preload("res://ui/glitch_transition.gd").new()
	add_child(_glitch_transition)
	_glitch_transition.glitch_out(0.3)  # Glitch in on arrival

	_update_high_score()

	solo_btn.pressed.connect(func(): _start_game(1))
	coop_btn.pressed.connect(func(): _start_game(2))
	survive_btn.pressed.connect(_start_survive)
	survive_coop_btn.pressed.connect(_start_survive_coop)
	multi_btn.disabled = true
	multi_btn.modulate = Color(1, 1, 1, 0.4)
	fullscreen_btn.pressed.connect(_toggle_fullscreen)
	quit_btn.pressed.connect(func(): get_tree().quit())

	_vol_menu = preload("res://ui/volume_menu.gd").new()
	add_child(_vol_menu)
	audio_btn.pressed.connect(_vol_menu.toggle)

	# Secrets menu
	_secrets_menu = preload("res://ui/secrets_menu.gd").new()
	add_child(_secrets_menu)

	# Secrets button — hidden until unlocked
	_secrets_btn = preload("res://ui/styled_button.gd").new()
	_secrets_btn.text = "// SECRETS //"
	_secrets_btn.pressed.connect(_secrets_menu.toggle)
	button_box.add_child(_secrets_btn)
	button_box.move_child(_secrets_btn, button_box.get_child_count() - 2)
	_secrets_btn.visible = Settings.secrets_unlocked

	_animate_entrance()
	# Delay focus grab until after entrance animation starts
	get_tree().create_timer(0.9).timeout.connect(func(): survive_btn.grab_focus())


func _process(delta: float) -> void:
	# Secret code check
	_check_secret_code()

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
		var stage_text := "  |  stage %d" % SaveData.highest_stage if SaveData.highest_stage > 0 else ""
		high_score_label.text = "BEST: %d  |  %dm  |  %d landings%s\n%d deaths" % [int(SaveData.high_score), int(SaveData.high_score_distance / 10.0), SaveData.high_score_landings, stage_text, SaveData.total_deaths]
	elif SaveData.total_deaths > 0:
		high_score_label.text = "%d deaths" % SaveData.total_deaths
	else:
		high_score_label.text = ""


func _start_game(count: int) -> void:
	Settings.survive_mode = false
	Settings.player_count = count
	if count > 1:
		_glitch_to("res://ui/device_select.tscn")
	else:
		Settings.player_devices = [-1]
		_glitch_to("res://levels/test_level.tscn")


func _start_multiplayer() -> void:
	get_tree().change_scene_to_file("res://multiplayer/mp_main.tscn")


func _start_survive() -> void:
	Settings.player_count = 1
	Settings.player_devices = [-1]
	Settings.survive_mode = true
	_glitch_to("res://levels/test_level.tscn")


func _start_survive_coop() -> void:
	Settings.player_count = 2
	Settings.survive_mode = true
	_glitch_to("res://ui/device_select.tscn")


func _glitch_to(scene_path: String) -> void:
	_glitch_transition.glitch_in(func():
		get_tree().change_scene_to_file(scene_path)
	)


func _check_secret_code() -> void:
	if Settings.secrets_unlocked:
		return

	# Keyboard: Shift+C
	if Input.is_key_pressed(KEY_SHIFT) and Input.is_key_pressed(KEY_C):
		_unlock_secrets()
		return

	# Controller: both triggers + all 4 face buttons held simultaneously
	for device_id in Input.get_connected_joypads():
		var lt : float = Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_LEFT)
		var rt : float = Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_RIGHT)
		if lt > 0.7 and rt > 0.7:
			if Input.is_joy_button_pressed(device_id, JOY_BUTTON_A) \
				and Input.is_joy_button_pressed(device_id, JOY_BUTTON_B) \
				and Input.is_joy_button_pressed(device_id, JOY_BUTTON_X) \
				and Input.is_joy_button_pressed(device_id, JOY_BUTTON_Y):
				_unlock_secrets()
				return


func _unlock_secrets() -> void:
	if Settings.secrets_unlocked:
		return
	Settings.secrets_unlocked = true
	_secrets_btn.visible = true
	_secrets_btn.modulate.a = 0.0

	# Glitch flash
	if _glitch_transition:
		_glitch_transition.glitch_in(func(): pass)
		await get_tree().create_timer(0.2).timeout
		_glitch_transition.glitch_out(0.3)

	# Notification
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	var notify_layer := CanvasLayer.new()
	notify_layer.layer = 85
	add_child(notify_layer)

	var notify_bg := ColorRect.new()
	notify_bg.position = Vector2(vp_w * 0.5 - 90, vp_h * 0.4 - 20)
	notify_bg.size = Vector2(180, 40)
	notify_bg.color = Color(0, 0, 0, 0.8)
	notify_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notify_layer.add_child(notify_bg)

	var notify_border := Line2D.new()
	notify_border.points = PackedVector2Array([
		notify_bg.position,
		Vector2(notify_bg.position.x + notify_bg.size.x, notify_bg.position.y),
		notify_bg.position + notify_bg.size,
		Vector2(notify_bg.position.x, notify_bg.position.y + notify_bg.size.y),
		notify_bg.position,
	])
	notify_border.width = 1.0
	notify_border.default_color = Color(1, 0.9, 0.2, 0.8)
	notify_layer.add_child(notify_border)

	var notify_title := Label.new()
	notify_title.text = "SECRET UNLOCKED"
	notify_title.add_theme_font_size_override("font_size", 8)
	notify_title.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
	notify_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notify_title.position = Vector2(0, vp_h * 0.4 - 16)
	notify_title.size = Vector2(vp_w, 12)
	notify_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notify_layer.add_child(notify_title)

	var notify_text := Label.new()
	notify_text.text = "CHEATS ENABLED"
	notify_text.add_theme_font_size_override("font_size", 6)
	notify_text.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	notify_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notify_text.position = Vector2(0, vp_h * 0.4 + 2)
	notify_text.size = Vector2(vp_w, 10)
	notify_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notify_layer.add_child(notify_text)

	notify_layer.offset.y = -30
	var ntw := create_tween()
	ntw.tween_property(notify_layer, "offset:y", 0.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	ntw.tween_interval(2.5)
	ntw.tween_property(notify_layer, "offset:y", -40.0, 0.3).set_ease(Tween.EASE_IN)
	ntw.tween_callback(notify_layer.queue_free)

	var tw := create_tween()
	tw.tween_property(_secrets_btn, "modulate:a", 1.0, 0.4).set_delay(0.5)


func _toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
