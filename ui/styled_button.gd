class_name StyledButton
extends Button
## A button styled to match the Hexed Delta digital aesthetic.

var _hover := false


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	shortcut_in_tooltip = false
	custom_minimum_size = Vector2(100, 18)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_font_size_override("font_size", 10)
	add_theme_color_override("font_color", Color(0, 0.9, 0.8, 0.8))
	add_theme_color_override("font_hover_color", Color(0, 1, 0.9, 1))
	add_theme_color_override("font_focus_color", Color(0, 1, 0.9, 1))
	add_theme_color_override("font_pressed_color", Color(1, 1, 1, 1))
	add_theme_color_override("font_disabled_color", Color(0.3, 0.4, 0.4, 0.4))
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	focus_entered.connect(func(): _hover = true; queue_redraw())
	focus_exited.connect(func(): _hover = false; queue_redraw())


func _unhandled_input(event: InputEvent) -> void:
	if not has_focus() or disabled:
		return
	if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		emit_signal("pressed")
		accept_event()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)

	# Background
	var bg_color := Color(0, 0.15, 0.12, 0.6) if _hover else Color(0, 0.08, 0.06, 0.4)
	if disabled:
		bg_color = Color(0.05, 0.05, 0.07, 0.3)
	draw_rect(rect, bg_color)

	# Border
	var border_color := Color(0, 0.9, 0.8, 0.6) if _hover else Color(0, 0.6, 0.5, 0.3)
	if disabled:
		border_color = Color(0.2, 0.25, 0.25, 0.2)
	var points := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		rect.position,
	])
	draw_polyline(points, border_color, 1.0)

	# Corner accents on hover/focus
	if _hover and not disabled:
		var c := 3.0
		var ac := Color(0, 1, 0.8, 0.8)
		draw_line(Vector2(0, 0), Vector2(c, 0), ac, 1.0)
		draw_line(Vector2(0, 0), Vector2(0, c), ac, 1.0)
		draw_line(Vector2(size.x, 0), Vector2(size.x - c, 0), ac, 1.0)
		draw_line(Vector2(size.x, 0), Vector2(size.x, c), ac, 1.0)
		draw_line(Vector2(0, size.y), Vector2(c, size.y), ac, 1.0)
		draw_line(Vector2(0, size.y), Vector2(0, size.y - c), ac, 1.0)
		draw_line(Vector2(size.x, size.y), Vector2(size.x - c, size.y), ac, 1.0)
		draw_line(Vector2(size.x, size.y), Vector2(size.x, size.y - c), ac, 1.0)
