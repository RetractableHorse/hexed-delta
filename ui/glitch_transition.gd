extends CanvasLayer
## Glitch transition overlay. Call glitch_in() before scene change,
## call glitch_out() after arriving at new scene.
## Registers itself as an autoload-friendly singleton.

var _rect: ColorRect
var _mat: ShaderMaterial
var _callback: Callable


func _ready() -> void:
	layer = 100  # Above everything
	var shader := load("res://shaders/glitch_transition.gdshader")
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("progress", 0.0)

	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)


## Glitch in (0→1), then call the callback (e.g. scene change)
func glitch_in(callback: Callable, duration := 0.25) -> void:
	_rect.visible = true
	_mat.set_shader_parameter("progress", 0.0)
	_callback = callback
	var tw := create_tween()
	tw.tween_method(_set_progress, 0.0, 1.0, duration)
	tw.tween_callback(func():
		if _callback.is_valid():
			_callback.call()
	)


## Glitch out (1→0), called after arriving at new scene
func glitch_out(duration := 0.3) -> void:
	_rect.visible = true
	_mat.set_shader_parameter("progress", 1.0)
	var tw := create_tween()
	tw.tween_method(_set_progress, 1.0, 0.0, duration)
	tw.tween_callback(func():
		_rect.visible = false
	)


func _set_progress(val: float) -> void:
	_mat.set_shader_parameter("progress", val)
