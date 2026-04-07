extends CharacterBody2D

# ════════════════════════════════════════════════════════════════════
# CONSTANTS
# ════════════════════════════════════════════════════════════════════

const RUN_SPEED := 180.0
const ACCELERATION := 1600.0
const AIR_ACCELERATION := 1280.0
const FRICTION := 1400.0
const JUMP_VELOCITY := -420.0
const GRAVITY_UP := 980.0
const GRAVITY_DOWN := 1400.0
const MAX_FALL_SPEED := 500.0
const COYOTE_TIME := 0.1
const BUFFER_TIME := 0.1
const VARIABLE_JUMP_THRESHOLD := -80.0
const DASH_SPEED := 380.0
const DASH_DURATION := 0.18
const DASH_COOLDOWN := 0.25
const FAST_FALL_SPEED := 600.0
const WALL_SLIDE_SPEED := 60.0
const WALL_JUMP_VELOCITY := Vector2(280.0, -320.0)
const INVINCIBILITY_TIME := 1.0
const KNOCKBACK_FORCE := Vector2(150.0, -200.0)
const HURT_DURATION := 0.3

# ════════════════════════════════════════════════════════════════════
# STATE
# ════════════════════════════════════════════════════════════════════

var facing := 1.0
var current_state_name := "Idle"
var health := 3
var is_dead := false
var _remote_dead_triggered := false

# Multiplayer / local split
@export var player_index := 0  # Which player slot (0-3)
@export var player_color := Color(0, 0.9, 0.8)
@export var outline_color := Color(0.4, 1, 0.95)
var input_enabled := true
var device := -1  # -1 = keyboard, 0+ = gamepad. Set from Settings.player_devices
var move_upgrades: Node = null  # MoveUpgrades node, set by RPS integration
var xp_tracker: Node = null  # XPTracker node, set by RPS integration
var double_jump_used := false

# Timers
var coyote := 0.0
var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var invincible_timer := 0.0
var hurt_timer := 0.0

# Buffers
var jump_buffer := 0.0
var dash_buffer := 0.0
var attack_buffer := 0.0

# Air flags
var used_wall_jump := false
var air_dash_used := false
var platforms_landed := 0
var _was_airborne := false

# Node refs
@onready var state_machine: PlayerStateMachine = $StateMachine
@onready var visual: Node2D = $Visual

# SFX refs (populated from autoload in _ready)
@export var sfx_jump: AudioStream
@export var sfx_dash: AudioStream
@export var sfx_death: AudioStream
@export var sfx_land: AudioStream
@export var sfx_wall_slide: AudioStream

# ════════════════════════════════════════════════════════════════════
# LIFECYCLE
# ════════════════════════════════════════════════════════════════════

func _ready() -> void:
	floor_snap_length = 8.0
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(50.0)

	# Remove MultiplayerSynchronizer entirely when not in a networked session
	var sync := get_node_or_null("MultiplayerSynchronizer")
	if sync and not multiplayer.has_multiplayer_peer():
		sync.queue_free()

	# Get device assignment
	if player_index < Settings.player_devices.size():
		device = Settings.player_devices[player_index]

	# Apply secret modifiers
	_apply_secrets()

	# Apply player color
	var body := visual.get_node_or_null("Body") as Polygon2D
	var outline := visual.get_node_or_null("Outline") as Line2D
	if body:
		body.color = player_color
	if outline:
		outline.default_color = outline_color

	var sfx := get_node_or_null("/root/SfxGen")
	if sfx:
		sfx_jump = sfx.jump
		sfx_dash = sfx.dash
		sfx_death = sfx.death
		sfx_land = sfx.land
		sfx_wall_slide = sfx.wall_slide


func _physics_process(delta: float) -> void:
	# In multiplayer, non-authority players don't process (synced via MultiplayerSynchronizer)
	if multiplayer.has_multiplayer_peer() and not is_multiplayer_authority():
		# Watch for synced death — trigger death ceremony on remote peers
		if is_dead and not _remote_dead_triggered:
			_remote_dead_triggered = true
			transition("Dead")
		return
	if is_dead:
		state_machine.process_state(delta)
		return
	_buffer_inputs()
	_tick_timers(delta)
	_update_facing()
	state_machine.process_state(delta)
	move_and_slide()
	_track_landings()
	_clear_just_pressed()


