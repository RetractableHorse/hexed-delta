extends PlayerState


func enter() -> void:
	player.floor_snap_length = 0.0
	player.jump_buffer = 0.0
	player.dash_buffer = 0.0
	player.coyote = 0.0
	player.stretch()
	player.spawn_particles(8, player.player_color, Vector2.DOWN, 1.0)
	if player.sfx_jump:
		Audio.play_sfx(player.sfx_jump)
	player.rumble(0.1, 0.15, 0.08)


func physics(delta: float) -> void:
	player._apply_gravity(delta)
	player._apply_air_move(delta)
	player._variable_jump()

	# Holding down during rise — cut jump short, go to fall for fast fall
	if player._action_pressed("move_down") and player.velocity.y < 0:
		player.velocity.y = 0

	if player.velocity.y >= 0:
		player.transition("Fall")
	elif player._try_double_jump():
		return
	elif player._can_wall_slide():
		player.transition("WallSlide")
	elif player._try_dash():
		pass
