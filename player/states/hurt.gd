extends PlayerState


func enter() -> void:
	player.floor_snap_length = 0.0
	player.hurt_timer = player.HURT_DURATION
	player.invincible_timer = player.INVINCIBILITY_TIME
	player.velocity = Vector2(-player.facing * player.KNOCKBACK_FORCE.x, player.KNOCKBACK_FORCE.y)
	player.flash_white()


func physics(delta: float) -> void:
	player._apply_gravity(delta)
	player._apply_friction(delta)

	if player.hurt_timer <= 0:
		if player._grounded():
			player.transition("Idle")
		else:
			player.transition("Fall")