func _buffer_inputs() -> void:
	if not input_enabled:
		return
	if _action_just_pressed("jump"):
		jump_buffer = BUFFER_TIME
	if _action_just_pressed("dash"):
		dash_buffer = BUFFER_TIME
	if _action_just_pressed("attack"):
		attack_buffer = BUFFER_TIME


func _tick_timers(delta: float) -> void:
	coyote = maxf(coyote - delta, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	invincible_timer = maxf(invincible_timer - delta, 0.0)
	hurt_timer = maxf(hurt_timer - delta, 0.0)
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	dash_buffer = maxf(dash_buffer - delta, 0.0)
	attack_buffer = maxf(attack_buffer - delta, 0.0)


func _track_landings() -> void:
	if _was_airborne and is_on_floor():
		platforms_landed += 1
		squash()
		spawn_particles(10, player_color, Vector2.UP, 1.5)
		if sfx_land:
			Audio.play_sfx(sfx_land)
		rumble(0.15, 0.3, 0.1)
	_was_airborne = not is_on_floor()


func _update_facing() -> void:
	pass  # Triangle is symmetrical — no flip needed. Juice owns visual.scale.


# ════════════════════════════════════════════════════════════════════
# SECRETS
# ════════════════════════════════════════════════════════════════════

func _apply_secrets() -> void:
	if Settings.secret_giant:
		scale = Vector2(2.0, 2.0)
	elif Settings.secret_tiny:
		scale = Vector2(0.4, 0.4)


# ════════════════════════════════════════════════════════════════════
# RUMBLE
# ════════════════════════════════════════════════════════════════════

func rumble(weak: float, strong: float, duration: float) -> void:
	Input.start_joy_vibration(maxi(device, 0), weak, strong, duration)

# ════════════════════════════════════════════════════════════════════
# VISUAL JUICE
# ════════════════════════════════════════════════════════════════════

var _juice_tween: Tween

func crouch_squish() -> void:
	if _juice_tween and _juice_tween.is_valid():
		_juice_tween.kill()
	visual.scale = Vector2(1.4, 0.45)

func crouch_release() -> void:
	if _juice_tween and _juice_tween.is_valid():
		_juice_tween.kill()
	visual.scale = Vector2(0.7, 1.4)
	_juice_tween = create_tween()
	_juice_tween.tween_property(visual, "scale", Vector2.ONE, 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)

func squash(duration: float = 0.25) -> void:
	if _juice_tween and _juice_tween.is_valid():
		_juice_tween.kill()
	# SLAM flat like a pancake, then bounce back overshooting
	visual.scale = Vector2(2.2, 0.3)
	_juice_tween = create_tween()
	_juice_tween.tween_property(visual, "scale", Vector2(0.8, 1.2), duration * 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_juice_tween.tween_property(visual, "scale", Vector2.ONE, duration * 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)

func stretch(duration: float = 0.25) -> void:
	if _juice_tween and _juice_tween.is_valid():
		_juice_tween.kill()
	# SHOOT up tall and skinny — anticipation before launch
	visual.scale = Vector2(1.4, 0.6)  # Crouch down first
	_juice_tween = create_tween()
	_juice_tween.tween_property(visual, "scale", Vector2(0.4, 2.0), 0.04).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_juice_tween.tween_property(visual, "scale", Vector2(1.1, 0.9), duration * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_juice_tween.tween_property(visual, "scale", Vector2.ONE, duration * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)

func dash_stretch(duration: float = 0.2) -> void:
	if _juice_tween and _juice_tween.is_valid():
		_juice_tween.kill()
	# WHOOSH — impossibly wide, almost a line
	visual.scale = Vector2(2.8, 0.3)
	_juice_tween = create_tween()
	_juice_tween.tween_property(visual, "scale", Vector2(0.7, 1.3), duration * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_juice_tween.tween_property(visual, "scale", Vector2.ONE, duration * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)

func flash_white(duration: float = 0.15) -> void:
	visual.modulate = Color(5, 5, 5)
	var tw := create_tween()
	tw.tween_property(visual, "modulate", Color(2, 0.3, 0.3), duration * 0.3)
	tw.tween_property(visual, "modulate", Color.WHITE, duration * 0.7).set_ease(Tween.EASE_IN)

func spawn_particles(count: int, base_color: Color, dir: Vector2 = Vector2.UP, spread: float = 1.0) -> void:
	for i in count:
		# Mix of triangles and lines for variety
		var p := Polygon2D.new()
		if randi() % 2 == 0:
			var s := randf_range(2, 5)
			p.polygon = PackedVector2Array([Vector2(0, -s), Vector2(-s * 0.6, s * 0.5), Vector2(s * 0.6, s * 0.5)])
		else:
			var s := randf_range(1, 3)
			p.polygon = PackedVector2Array([Vector2(-s, -0.5), Vector2(s, -0.5), Vector2(s, 0.5), Vector2(-s, 0.5)])
		p.color = base_color.lerp(Color.WHITE, randf_range(0.0, 0.5))
		p.global_position = global_position + Vector2(randf_range(-8, 8), randf_range(-6, 6))
		p.z_index = 5
		p.rotation = randf_range(0, TAU)
		get_parent().add_child(p)

		var angle := dir.angle() + randf_range(-spread, spread)
		var spd := randf_range(80, 250)
		var move_dir := Vector2.from_angle(angle)
		var lifetime := randf_range(0.3, 0.6)
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + move_dir * spd * lifetime, lifetime).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(p, "modulate:a", 0.0, lifetime * 0.8).set_delay(lifetime * 0.2)
		tw.tween_property(p, "rotation", p.rotation + randf_range(-TAU * 3, TAU * 3), lifetime)
		tw.tween_property(p, "scale", Vector2(0.1, 0.1), lifetime).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(p.queue_free)

func spawn_dash_ghost() -> void:
	var ghost := Polygon2D.new()
	ghost.polygon = PackedVector2Array([Vector2(0, -20), Vector2(-10, 4), Vector2(10, 4)])
	ghost.color = Color(player_color.r, player_color.g, player_color.b, 0.6)
	ghost.global_position = global_position
	ghost.rotation = visual.rotation
	ghost.scale = visual.scale * 1.1
	ghost.z_index = -1
	get_parent().add_child(ghost)
	var tw := ghost.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ghost, "modulate:a", 0.0, 0.3).set_ease(Tween.EASE_IN)
	tw.tween_property(ghost, "scale", ghost.scale * 1.3, 0.3)
	tw.chain().tween_callback(ghost.queue_free)

func death_shatter() -> void:
	# EXPLOSION of shards — 20 pieces, big and dramatic
	var colors := [player_color, outline_color, player_color.darkened(0.3), Color(1, 1, 1)]
	for i in range(20):
		var shard := Polygon2D.new()
		var s := randf_range(3, 8)
		shard.polygon = PackedVector2Array([Vector2(0, -s), Vector2(-s * 0.6, s * 0.5), Vector2(s * 0.6, s * 0.5)])
		shard.color = colors[i % colors.size()]
		shard.global_position = global_position + Vector2(randf_range(-4, 4), randf_range(-8, 4))
		shard.z_index = 10
		get_parent().add_child(shard)
		var dir := Vector2.from_angle(TAU * i / 20.0 + randf_range(-0.4, 0.4))
		var spd := randf_range(150, 400)
		var lifetime := randf_range(0.6, 1.2)
		var tw := shard.create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + dir * spd * lifetime * 0.5, lifetime).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(shard, "position:y", shard.position.y + dir.y * spd * lifetime * 0.5 + 80, lifetime).set_ease(Tween.EASE_IN).set_delay(lifetime * 0.3)
		tw.tween_property(shard, "modulate:a", 0.0, lifetime * 0.6).set_delay(lifetime * 0.4)
		tw.tween_property(shard, "rotation", randf_range(-TAU * 4, TAU * 4), lifetime)
		tw.tween_property(shard, "scale", Vector2(0.05, 0.05), lifetime).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(shard.queue_free)

	# Flash the screen white briefly
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.6)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var canvas := CanvasLayer.new()
	canvas.layer = 80
	canvas.add_child(flash)
	get_parent().add_child(canvas)
	var tw := canvas.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_callback(canvas.queue_free)

