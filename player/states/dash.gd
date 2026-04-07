extends PlayerState

# Normal dash
var _ghost_timer := 0.0

# Overdrive state machine: AIM → LAUNCH → done
enum OverdrivePhase { NONE, AIM, LAUNCH }
var _overdrive: OverdrivePhase = OverdrivePhase.NONE
var _overdrive_dir := Vector2.RIGHT
var _overdrive_charge := 0.0
var _overdrive_timer := 0.0
var _aim_line: Line2D = null

# Overdrive tuning (from Mira)
const OD_HOLD_THRESHOLD := 0.08  # Seconds of holding before overdrive kicks in
const OD_MAX_CHARGE := 0.6       # Seconds to reach full charge
const OD_MIN_SPEED := 400.0      # Speed at minimum charge
const OD_MAX_SPEED := 700.0      # Speed at full charge
const OD_DURATION_MIN := 0.15    # Launch duration at min charge
const OD_DURATION_MAX := 0.28    # Launch duration at max charge
const OD_TIME_SCALE := 0.3       # Slow-mo during aim


func enter() -> void:
	player.floor_snap_length = 8.0
	player.dash_buffer = 0.0
	player.dash_cooldown_timer = player.DASH_COOLDOWN
	_overdrive = OverdrivePhase.NONE
	_overdrive_charge = 0.0
	_ghost_timer = 0.0

	if not player._grounded():
		player.air_dash_used = true

	# Check for overdrive — air only
	var has_overdrive : bool = not player._grounded() and player.move_upgrades != null and player.move_upgrades.has(MoveUpgrades.Type.OVERDRIVE_DASH)

	if has_overdrive:
		# Start as normal dash, hold to enter overdrive aim
		_overdrive = OverdrivePhase.AIM
		_overdrive_dir = Vector2(player.facing, 0)
		player.velocity = Vector2(player.facing * player.DASH_SPEED, 0.0)
		player.dash_timer = 99.0  # Doesn't expire — controlled by overdrive
		Engine.time_scale = OD_TIME_SCALE
		_create_aim_line()
	else:
		player.dash_timer = player.DASH_DURATION
		player.velocity = Vector2(player.facing * player.DASH_SPEED, 0.0)

	player.dash_stretch()
	if player.sfx_dash:
		Audio.play_sfx(player.sfx_dash)
	player.rumble(0.2, 0.4, 0.12)
	player.visual.rotation = deg_to_rad(90.0 * player.facing)


func exit() -> void:
	player.dash_buffer = 0.0
	# Always restore time scale
	if _overdrive != OverdrivePhase.NONE:
		Engine.time_scale = 1.0
	_free_aim_line()
	_overdrive = OverdrivePhase.NONE
	var tw := player.create_tween()
	tw.tween_property(player.visual, "rotation", 0.0, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func physics(delta: float) -> void:
	match _overdrive:
		OverdrivePhase.AIM:
			_aim_physics(delta)
		OverdrivePhase.LAUNCH:
			_launch_physics(delta)
		_:
			_normal_physics(delta)


# ── Normal dash ──────────────────────────────────────────────────────

func _normal_physics(delta: float) -> void:
	player.dash_timer -= delta
	player.velocity.y = 0.0

	_ghost_timer -= delta
	if _ghost_timer <= 0:
		player.spawn_dash_ghost()
		_ghost_timer = 0.03

	if player.is_on_wall():
		player.velocity.x = 0.0
		player.transition("Idle" if player._grounded() else "Fall")
		return

	if player.jump_buffer > 0:
		player.velocity.y = player.JUMP_VELOCITY
		player.jump_buffer = 0.0
		player.transition("Jump")
		return

	if player.dash_timer <= 0:
		player.velocity.x *= 0.6
		player.transition("Run" if player._grounded() else "Fall")


# ── Overdrive aim phase ─────────────────────────────────────────────

func _aim_physics(delta: float) -> void:
	# Real delta (unscaled) so aiming feels consistent in slow-mo
	var real_delta := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta

	_overdrive_charge = minf(_overdrive_charge + real_delta, OD_MAX_CHARGE)

	# Decelerate gently — player floats
	player.velocity = player.velocity.move_toward(Vector2.ZERO, 200.0 * real_delta)

	# Read aim: right stick → left stick (same priority as Mira)
	var aim := Vector2(
		Input.get_axis("aim_left", "aim_right"),
		Input.get_axis("aim_up", "aim_down")
	)
	if aim.length() < 0.3:
		aim = Vector2(
			Input.get_axis("move_left", "move_right"),
			Input.get_axis("move_up", "move_down")
		)
	if aim.length() >= 0.3:
		_overdrive_dir = aim.normalized()

	# Update aim indicator
	if _aim_line:
		_aim_line.rotation = _overdrive_dir.angle()

	# Ghost trail during aim
	_ghost_timer -= real_delta
	if _ghost_timer <= 0:
		player.spawn_dash_ghost()
		_ghost_timer = 0.06

	# Release dash or max charge → LAUNCH
	if not player._action_pressed("dash") or _overdrive_charge >= OD_MAX_CHARGE:
		_begin_launch()


func _begin_launch() -> void:
	Engine.time_scale = 1.0
	_free_aim_line()

	var charge_t := _overdrive_charge / OD_MAX_CHARGE
	var speed := lerpf(OD_MIN_SPEED, OD_MAX_SPEED, charge_t)
	_overdrive_timer = lerpf(OD_DURATION_MIN, OD_DURATION_MAX, charge_t)

	if absf(_overdrive_dir.x) > 0.1:
		player.facing = signf(_overdrive_dir.x)

	player.velocity = _overdrive_dir * speed
	_overdrive = OverdrivePhase.LAUNCH

	# Point triangle in launch direction
	player.visual.rotation = _overdrive_dir.angle() + deg_to_rad(90.0)

	# Launch VFX
	player.spawn_particles(20, player.outline_color, -_overdrive_dir, 0.8)
	player.rumble(0.4, 0.8, 0.2)
	if player.sfx_dash:
		Audio.play_sfx(player.sfx_dash)


# ── Overdrive launch phase ──────────────────────────────────────────

func _launch_physics(delta: float) -> void:
	_overdrive_timer -= delta

	# Ghost trail
	_ghost_timer -= delta
	if _ghost_timer <= 0:
		player.spawn_dash_ghost()
		_ghost_timer = 0.02

	if player.is_on_wall():
		player.velocity.x = 0.0
		player.transition("Fall")
		return

	if _overdrive_timer <= 0:
		player.velocity *= 0.4
		player.transition("Run" if player._grounded() else "Fall")
		return

	if player._grounded():
		player.transition("Run")


# ── Aim line indicator ───────────────────────────────────────────────

func _create_aim_line() -> void:
	_aim_line = Line2D.new()
	_aim_line.points = PackedVector2Array([
		Vector2.ZERO,
		Vector2(50, 0),  # Arrow shaft
	])
	_aim_line.width = 1.5
	_aim_line.default_color = Color(1, 0.6, 0.1, 0.7)
	_aim_line.z_index = 10

	# Arrowhead
	var head := Line2D.new()
	head.points = PackedVector2Array([
		Vector2(44, -4),
		Vector2(50, 0),
		Vector2(44, 4),
	])
	head.width = 1.5
	head.default_color = Color(1, 0.6, 0.1, 0.7)
	_aim_line.add_child(head)

	player.add_child(_aim_line)


func _free_aim_line() -> void:
	if _aim_line and is_instance_valid(_aim_line):
		_aim_line.queue_free()
		_aim_line = null
