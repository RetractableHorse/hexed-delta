extends CanvasLayer
## Slim stylish boss health bar at the bottom of the screen.
## Shows randomized boss name, health bar with RPS-colored fill, phase pips.

var _canvas: Control
var _name_label: Label
var _visible_bar := false

# State
var _boss_name := ""
var _max_hp := 1.0
var _current_hp := 1.0
var _phase := 0
var _total_phases := 1
var _phase_type: RPS.WeaponType = RPS.WeaponType.ROCK
var _target_fill := 1.0
var _display_fill := 1.0

# Layout
var _vp_w := 640.0
var _vp_h := 360.0
const BAR_HEIGHT := 4.0
const BAR_MARGIN_X := 60.0
const BAR_Y_OFFSET := 24.0  # From bottom
const NAME_Y_OFFSET := 32.0


func _ready() -> void:
	layer = 55

	_vp_w = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	_vp_h = ProjectSettings.get_setting("display/window/size/viewport_height", 360)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 7)
	_name_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 0.8))
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.position = Vector2(0, _vp_h - NAME_Y_OFFSET)
	_name_label.size = Vector2(_vp_w, 10)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.visible = false
	add_child(_name_label)

	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


func show_boss(boss_name: String, max_hp: float, total_phases: int, phase_type: RPS.WeaponType) -> void:
	_boss_name = boss_name
	_max_hp = max_hp
	_current_hp = max_hp
	_total_phases = total_phases
	_phase = 0
	_phase_type = phase_type
	_target_fill = 1.0
	_display_fill = 1.0
	_visible_bar = true

	_name_label.text = _boss_name
	_name_label.visible = true
	_name_label.modulate.a = 0.0

	# Animate in
	var tw := create_tween()
	tw.tween_property(_name_label, "modulate:a", 1.0, 0.4)
	_canvas.queue_redraw()


func hide_boss() -> void:
	var tw := create_tween()
	tw.tween_property(_name_label, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		_visible_bar = false
		_name_label.visible = false
		_canvas.queue_redraw()
	)


func update_hp(current_hp: float) -> void:
	_current_hp = maxf(current_hp, 0.0)
	_target_fill = _current_hp / _max_hp


func set_phase(phase: int, phase_type: RPS.WeaponType, max_hp: float) -> void:
	_phase = phase
	_phase_type = phase_type
	_max_hp = max_hp
	_current_hp = max_hp
	_target_fill = 1.0
	_display_fill = 1.0


func _process(delta: float) -> void:
	if _visible_bar:
		_display_fill = move_toward(_display_fill, _target_fill, delta * 2.0)
		_canvas.queue_redraw()


func _on_draw() -> void:
	if not _visible_bar:
		return

	var bar_left := BAR_MARGIN_X
	var bar_right := _vp_w - BAR_MARGIN_X
	var bar_width := bar_right - bar_left
	var bar_y := _vp_h - BAR_Y_OFFSET

	# Background track
	var bg_rect := Rect2(bar_left, bar_y, bar_width, BAR_HEIGHT)
	_canvas.draw_rect(bg_rect, Color(0.1, 0.1, 0.12, 0.6))

	# Health fill
	var fill_color := RPS.get_color(_phase_type)
	var fill_width := bar_width * clampf(_display_fill, 0.0, 1.0)
	if fill_width > 0:
		var fill_rect := Rect2(bar_left, bar_y, fill_width, BAR_HEIGHT)
		_canvas.draw_rect(fill_rect, fill_color)

		# Bright edge on the fill
		_canvas.draw_line(
			Vector2(bar_left + fill_width - 1, bar_y),
			Vector2(bar_left + fill_width - 1, bar_y + BAR_HEIGHT),
			fill_color.lightened(0.5), 1.0
		)

	# Border
	var border_pts := PackedVector2Array([
		Vector2(bar_left, bar_y),
		Vector2(bar_right, bar_y),
		Vector2(bar_right, bar_y + BAR_HEIGHT),
		Vector2(bar_left, bar_y + BAR_HEIGHT),
		Vector2(bar_left, bar_y),
	])
	_canvas.draw_polyline(border_pts, Color(0.4, 0.4, 0.4, 0.4), 1.0)

	# Phase pips — small diamonds below the bar
	if _total_phases > 1:
		var pip_y := bar_y + BAR_HEIGHT + 4.0
		var pip_spacing := 8.0
		var pip_start_x := _vp_w * 0.5 - (_total_phases - 1) * pip_spacing * 0.5
		for i in _total_phases:
			var px := pip_start_x + i * pip_spacing
			var pip_color := fill_color if i <= _phase else Color(0.3, 0.3, 0.3, 0.4)
			var s := 2.5
			var pip_pts := PackedVector2Array([
				Vector2(px, pip_y - s), Vector2(px + s, pip_y),
				Vector2(px, pip_y + s), Vector2(px - s, pip_y),
			])
			_canvas.draw_colored_polygon(pip_pts, pip_color)
