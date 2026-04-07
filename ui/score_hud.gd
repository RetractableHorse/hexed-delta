extends CanvasLayer
## HUD showing score, distance, landings.

const StyledButtonScript = preload("res://ui/styled_button.gd")

var score_label: Label
var distance_label: Label
var landings_label: Label
var state_label: Label
var stage_timer_label: Label


func _ready() -> void:
	layer = 50

	score_label = Label.new()
	score_label.position = Vector2(10, 4)
	score_label.add_theme_font_size_override("font_size", 16)
	score_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.95, 1.0))
	add_child(score_label)

	distance_label = Label.new()
	distance_label.position = Vector2(10, 22)
	distance_label.add_theme_font_size_override("font_size", 9)
	distance_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.95, 0.6))
	add_child(distance_label)

	landings_label = Label.new()
	landings_label.position = Vector2(10, 33)
	landings_label.add_theme_font_size_override("font_size", 9)
	landings_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.95, 0.5))
	add_child(landings_label)

	state_label = Label.new()
	state_label.position = Vector2(10, 44)
	state_label.add_theme_font_size_override("font_size", 7)
	state_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.95, 0.3))
	add_child(state_label)

	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	stage_timer_label = Label.new()
	stage_timer_label.position = Vector2(vp_w - 180, vp_h - 20)
	stage_timer_label.size = Vector2(170, 16)
	stage_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stage_timer_label.add_theme_font_size_override("font_size", 12)
	stage_timer_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.95, 0.5))
	add_child(stage_timer_label)


func update_score(s: float) -> void:
	score_label.text = "%d" % int(s)


func update_distance(dist: float) -> void:
	distance_label.text = "%dm" % int(dist / 10.0)


func update_landings(count: int) -> void:
	landings_label.text = "%d landings" % count


func update_state(state_name: String) -> void:
	state_label.text = state_name


func update_stage_timer(seconds_left: float) -> void:
	var secs := int(ceilf(seconds_left))
	stage_timer_label.text = "NEXT STAGE: %ds" % secs
	# Pulse when close
	if secs <= 10:
		stage_timer_label.add_theme_color_override("font_color", Color(1, 0.8, 0.2, 0.8))
	elif secs <= 5:
		stage_timer_label.add_theme_color_override("font_color", Color(1, 0.4, 0.2, 1.0))
	else:
		stage_timer_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.95, 0.5))


func show_death(final_score: float, final_distance: float, final_landings: int, is_new_best: bool = false) -> void:
	if is_new_best:
		score_label.text = "NEW BEST — %d" % int(final_score)
		score_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2, 1.0))
	else:
		score_label.text = "SCORE: %d" % int(final_score)
		score_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3, 1.0))
	distance_label.text = "%dm  |  %d landings" % [int(final_distance / 10.0), final_landings]
	distance_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.6))
	landings_label.visible = false
	stage_timer_label.visible = false
	var on_mobile := OS.get_name() in ["Android", "iOS"] or OS.has_feature("mobile") or Settings.force_touch
	state_label.text = "tap to restart" if on_mobile else "press JUMP to restart"
	state_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.5))

	# End button — bottom right, above the stage timer position
	var vp_w2 : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	var vp_h2 : float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	var end_btn := StyledButtonScript.new()
	end_btn.text = "END"
	end_btn.position = Vector2(vp_w2 - 105, vp_h2 - 53)
	end_btn.size = Vector2(50, 18)
	end_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/title_screen.tscn"))
	add_child(end_btn)