# ════════════════════════════════════════════════════════════════════
# HELPERS — called by states
# ════════════════════════════════════════════════════════════════════

func transition(state_name: String) -> void:
	state_machine.transition(state_name)


func _grounded() -> bool:
	return is_on_floor()


func _input_dir() -> float:
	if not input_enabled:
		return 0.0
	if Settings.player_count <= 1:
		return Input.get_axis("move_left", "move_right")
	# Co-op: prefer analog stick for smooth controller movement, fall back to digital
	if device >= 0 and absf(_analog_x) > 0.2:
		return _analog_x
	var dir := 0.0
	if _held_actions.get("move_left", false):
		dir -= 1.0
	if _held_actions.get("move_right", false):
		dir += 1.0
	return dir


func _apply_gravity(delta: float) -> void:
	if is_on_floor() and velocity.y >= 0:
		return
	var g := GRAVITY_UP if velocity.y < 0 else GRAVITY_DOWN
	if Settings.secret_moon_gravity:
		g *= 0.35
	velocity.y = minf(velocity.y + g * delta, MAX_FALL_SPEED)


func _apply_move(delta: float) -> void:
	var inp : float = _input_dir()
	if absf(inp) < 0.01:
		_apply_friction(delta)
		return
	facing = signf(inp)
	var spd := RUN_SPEED * (2.0 if Settings.secret_super_speed else 1.0)
	if xp_tracker and xp_tracker.speed_bonus > 0:
		spd *= (1.0 + xp_tracker.speed_bonus)
	velocity.x = move_toward(velocity.x, inp * spd, ACCELERATION * delta)


