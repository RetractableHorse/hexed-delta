extends Node2D
## Draws a scrolling circuit-board grid behind the level.

@export var grid_spacing := 32.0
@export var line_color := Color(0.0, 0.5, 0.4, 0.06)
@export var accent_color := Color(0.0, 0.8, 0.6, 0.12)
@export var accent_interval := 4

var _cam: Camera2D


func _ready() -> void:
	z_index = -5


func set_camera(cam: Camera2D) -> void:
	_cam = cam


func _process(_delta: float) -> void:
	if _cam:
		# Follow the camera so the grid is always visible
		global_position = _cam.global_position
	queue_redraw()


func _draw() -> void:
	if not _cam:
		return

	var vp_size := Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width", 640),
		ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	)
	var half := vp_size * 0.5

	# Draw in local space (centered on self, which follows camera)
	var left := -half.x - grid_spacing
	var right := half.x + grid_spacing
	var top := -half.y - grid_spacing
	var bottom := half.y + grid_spacing

	# Offset grid so it tiles with world coords
	var offset_x := fmod(_cam.global_position.x, grid_spacing)
	var offset_y := fmod(_cam.global_position.y, grid_spacing)

	# Vertical lines
	var x := snappedf(left, grid_spacing) - offset_x
	var ix := 0
	while x <= right:
		var world_x := x + _cam.global_position.x
		var grid_idx := int(roundf(world_x / grid_spacing))
		var col := accent_color if grid_idx % accent_interval == 0 else line_color
		draw_line(Vector2(x, top), Vector2(x, bottom), col, 1.0)
		x += grid_spacing
		ix += 1

	# Horizontal lines
	var y := snappedf(top, grid_spacing) - offset_y
	var iy := 0
	while y <= bottom:
		var world_y := y + _cam.global_position.y
		var grid_idx := int(roundf(world_y / grid_spacing))
		var col := accent_color if grid_idx % accent_interval == 0 else line_color
		draw_line(Vector2(left, y), Vector2(right, y), col, 1.0)
		y += grid_spacing
		iy += 1
