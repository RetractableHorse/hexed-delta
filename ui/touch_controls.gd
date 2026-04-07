extends CanvasLayer
## On-screen touch controls — dynamic virtual analog (left), tap/swipe zone (right).
## Left half: touch to spawn analog stick, drag to move.
## Right half: tap to jump, swipe to dash.
##
## IMPORTANT: Buttons bypass Input.is_action_just_pressed (which doesn't work
## with Input.action_press due to physics frame counter mismatch) and instead
## directly set the player's input buffers for reliable multitouch.

# ── Colours ──────────────────────────────────────────────────────────
const CLR_BASE := Color(0, 0.9, 0.8, 0.08)
const CLR_BASE_ACTIVE := Color(0, 0.9, 0.8, 0.18)
const CLR_TIP := Color(0, 0.9, 0.8, 0.25)
const CLR_TIP_ACTIVE := Color(0, 0.9, 0.8, 0.55)
const CLR_BTN := Color(0, 0.9, 0.8, 0.10)
const CLR_BTN_ACTIVE := Color(0, 0.9, 0.8, 0.35)
const CLR_OUTLINE := Color(0, 0.9, 0.8, 0.22)
const CLR_LABEL := Color(0, 0.9, 0.8, 0.35)

# ── Analog stick config ─────────────────────────────────────────────
const STICK_BASE_RADIUS := 40.0
const STICK_TIP_RADIUS := 16.0
const STICK_DEADZONE := 8.0
const STICK_CLAMPZONE := 34.0

# ── Tap / swipe config ──────────────────────────────────────────────
const SWIPE_THRESHOLD := 18.0
const TAP_COMMIT_TIME := 0.07
const JUMP_HEX_RADIUS := 36.0
const DASH_HEX_RADIUS := 28.0

# ── Internal state ───────────────────────────────────────────────────
var _vp_w := 640.0
var _vp_h := 360.0
var _mobile := false
var _force_hidden := false
var _players: Array = []

# Stick
var _stick_touch := -1
var _stick_center := Vector2.ZERO
var _stick_tip_pos := Vector2.ZERO
var _stick_output := Vector2.ZERO
var _stick_active := false

# Right-side tap/swipe
var _right_touch := -1
var _right_start := Vector2.ZERO
var _right_timer := 0.0
var _right_committed := false
var _right_action := ""

# Visual positions
var _jump_center := Vector2.ZERO
var _dash_center := Vector2.ZERO

# Drawing surface
var _canvas: Control


func _ready() -> void:
	layer = 60

	_vp_w = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	_vp_h = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	_mobile = _is_mobile()

	_jump_center = Vector2(_vp_w - 65, _vp_h - 50)
	_dash_center = Vector2(_vp_w - 65, _vp_h - 110)

	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)

	_apply_visibility()


# ── Public ───────────────────────────────────────────────────────────

func set_players(p: Array) -> void:
	_players = p


func set_hidden(hidden: bool) -> void:
	_force_hidden = hidden
	_apply_visibility()


# ── Visibility ───────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_apply_visibility()

	# Tap commit timer
	if _right_touch != -1 and not _right_committed:
		_right_timer += delta
		if _right_timer >= TAP_COMMIT_TIME:
			_commit_right("jump")


func _apply_visibility() -> void:
	var should_show := (_mobile or Settings.force_touch) and not _force_hidden
	if visible != should_show:
		visible = should_show
		set_process_input(should_show)
		if not should_show:
			_release_all()
		_canvas.queue_redraw()


static func _is_mobile() -> bool:
	var os_name := OS.get_name()
	return os_name == "Android" or os_name == "iOS" or OS.has_feature("mobile")


# ── Coordinate conversion ───────────────────────────────────────────

