extends PlayerState


func enter() -> void:
	player.floor_snap_length = 0.0


func physics(delta: float) -> void:
	player._apply_gravity(delta)
	player._apply_air_move(delta)
	player._fast_fall()

	if player._grounded():
		player._reset_air()
		if player._input_dir():
			player.transition("Run")
		else:
			player.transition("Idle")
	elif player.coyote > 0 and player._try_jump():
		return
	elif player._try_double_jump():
		return
	elif player._can_wall_slide():
		player.transition("WallSlide")
	elif player._try_dash():
		pass
