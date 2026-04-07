extends Node
## Wires all RPS systems into the existing Hexed Delta game.
## Add as child of test_level and call setup() after players are ready.

var _players: Array = []
var _platform_spawner: Node2D
var _scroll_manager: Node2D
var _weapon_hud: CanvasLayer
var _boss_hud: CanvasLayer
var _xp_bar: CanvasLayer
var _card_select: CanvasLayer
var _weapon_managers: Array[WeaponManager] = []
var _xp_trackers: Array = []
var _spawn_started := false
var _level_up_queue: Array = []  # Queue of {player, level} for sequential card selection

# Platform-based spawning: track which platforms already have entities
var _decorated_platforms: Dictionary = {}  # platform instance_id → true

# Spawn chances per platform
const ENEMY_CHANCE := 0.18       # ~1 in 5 platforms
const PICKUP_CHANCE := 0.04      # ~1 in 25 platforms — rare, every one matters
const ENEMY_NEAR_PICKUP := 0.35  # 35% chance to force a pickup near a recent enemy
const MIN_SPACING := 60.0  # Minimum distance between any two entities

# Boss state
var _boss_active := false
var _current_boss: RPSBoss = null
var _boss_count := 0
const BOSS_INTERVAL := 29.0
var _boss_timer := 0.0
const BOSS_HP_BASE := 5
const BOSS_HP_SCALE := 2

# Track last few enemy platforms to pair pickups near them
var _recent_enemy_platforms: Array = []
var _platforms_since_last_pickup := 0

# Track placed entity X positions to prevent overlap
var _placed_xs: Array[float] = []


func setup(players: Array, platform_spawner: Node2D, scroll_manager: Node2D) -> void:
	_players = players
	_platform_spawner = platform_spawner
	_scroll_manager = scroll_manager

	for p in _players:
		var wm := WeaponManager.new()
		wm.name = "WeaponManager"
		p.add_child(wm)
		_weapon_managers.append(wm)

		var combat := RPSCombat.new()
		combat.name = "RPSCombat"
		p.add_child(combat)
		combat.setup(wm)

		var mu := MoveUpgrades.new()
		mu.name = "MoveUpgrades"
		p.add_child(mu)
		p.move_upgrades = mu

		# XP Tracker
		var xpt := XPTracker.new()
		xpt.name = "XPTracker"
		p.add_child(xpt)
		p.xp_tracker = xpt
		_xp_trackers.append(xpt)
		var player_ref : CharacterBody2D = p  # Capture for closure
		xpt.leveled_up.connect(func(level: int): _on_player_leveled_up(player_ref, level))

		# Secret: all upgrades from the start
		if Settings.secret_all_upgrades:
			mu.add(MoveUpgrades.Type.DASH)
			mu.add(MoveUpgrades.Type.OVERDRIVE_DASH)
			mu.add(MoveUpgrades.Type.WALL_JUMP)

	_weapon_hud = preload("res://experiments/rps/weapon_hud.gd").new()
	add_child(_weapon_hud)
	_weapon_hud.setup_for_players(_players.size())
	for i in _weapon_managers.size():
		var idx := i  # Capture for closures
		_weapon_managers[i].weapon_changed.connect(func(a: RPS.WeaponType, s: RPS.WeaponType): _weapon_hud.update_weapons_for(idx, a, s))
		_weapon_managers[i].stack_changed.connect(func(c: int): _weapon_hud.update_stack_for(idx, c))
		_weapon_hud.update_weapons_for(i, RPS.WeaponType.NONE, RPS.WeaponType.NONE)

	_boss_hud = preload("res://experiments/rps/boss_health_bar.gd").new()
	add_child(_boss_hud)

	# XP bar HUD
	_xp_bar = preload("res://experiments/rps/xp_bar_hud.gd").new()
	add_child(_xp_bar)
	if _xp_trackers.size() > 0:
		_xp_trackers[0].xp_changed.connect(_xp_bar.update_xp)

	# Card selection screen
	_card_select = preload("res://experiments/rps/card_select.gd").new()
	add_child(_card_select)

	_boss_timer = BOSS_INTERVAL
	_spawn_started = true


func _process(_delta: float) -> void:
	# Swap weapon — solo: global input, co-op: per-player device
	if _players.size() <= 1:
		if Input.is_action_just_pressed("swap_weapon"):
			if _weapon_managers.size() > 0:
				_weapon_managers[0].swap()
	else:
		for i in _players.size():
			if i < _weapon_managers.size() and is_instance_valid(_players[i]):
				if _players[i]._action_just_pressed("swap_weapon"):
					_weapon_managers[i].swap()

	if _boss_active and _current_boss and is_instance_valid(_current_boss):
		_boss_hud.update_hp(_current_boss.current_hp)