func _apply_air_move(delta: float) -> void:
	var inp : float = _input_dir()
	if absf(inp) > 0.01:
		facing = signf(inp)
	velocity.x = move_toward(velocity.x, inp * RUN_SPEED, AIR_ACCELERATION * delta)


func _apply_friction(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)


func _variable_jump() -> void:
	if not _action_pressed("jump") and velocity.y < VARIABLE_JUMP_THRESHOLD:
		velocity.y = VARIABLE_JUMP_THRESHOLD


func _fast_fall() -> void:
	# Survive mode — requires upgrade. Infinite mode — always available.
	if move_upgrades and not move_upgrades.has(MoveUpgrades.Type.FAST_FALL):
		return
	if _action_pressed("move_down") and velocity.y > 0:
		velocity.y = FAST_FALL_SPEED


# ════════════════════════════════════════════════════════════════════
# DEVICE-AWARE INPUT — uses input map actions, filtered by device
# ════════════════════════════════════════════════════════════════════

# Tracks held/just_pressed state per action, captured from _input events
var _held_actions := {}  # action -> bool
var _just_pressed_actions := {}  # action -> bool (consumed each frame)
var _analog_x := 0.0  # Raw left stick X for smooth controller movement

func _input(event: InputEvent) -> void:
	if not input_enabled:
		return
	# Solo mode: accept all devices
	# Co-op mode: only accept events from our assigned device
	if Settings.player_count > 1:
		if device == -1:
			# Keyboard player — only accept keyboard events
			if not (event is InputEventKey):
				return
		else:
			# Gamepad player — only accept events from our device
			if event is InputEventKey:
				return
			if "device" in event and event.device != device:
				return

	# Track analog stick for smooth movement
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		_analog_x = event.axis_value

	for action in ["jump", "dash", "attack", "move_down", "move_left", "move_right", "move_up", "swap_weapon"]:
		if event.is_action_pressed(action):
			if not _held_actions.get(action, false):
				_just_pressed_actions[action] = true
			_held_actions[action] = true
		elif event.is_action_released(action):
			_held_actions[action] = false


