class_name RPSIcon
extends Node2D
## Draws a geometric RPS symbol. Reusable for enemies, pickups, HUD.
## All primitives — no textures.
##
## Rock = pentagon (sturdy, heavy)
## Paper = square with fold line (flat, covering)
## Scissors = X / crossed blades

var type: RPS.WeaponType = RPS.WeaponType.NONE : set = set_type
var icon_size := 10.0 : set = set_size
var outline_only := false : set = set_outline_only


func set_type(val: RPS.WeaponType) -> void:
	type = val
	queue_redraw()


func set_size(val: float) -> void:
	icon_size = val
	queue_redraw()


func set_outline_only(val: bool) -> void:
	outline_only = val
	queue_redraw()


func _draw() -> void:
	var color := RPS.get_color(type)
	var s := icon_size

	match type:
		RPS.WeaponType.ROCK:
			_draw_rock(s, color)
		RPS.WeaponType.PAPER:
			_draw_paper(s, color)
		RPS.WeaponType.SCISSORS:
			_draw_scissors(s, color)
		RPS.WeaponType.NONE:
			_draw_none(s)


func _draw_rock(s: float, color: Color) -> void:
	# Pentagon — 5 sides, sturdy shape
	var pts := PackedVector2Array()
	for i in 5:
		var angle := TAU / 5.0 * i - PI / 2.0
		pts.append(Vector2(cos(angle), sin(angle)) * s)
	if outline_only:
		var closed := pts.duplicate()
		closed.append(closed[0])
		draw_polyline(closed, color, 1.5)
	else:
		draw_colored_polygon(pts, color)
		var closed := pts.duplicate()
		closed.append(closed[0])
		draw_polyline(closed, color.lightened(0.3), 1.0)


func _draw_paper(s: float, color: Color) -> void:
	# Square with corner fold
	var half := s * 0.85
	var fold := s * 0.35
	var pts := PackedVector2Array([
		Vector2(-half, -half),
		Vector2(half - fold, -half),
		Vector2(half, -half + fold),
		Vector2(half, half),
		Vector2(-half, half),
	])
	if outline_only:
		var closed := pts.duplicate()
		closed.append(closed[0])
		draw_polyline(closed, color, 1.5)
	else:
		draw_colored_polygon(pts, color)
		var closed := pts.duplicate()
		closed.append(closed[0])
		draw_polyline(closed, color.lightened(0.3), 1.0)
	# Fold triangle
	var fold_pts := PackedVector2Array([
		Vector2(half - fold, -half),
		Vector2(half, -half + fold),
		Vector2(half - fold, -half + fold),
	])
	draw_polyline(fold_pts, color.lightened(0.4), 1.0)


func _draw_scissors(s: float, color: Color) -> void:
	# Crossed blades — X shape with small circles at handles
	var ext := s * 0.85
	var width := 2.0
	draw_line(Vector2(-ext, -ext), Vector2(ext, ext), color, width)
	draw_line(Vector2(ext, -ext), Vector2(-ext, ext), color, width)
	# Handle circles
	var handle_r := s * 0.22
	draw_arc(Vector2(-ext, -ext), handle_r, 0, TAU, 12, color, 1.5)
	draw_arc(Vector2(ext, -ext), handle_r, 0, TAU, 12, color, 1.5)


func _draw_none(s: float) -> void:
	# Empty slot — dashed circle
	var segments := 8
	for i in segments:
		if i % 2 == 0:
			var a1 := TAU / segments * i
			var a2 := TAU / segments * (i + 1)
			draw_arc(Vector2.ZERO, s * 0.7, a1, a2, 4, RPS.COLOR_NONE, 1.0)