func _physics_process(_delta: float) -> void:
	if not _spawn_started:
		return
	# Stop everything if all players are dead
	var all_dead := true
	for p in _players:
		if is_instance_valid(p) and not p.is_dead:
			all_dead = false
			break
	if all_dead:
		return
	if _boss_active:
		return

	# Boss timer
	_boss_timer -= _delta
	if _boss_timer <= 0:
		_trigger_boss()
		return

	# Scan platforms and decorate unvisited ones
	_decorate_platforms()


# ── Platform-based spawning ──────────────────────────────────────────

func _decorate_platforms() -> void:
	var cam_x := _get_camera_x()
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)

	# Entity spawning — only ahead of camera center to avoid re-spawning on old platforms
	var scan_left := cam_x
	var scan_right := cam_x + vp_w * 0.6

	for child in _platform_spawner.get_children():
		if not child is StaticBody2D:
			continue
		var plat : StaticBody2D = child
		var pid := plat.get_instance_id()
		if _decorated_platforms.has(pid):
			continue
		var px : float = plat.global_position.x
		if px < scan_left or px > scan_right:
			continue

		# Mark as decorated so we never revisit
		_decorated_platforms[pid] = true
		_platforms_since_last_pickup += 1

		var half_w : float = _get_platform_half_width(plat)
		var plat_y : float = plat.global_position.y

		# Skip very narrow platforms and moving/falling platforms
		if half_w < 15.0:
			continue
		var plat_type : String = plat.get_meta("plat_type", "normal")
		if plat_type == "moving" or plat_type == "falling" or plat_type == "thin":
			continue

		# Collect spike X positions on this platform
		var spike_xs : Array[float] = []
		for plat_child in plat.get_children():
			if plat_child is Area2D and plat_child.get_meta("is_spike", false):
				spike_xs.append(plat_child.position.x + px)

		# Skip platforms that are mostly spikes
		if spike_xs.size() > 0 and half_w < 30.0:
			continue

		# Roll for enemy
		var placed_enemy := false
		if randf() < ENEMY_CHANCE:
			var ex : float = _find_safe_x(px, half_w, spike_xs)
			if ex == 0.0:
				continue
			var enemy := RPSEnemy.new()
			enemy.type = _random_type()
			# Stage scaling — enemies get tougher each stage
			var stage := _get_current_stage()
			enemy.hp_bonus = stage  # Extra HP per stage
			enemy.global_position = Vector2(ex, plat_y - RPSEnemy.BODY_SIZE - 2)
			get_parent().add_child(enemy)
			_placed_xs.append(ex)
			placed_enemy = true
			_recent_enemy_platforms.append(pid)
			if _recent_enemy_platforms.size() > 4:
				_recent_enemy_platforms.pop_front()

		# Roll for weapon pickup — higher chance if enemy was recently placed without a nearby pickup
		var pickup_chance := PICKUP_CHANCE
		if _platforms_since_last_pickup >= 3:
			pickup_chance = 0.6  # Force pickups if drought
		if placed_enemy:
			pickup_chance = 0.0  # Don't stack enemy + pickup on same platform
		elif _recent_enemy_platforms.size() > 0 and randf() < ENEMY_NEAR_PICKUP:
			pickup_chance = 0.8  # High chance near recent enemies

		if randf() < pickup_chance:
			var wx : float = _find_safe_x(px, half_w, spike_xs)
			if wx == 0.0:
				continue
			var pickup := WeaponPickup.new()
			pickup.type = _random_type()
			pickup.global_position = Vector2(wx, plat_y - 8)
			get_parent().add_child(pickup)
			_placed_xs.append(wx)
			_platforms_since_last_pickup = 0

	# Prune old decorated entries for platforms that scrolled off
	var prune_x := cam_x - 200.0
	var to_erase: Array = []
	for pid in _decorated_platforms:
		var obj := instance_from_id(pid)
		if obj == null or (obj is Node2D and obj.global_position.x < prune_x):
			to_erase.append(pid)
	for pid in to_erase:
		_decorated_platforms.erase(pid)


# ── Boss ─────────────────────────────────────────────────────────────