func _action_pressed(action: String) -> bool:
	if not input_enabled:
		return false
	if Settings.player_count <= 1:
		return Input.is_action_pressed(action)
	return _held_actions.get(action, false)


func _action_just_pressed(action: String) -> bool:
	if not input_enabled:
		return false
	if Settings.player_count <= 1:
		return Input.is_action_just_pressed(action)
	return _just_pressed_actions.get(action, false)


func _clear_just_pressed() -> void:
	_just_pressed_actions.clear()


func _reset_air() -> void:
	used_wall_jump = false
	air_dash_used = false
	double_jump_used = false


func _can_wall_slide() -> bool:
	return is_on_wall() and not is_on_floor()

# ════════════════════════════════════════════════════════════════════
# TRY ACTIONS — return true if action was taken
# ════════════════════════════════════════════════════════════════════

func _try_jump() -> bool:
	if jump_buffer > 0:
		var jv := JUMP_VELOCITY
		if Settings.secret_mega_jump:
			jv *= 1.8
		velocity.y = jv
		jump_buffer = 0.0
		transition("Jump")
		return true
	return false


func _try_double_jump() -> bool:
	if jump_buffer <= 0 or double_jump_used:
		return false
	# Survive: requires upgrade. Infinite: not available (no move_upgrades = no double jump).
	if not move_upgrades or not move_upgrades.has(MoveUpgrades.Type.DOUBLE_JUMP):
		return false
	double_jump_used = true
	velocity.y = JUMP_VELOCITY * 0.85  # Slightly weaker than ground jump
	jump_buffer = 0.0
	stretch()
	spawn_particles(6, player_color, Vector2.DOWN, 0.8)
	if sfx_jump:
		Audio.play_sfx(sfx_jump)
	rumble(0.1, 0.1, 0.06)
	transition("Jump")
	return true


func _try_dash() -> bool:
	if dash_buffer <= 0:
		return false
	if dash_cooldown_timer > 0 and not Settings.secret_infinite_dash:
		return false
	if move_upgrades:
		# Survive mode — gated by upgrades
		if _grounded():
			if not move_upgrades.has(MoveUpgrades.Type.DASH):
				return false
		else:
			if air_dash_used and not Settings.secret_infinite_dash:
				return false
			if not Settings.secret_infinite_dash and not (move_upgrades.has(MoveUpgrades.Type.AIR_DASH) or move_upgrades.has(MoveUpgrades.Type.OVERDRIVE_DASH)):
				return false
	else:
		# Infinite mode — everything unlocked
		if not _grounded() and air_dash_used and not Settings.secret_infinite_dash:
			return false
	transition("Dash")
	return true

# ════════════════════════════════════════════════════════════════════
# DAMAGE
# ════════════════════════════════════════════════════════════════════

func take_damage(amount: int, source_position := Vector2.ZERO) -> void:
	if is_dead:
		return
	if invincible_timer > 0 or Settings.secret_invincible:
		return
	health -= amount
	if source_position != Vector2.ZERO:
		facing = signf(global_position.x - source_position.x)
	if health <= 0:
		die()
	else:
		transition("Hurt")


func die() -> void:
	if Settings.secret_invincible:
		return
	# Second wind — survive one lethal hit
	if xp_tracker and xp_tracker.has_second_wind and not xp_tracker._second_wind_used:
		xp_tracker._second_wind_used = true
		health = 1
		invincible_timer = INVINCIBILITY_TIME
		flash_white(0.3)
		return
	if is_dead:
		return

	# In multiplayer, only the authority (owner) should execute death
	if multiplayer.has_multiplayer_peer():
		if is_multiplayer_authority():
			# We own this player — die locally
			_execute_death()
		elif multiplayer.is_server():
			# Host detected a remote player should die — tell the owner
			_request_die.rpc_id(get_multiplayer_authority())
		# else: client detected someone else dying — ignore, server handles it
	else:
		# Singleplayer
		_execute_death()


@rpc("any_peer", "call_remote", "reliable")
func _request_die() -> void:
	# The server told us to die — only execute if we own this player
	if is_multiplayer_authority():
		_execute_death()


func _execute_death() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	SaveData.add_death()
	transition("Dead")
