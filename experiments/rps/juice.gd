class_name Juice
## Static juice utilities for the RPS Survive mode.

## Screen shake via the active camera
static func shake(tree: SceneTree, intensity := 6.0, duration := 0.0) -> void:
	var cam := tree.root.get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(intensity, duration)


## Brief hitstop — freezes the game for a few frames
static func hitstop(tree: SceneTree, duration := 0.05) -> void:
	Engine.time_scale = 0.05
	tree.create_timer(duration, true, false, true).timeout.connect(func():
		if Engine.time_scale < 0.1:
			Engine.time_scale = 1.0
	)


## Slow-mo that eases back to normal
static func slowmo(tree: SceneTree, scale := 0.3, duration := 0.4) -> void:
	Engine.time_scale = scale
	var tw := tree.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(Engine, "time_scale", 1.0, duration).set_delay(0.1)