func _trigger_boss() -> void:
	_boss_active = true
	_scroll_manager.pause_scroll()
	_boss_count += 1

	var num_phases := mini(2 + _boss_count / 2, 5)
	var phase_types: Array = []
	var all_types := [RPS.WeaponType.ROCK, RPS.WeaponType.PAPER, RPS.WeaponType.SCISSORS]
	for i in num_phases:
		phase_types.append(all_types.pick_random())

	var hp := BOSS_HP_BASE + _boss_count * BOSS_HP_SCALE

	var player_pos := Vector2.ZERO
	if _players.size() > 0 and is_instance_valid(_players[0]):
		player_pos = _players[0].global_position
	var boss_x := player_pos.x + 100.0
	var boss_y := player_pos.y - 50.0
	var target_pos := Vector2(boss_x, boss_y)

	_current_boss = RPSBoss.new()
	_current_boss.boss_name = BossNames.generate()
	_current_boss.z_index = 5
	if _players.size() > 0:
		_current_boss.setup(phase_types, hp, _players[0])
		_current_boss.set_players(_players)
	get_parent().add_child(_current_boss)
	_current_boss.begin_entrance(target_pos)
	print("[RPS] Boss spawned: %s → target (%d, %d)" % [_current_boss.boss_name, int(boss_x), int(boss_y)])

	_current_boss.phase_changed.connect(_on_boss_phase_changed)
	_current_boss.defeated.connect(_on_boss_defeated)

	_boss_hud.show_boss(
		_current_boss.boss_name,
		hp,
		num_phases,
		_current_boss.get_current_type()
	)


func _on_player_leveled_up(player: CharacterBody2D, level: int) -> void:
	_xp_bar.set_level(level)
	Juice.shake(get_tree(), 5.0)

	# Level-up particles burst from the player
	if is_instance_valid(player):
		player.spawn_particles(15, Color(1, 0.9, 0.2), Vector2.UP, 1.5)
		player.flash_white(0.2)

	# Queue the level-up for card selection
	_level_up_queue.append({"player": player, "level": level})
	if _level_up_queue.size() == 1:
		_show_next_card_select()


func _show_next_card_select() -> void:
	if _level_up_queue.is_empty():
		return
	var entry : Dictionary = _level_up_queue[0]
	var player : CharacterBody2D = entry["player"]
	var cards := UpgradeRegistry.pick_random_cards(3, player)
	if cards.is_empty():
		_level_up_queue.pop_front()
		return
	_card_select.show_cards(cards, player)
	# Wait for selection
	if not _card_select.card_selected.is_connected(_on_card_selected):
		_card_select.card_selected.connect(_on_card_selected)


func _on_card_selected(_card_id: String, _player: CharacterBody2D) -> void:
	_level_up_queue.pop_front()
	# Show next queued level-up if any
	if not _level_up_queue.is_empty():
		call_deferred("_show_next_card_select")


func _on_boss_phase_changed(phase: int, phase_type: RPS.WeaponType) -> void:
	_boss_hud.set_phase(phase, phase_type, _current_boss.health_per_phase)


func _on_boss_defeated() -> void:
	_boss_active = false
	_current_boss = null
	_boss_hud.hide_boss()
	_scroll_manager.resume_scroll(15.0)
	_boss_timer = BOSS_INTERVAL
	_decorated_platforms.clear()
	_recent_enemy_platforms.clear()
	_platforms_since_last_pickup = 0


# ── Helpers ──────────────────────────────────────────────────────────

func _find_safe_x(plat_x: float, half_w: float, spike_xs: Array[float]) -> float:
	# Try up to 8 random positions, return one not near a spike or existing entity.
	var inset : float = maxf(half_w * 0.25, 14.0)
	var left : float = plat_x - half_w + inset
	var right : float = plat_x + half_w - inset
	if left >= right:
		return 0.0
	# Prune old placed positions
	var cam_x := _get_camera_x()
	while _placed_xs.size() > 0 and _placed_xs[0] < cam_x - 200.0:
		_placed_xs.remove_at(0)
	for _attempt in 8:
		var try_x : float = randf_range(left, right)
		var safe := true
		for sx in spike_xs:
			if absf(try_x - sx) < 16.0:
				safe = false
				break
		if safe:
			for ox in _placed_xs:
				if absf(try_x - ox) < 50.0:
					safe = false
					break
		if safe:
			return try_x
	return 0.0


func _get_platform_half_width(plat: Node2D) -> float:
	for child in plat.get_children():
		if child is ColorRect:
			return child.size.x * 0.5
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return child.shape.size.x * 0.5
	return 30.0


func _get_current_stage() -> int:
	var level := get_parent()
	if level and level.has_node("StageManager"):
		return level.get_node("StageManager").current_stage
	# Fallback: check stage_mgr variable on the level
	if level and "stage_mgr" in level and level.stage_mgr:
		return level.stage_mgr.current_stage
	return 0


func _random_type() -> RPS.WeaponType:
	return [RPS.WeaponType.ROCK, RPS.WeaponType.PAPER, RPS.WeaponType.SCISSORS].pick_random()


func _get_camera_x() -> float:
	var cam := get_viewport().get_camera_2d()
	if cam:
		return cam.global_position.x
	return 0.0
