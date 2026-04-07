extends PlayerState


func enter() -> void:
	player.floor_snap_length = 8.0


var _crouching := false

func physics(delta: float) -> void:
	player._apply_gravity(delta)
	player._apply_move(delta)
	player._reset_air()
	player.coyote = player.COYOTE_TIME

	# Crouch while running
	if player._action_just_pressed("move_down") and player._grounded():
		_crouching = true
		player.crouch_squish()
	if _crouching and not player._action_pressed("move_down"):
		_crouching = false
		player.crouch_release()

	if not player._grounded():
		player.transition("Fall")
	elif not player._input_dir():
		_crouching = false
		player.transition("Idle")
	elif player._try_jump():
		_crouching = false
	elif player._try_dash():
		_crouching = false