func _to_viewport(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_screen_transform().affine_inverse() * screen_pos


# ── Input handling ───────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventScreenTouch:
		var pos := _to_viewport(event.position)
		if event.pressed:
			_on_touch_down(event.index, pos)
		else:
			_on_touch_up(event.index)

	elif event is InputEventScreenDrag:
		var pos := _to_viewport(event.position)
		_on_touch_move(event.index, pos)

	# Mouse fallback — desktop only
	elif not _mobile:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_touch_down(0, event.position)
			else:
				_on_touch_up(0)
		elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_on_touch_move(0, event.position)


func _on_touch_down(index: int, pos: Vector2) -> void:
	# Right half = tap/swipe zone
	if pos.x >= _vp_w * 0.5:
		if _right_touch == -1:
			_right_touch = index
			_right_start = pos
			_right_timer = 0.0
			_right_committed = false
			_right_action = ""
		return

	# Left half = analog stick
	if _stick_touch == -1:
		_stick_touch = index
		_stick_center = pos
		_stick_tip_pos = pos
		_stick_active = false
		_stick_output = Vector2.ZERO
		_canvas.queue_redraw()


func _on_touch_up(index: int) -> void:
	if index == _stick_touch:
		_stick_touch = -1
		_stick_active = false
		_stick_output = Vector2.ZERO
		_release_stick_actions()
		_canvas.queue_redraw()

	if index == _right_touch:
		if _right_committed:
			Input.action_release(_right_action)
		else:
			# Quick tap = jump — inject buffer directly
			_inject_buffer("jump")
			_right_action = "jump"
		_right_touch = -1
		_right_committed = false
		_canvas.queue_redraw()


func _on_touch_move(index: int, pos: Vector2) -> void:
	# Stick drag
	if index == _stick_touch:
		var vector := pos - _stick_center
		vector = vector.limit_length(STICK_CLAMPZONE)
		_stick_tip_pos = _stick_center + vector

		if vector.length() > STICK_DEADZONE:
			_stick_active = true
			_stick_output = (vector - vector.normalized() * STICK_DEADZONE) / (STICK_CLAMPZONE - STICK_DEADZONE)
		else:
			_stick_active = false
			_stick_output = Vector2.ZERO

		_update_stick_actions()
		_canvas.queue_redraw()

	# Right-side swipe detection
	if index == _right_touch and not _right_committed:
		if pos.distance_to(_right_start) >= SWIPE_THRESHOLD:
			_commit_right("dash")


func _commit_right(action: String) -> void:
	_right_committed = true
	_right_action = action
	# Set held state for systems that check is_action_pressed (e.g. variable jump)
	Input.action_press(action)
	# Directly inject buffer into players — bypasses is_action_just_pressed entirely
	_inject_buffer(action)
	_canvas.queue_redraw()


# ── Direct player buffer injection ───────────────────────────────────
# Input.action_press does NOT reliably trigger Input.is_action_just_pressed
# because the physics frame counter increments between _input() and
# _physics_process(). So we set the player's buffers directly.

func _inject_buffer(action: String) -> void:
	for p in _players:
		if not is_instance_valid(p):
			continue
		# In co-op, only inject into the keyboard/touch player (device -1)
		if Settings.player_count > 1 and p.device != -1:
			continue
		match action:
			"jump":
				p.jump_buffer = p.BUFFER_TIME
			"dash":
				p.dash_buffer = p.BUFFER_TIME


# ── Stick actions (movement uses is_action_pressed which DOES work) ──

func _update_stick_actions() -> void:
	if _stick_output.x < -0.01:
		Input.action_press("move_left", absf(_stick_output.x))
		Input.action_release("move_right")
	elif _stick_output.x > 0.01:
		Input.action_press("move_right", _stick_output.x)
		Input.action_release("move_left")
	else:
		Input.action_release("move_left")
		Input.action_release("move_right")

	if _stick_output.y > 0.3:
		Input.action_press("move_down", _stick_output.y)
	else:
		Input.action_release("move_down")


func _release_stick_actions() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_down")


func _release_all() -> void:
	if _stick_touch != -1:
		_release_stick_actions()
		_stick_touch = -1
	if _right_touch != -1:
		if _right_committed and _right_action != "":
			Input.action_release(_right_action)
		_right_touch = -1
		_right_committed = false


func _exit_tree() -> void:
	_release_all()


# ── Hexagon helpers ──────────────────────────────────────────────────

func _hex_points(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var angle := TAU / 6.0 * i - PI / 6.0
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts


func _draw_hex_filled(center: Vector2, radius: float, color: Color) -> void:
	_canvas.draw_colored_polygon(_hex_points(center, radius), color)


func _draw_hex_outline(center: Vector2, radius: float, color: Color, width := 1.0) -> void:
	var pts := _hex_points(center, radius)
	pts.append(pts[0])
	_canvas.draw_polyline(pts, color, width)


# ── Drawing ──────────────────────────────────────────────────────────

func _on_draw() -> void:
	if not visible:
		return

	# Analog stick (only when touching)
	if _stick_touch != -1:
		var bc := CLR_BASE_ACTIVE if _stick_active else CLR_BASE
		_draw_hex_filled(_stick_center, STICK_BASE_RADIUS, bc)
		_draw_hex_outline(_stick_center, STICK_BASE_RADIUS, CLR_OUTLINE)
		var tc := CLR_TIP_ACTIVE if _stick_active else CLR_TIP
		_draw_hex_filled(_stick_tip_pos, STICK_TIP_RADIUS, tc)
		_draw_hex_outline(_stick_tip_pos, STICK_TIP_RADIUS, Color(0, 0.9, 0.8, 0.45))

	# Jump hex
	var jump_lit := _right_action == "jump"
	_draw_hex_filled(_jump_center, JUMP_HEX_RADIUS, CLR_BTN_ACTIVE if jump_lit else CLR_BTN)
	_draw_hex_outline(_jump_center, JUMP_HEX_RADIUS, CLR_OUTLINE)
	_draw_centered_text("TAP", _jump_center + Vector2(0, -8), 7)
	_draw_centered_text("JUMP", _jump_center + Vector2(0, 6), 10)

	# Dash hex
	var dash_lit := _right_action == "dash" and _right_committed
	_draw_hex_filled(_dash_center, DASH_HEX_RADIUS, CLR_BTN_ACTIVE if dash_lit else CLR_BTN)
	_draw_hex_outline(_dash_center, DASH_HEX_RADIUS, CLR_OUTLINE)
	_draw_centered_text("SWIPE", _dash_center + Vector2(0, -6), 7)
	_draw_centered_text("DASH", _dash_center + Vector2(0, 6), 9)


func _draw_centered_text(text: String, center: Vector2, font_size: int) -> void:
	var font := ThemeDB.fallback_font
	var str_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var ascent := font.get_ascent(font_size)
	var pos := center + Vector2(-str_size.x * 0.5, ascent * 0.35)
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, CLR_LABEL)
