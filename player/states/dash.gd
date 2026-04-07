extends PlayerState


func enter() -> void:
	player.floor_snap_length = 8.0
	player.dash_buffer = 0.0
	player.dash_timer = player.DASH_DURATION
	player.dash_cooldown_timer = player.DASH_COOLDOWN

	if not player._grounded():
		player.air_dash_used = true

	player.velocity = Vector2(player.facing * player.DASH_SPEED, 0.0)
	player.dash_stretch()
	player.spawn_particles(12, player.outline_color, Vector2(-player.facing, 0), 0.6)
	if player.sfx_dash:
		Audio.play_sfx(player.sfx_dash)
	player.rumble(0.2, 0.4, 0.12)

	# Rotate triangle to point in dash direction (90 degrees)
	player.visual.rotation = deg_to_rad(90.0 * player.facing)


func exit() -> void:
	player.dash_buffer = 0.0
	var tw := player.create_tween()
	tw.tween_property(player.visual, "rotation", 0.0, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


var _ghost_timer := 0.0

func physics(delta: float) -> void:
	player.dash_timer -= delta
	player.velocity.y = 0.0

	# Spawn ghost trail
	_ghost_timer -= delta
	if _ghost_timer <= 0:
		player.spawn_dash_ghost()
		_ghost_timer = 0.03

	# Wall collision — stop
	if player.is_on_wall():
		player.velocity.x = 0.0
		player.transition("Idle" if player._grounded() else "Fall")
		return

	# Jump cancel
	if player.jump_buffer > 0:
		player.velocity.y = player.JUMP_VELOCITY
		player.jump_buffer = 0.0
		player.transition("Jump")
		return

	# Timer expired
	if player.dash_timer <= 0:
		player.velocity.x *= 0.6
		player.transition("Run" if player._grounded() else "Fall")
