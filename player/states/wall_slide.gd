extends PlayerState

var wall_dir := 0.0
var _spark_timer := 0.0


func enter() -> void:
	player.floor_snap_length = 0.0
	player.velocity.y = 0.0
	wall_dir = -1.0 if player.get_wall_normal().x > 0 else 1.0
	player.facing = -wall_dir
	_spark_timer = 0.0

	# Squish into the wall — flatten horizontally toward wall, stretch tall
	if player._juice_tween and player._juice_tween.is_valid():
		player._juice_tween.kill()
	player.visual.scale = Vector2(0.5, 1.3)
	# Lean into the wall
	player.visual.rotation = deg_to_rad(15.0 * wall_dir)


func exit() -> void:
	# Pop back to normal
	var tw := player.create_tween()
	tw.tween_property(player.visual, "rotation", 0.0, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func physics(delta: float) -> void:
	# Stay squished against wall — gently breathe
	var breathe := 0.5 + sin(Time.get_ticks_msec() * 0.008) * 0.05
	player.visual.scale = Vector2(breathe, 1.3)

	# Slow fall
	player.velocity.y = minf(player.velocity.y + player.GRAVITY_DOWN * 0.3 * delta, player.WALL_SLIDE_SPEED)

	# Scraping sparks while sliding
	_spark_timer -= delta
	if _spark_timer <= 0:
		player.spawn_particles(2, player.outline_color, Vector2(-wall_dir, -0.5).normalized(), 0.4)
		_spark_timer = 0.08

	# Wall jump — always in infinite, requires upgrade in survive
	var can_wall_jump : bool = player.move_upgrades == null or player.move_upgrades.has(MoveUpgrades.Type.WALL_JUMP)
	if player.jump_buffer > 0 and can_wall_jump:
		player.velocity.x = -wall_dir * player.WALL_JUMP_VELOCITY.x
		player.velocity.y = player.WALL_JUMP_VELOCITY.y
		player.facing = -wall_dir
		player.used_wall_jump = true
		player.jump_buffer = 0.0
		# Horizontal stretch away from wall
		player.visual.scale = Vector2(1.6, 0.6)
		player._juice_tween = player.create_tween()
		player._juice_tween.tween_property(player.visual, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		player.spawn_particles(12, player.outline_color, Vector2(wall_dir, 0).normalized(), 1.2)
		player.rumble(0.15, 0.3, 0.1)
		player.transition("Jump")
		return

	# Pressing away from wall — drop off
	var inp : float = player._input_dir()
	if (wall_dir > 0 and inp > 0.1) or (wall_dir < 0 and inp < -0.1):
		player.transition("Fall")
		return

	# Lost the wall or landed
	if player._grounded():
		player.transition("Idle")
	elif not player.is_on_wall():
		player.transition("Fall")
