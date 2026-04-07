extends CanvasLayer
## HUD showing weapon slots for 1-2 players with RPS icons and stack count.
## P1 centered (solo) or left side (co-op). P2 on right side.

var _player_slots: Array = []  # Array of {icon_active, icon_secondary, border_active, border_secondary, stack}
var _canvas: Control
var _player_count := 1

const SLOT_SIZE := 20.0
const ICON_SIZE := 8.0
const PADDING := 4.0
const SLOT_Y := 8.0


func _ready() -> void:
	layer = 55
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


func setup_for_players(count: int) -> void:
	_player_count = count
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)

	for i in count:
		var slot_x : float
		if count == 1:
			slot_x = vp_w * 0.5 - SLOT_SIZE - PADDING * 0.5
		else:
			if i == 0:
				slot_x = vp_w * 0.25 - SLOT_SIZE - PADDING * 0.5
			else:
				slot_x = vp_w * 0.75 - SLOT_SIZE - PADDING * 0.5

		var active_border := Rect2(slot_x, SLOT_Y, SLOT_SIZE, SLOT_SIZE)
		var secondary_border := Rect2(slot_x + SLOT_SIZE + PADDING, SLOT_Y, SLOT_SIZE, SLOT_SIZE)

		var active_icon := RPSIcon.new()
		active_icon.icon_size = ICON_SIZE
		active_icon.position = active_border.position + active_border.size * 0.5
		add_child(active_icon)

		var secondary_icon := RPSIcon.new()
		secondary_icon.icon_size = ICON_SIZE * 0.8
		secondary_icon.position = secondary_border.position + secondary_border.size * 0.5
		secondary_icon.modulate.a = 0.5
		add_child(secondary_icon)

		_player_slots.append({
			"icon_active": active_icon,
			"icon_secondary": secondary_icon,
			"border_active": active_border,
			"border_secondary": secondary_border,
			"stack": 0,
			"player_index": i,
		})


func update_weapons_for(player_idx: int, active: RPS.WeaponType, secondary: RPS.WeaponType) -> void:
	if player_idx >= _player_slots.size():
		return
	var slot : Dictionary = _player_slots[player_idx]
	slot["icon_active"].type = active
	slot["icon_secondary"].type = secondary
	_canvas.queue_redraw()

	# Pop the active icon
	var icon : Node2D = slot["icon_active"]
	var tw := icon.create_tween()
	tw.tween_property(icon, "scale", Vector2(1.5, 1.5), 0.05)
	tw.tween_property(icon, "scale", Vector2(1.0, 1.0), 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)


func update_stack_for(player_idx: int, count: int) -> void:
	if player_idx >= _player_slots.size():
		return
	_player_slots[player_idx]["stack"] = count
	_canvas.queue_redraw()


# Legacy single-player API
func update_weapons(active: RPS.WeaponType, secondary: RPS.WeaponType) -> void:
	update_weapons_for(0, active, secondary)

func update_stack(count: int) -> void:
	update_stack_for(0, count)


func _on_draw() -> void:
	for slot in _player_slots:
		var active_icon : RPSIcon = slot["icon_active"]
		var stack_count : int = slot["stack"]
		var active_border : Rect2 = slot["border_active"]
		var secondary_border : Rect2 = slot["border_secondary"]
		var player_idx : int = slot["player_index"]

		var active_color := RPS.get_color(active_icon.type) if active_icon.type != RPS.WeaponType.NONE else Color(0, 0.9, 0.8, 0.4)
		var border_intensity := 1.5 + stack_count * 0.3
		_draw_slot_border(active_border, active_color.lightened(0.2), minf(border_intensity, 3.0))

		var sec_icon : RPSIcon = slot["icon_secondary"]
		var sec_color := RPS.get_color(sec_icon.type) if sec_icon.type != RPS.WeaponType.NONE else Color(0.3, 0.3, 0.3, 0.3)
		_draw_slot_border(secondary_border, sec_color * Color(1, 1, 1, 0.4), 1.0)

		# Stack pips + text below active slot
		var below_y : float = active_border.end.y + 3
		if stack_count > 1:
			var pip_spacing := 4.0
			var pip_start : float = active_border.position.x + (active_border.size.x - (stack_count - 1) * pip_spacing) * 0.5
			for i in stack_count:
				var pip_x : float = pip_start + i * pip_spacing
				var pip_color := active_color
				if i >= stack_count - 1:
					pip_color = active_color.lightened(0.3)
				_canvas.draw_rect(Rect2(pip_x - 1, below_y, 2, 2), pip_color)
			below_y += 15

			var font := ThemeDB.fallback_font
			var mult_text := "x%d" % stack_count
			var font_size := 7 + mini(stack_count - 1, 4)
			var text_color := active_color
			if stack_count >= 5:
				text_color = Color(1, 1, 0.3)
			elif stack_count >= 3:
				text_color = active_color.lightened(0.5)
			var pulse_a := 1.0
			if stack_count >= 4:
				pulse_a = 0.8 + sin(Time.get_ticks_msec() * 0.008) * 0.2
			text_color.a = pulse_a
			var center_x : float = active_border.position.x + active_border.size.x * 0.5
			var str_w : float = font.get_string_size(mult_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x
			var text_pos := Vector2(center_x - str_w * 0.5, below_y)
			_canvas.draw_string(font, text_pos + Vector2(1, 1), mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.5))
			_canvas.draw_string(font, text_pos, mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
			below_y += font_size + 2

		# Player label
		var font := ThemeDB.fallback_font
		var label_y : float = below_y - 2
		var label_pos := Vector2(active_border.position.x, label_y)
		var label_text := "ACTIVE" if _player_count == 1 else "P%d" % (player_idx + 1)
		_canvas.draw_string(font, label_pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(0, 0.9, 0.8, 0.3))


func _draw_slot_border(rect: Rect2, color: Color, width: float) -> void:
	_canvas.draw_rect(rect, Color(0.02, 0.05, 0.04, 0.5))
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		rect.position,
	])
	_canvas.draw_polyline(pts, color, width)
