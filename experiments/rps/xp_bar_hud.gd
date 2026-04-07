extends CanvasLayer
## XP bar at the top of the screen. Shows progress toward next level.

var _canvas: Control
var _level_label: Label
var _progress := 0.0
var _display_progress := 0.0
var _level := 0
var _flash_timer := 0.0

var _vp_w := 640.0
const BAR_HEIGHT := 3.0
const BAR_Y := 61.0  # Below score HUD
const BAR_MARGIN := 10.0


func _ready() -> void:
	layer = 54
	_vp_w = ProjectSettings.get_setting("display/window/size/viewport_width", 640)

	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)

	_level_label = Label.new()
	_level_label.add_theme_font_size_override("font_size", 6)
	_level_label.add_theme_color_override("font_color", Color(0, 0.9, 0.8, 0.5))
	_level_label.position = Vector2(BAR_MARGIN, BAR_Y - 10)
	_level_label.size = Vector2(40, 10)
	_level_label.text = "LV 0"
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_level_label)


func update_xp(current: int, needed: int) -> void:
	_progress = float(current) / float(needed) if needed > 0 else 0.0
	_canvas.queue_redraw()


func set_level(level: int) -> void:
	_level = level
	_level_label.text = "LV %d" % level
	_flash_timer = 0.4

	# Level-up pop on the label
	var tw := _level_label.create_tween()
	tw.tween_property(_level_label, "scale", Vector2(1.6, 1.6), 0.06)
	tw.tween_property(_level_label, "scale", Vector2(1.0, 1.0), 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)


func _process(delta: float) -> void:
	_display_progress = move_toward(_display_progress, _progress, delta * 3.0)
	if _flash_timer > 0:
		_flash_timer -= delta
	_canvas.queue_redraw()


func _on_draw() -> void:
	var bar_left := BAR_MARGIN
	var bar_right := _vp_w - BAR_MARGIN
	var bar_width := bar_right - bar_left

	# Background track — dark with subtle data noise
	_canvas.draw_rect(Rect2(bar_left, BAR_Y, bar_width, BAR_HEIGHT), Color(0.03, 0.05, 0.04, 0.5))

	# Fill
	var fill_w := bar_width * clampf(_display_progress, 0.0, 1.0)
	if fill_w > 0:
		var fill_color := Color(0, 0.9, 0.8, 0.6)
		if _flash_timer > 0:
			# Gold flash with pulse
			var pulse := 0.7 + sin(Time.get_ticks_msec() * 0.02) * 0.3
			fill_color = Color(1, 0.9, 0.2, pulse)
		_canvas.draw_rect(Rect2(bar_left, BAR_Y, fill_w, BAR_HEIGHT), fill_color)
		# Bright edge on fill tip
		_canvas.draw_line(
			Vector2(bar_left + fill_w - 1, BAR_Y),
			Vector2(bar_left + fill_w - 1, BAR_Y + BAR_HEIGHT),
			Color(fill_color.r, fill_color.g, fill_color.b, 0.9), 1.0
		)

	# Neon border
	var border_pts := PackedVector2Array([
		Vector2(bar_left, BAR_Y), Vector2(bar_right, BAR_Y),
		Vector2(bar_right, BAR_Y + BAR_HEIGHT), Vector2(bar_left, BAR_Y + BAR_HEIGHT),
		Vector2(bar_left, BAR_Y),
	])
	var border_color := Color(0, 0.8, 0.6, 0.25)
	if _flash_timer > 0:
		border_color = Color(1, 0.9, 0.2, 0.6)
	_canvas.draw_polyline(border_pts, border_color, 1.0)
