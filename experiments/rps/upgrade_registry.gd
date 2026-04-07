class_name UpgradeRegistry
## Central registry of all upgrade cards. Each card has metadata and an apply function.

enum Category { WEAPON, MOVEMENT, PASSIVE }
enum Rarity { COMMON, UNCOMMON, RARE }

const RARITY_COLORS := {
	Rarity.COMMON: Color(0.6, 0.6, 0.6),
	Rarity.UNCOMMON: Color(0.3, 0.8, 1.0),
	Rarity.RARE: Color(1, 0.8, 0.2),
}

const RARITY_WEIGHTS := {
	Rarity.COMMON: 5,
	Rarity.UNCOMMON: 3,
	Rarity.RARE: 1,
}

const CATEGORY_LABELS := {
	Category.WEAPON: "WEAPON",
	Category.MOVEMENT: "MOVEMENT",
	Category.PASSIVE: "PASSIVE",
}


static func get_all_cards() -> Array:
	return [
		# ── WEAPON ──────────────────────────────────────────
		{
			"id": "multi_shot",
			"name": "MULTI-SHOT",
			"desc": "+1 projectile per shot",
			"category": Category.WEAPON,
			"rarity": Rarity.UNCOMMON,
			"max_stacks": 3,
		},
		{
			"id": "pierce",
			"name": "PIERCE",
			"desc": "Shots pass through 1 enemy",
			"category": Category.WEAPON,
			"rarity": Rarity.UNCOMMON,
			"max_stacks": 3,
		},
		{
			"id": "homing",
			"name": "HOMING",
			"desc": "Projectiles track enemies",
			"category": Category.WEAPON,
			"rarity": Rarity.RARE,
			"max_stacks": 1,
		},
		{
			"id": "blast_radius",
			"name": "BLAST RADIUS",
			"desc": "Hits damage nearby enemies",
			"category": Category.WEAPON,
			"rarity": Rarity.UNCOMMON,
			"max_stacks": 2,
		},
		{
			"id": "extended_range",
			"name": "EXTENDED RANGE",
			"desc": "+50% auto-fire range",
			"category": Category.WEAPON,
			"rarity": Rarity.COMMON,
			"max_stacks": 4,
		},
		{
			"id": "faster_projectiles",
			"name": "FASTER SHOTS",
			"desc": "+30% projectile speed",
			"category": Category.WEAPON,
			"rarity": Rarity.COMMON,
			"max_stacks": 4,
		},
		# ── MOVEMENT ────────────────────────────────────────
		{
			"id": "dash",
			"name": "DASH",
			"desc": "Unlocks ground dash",
			"category": Category.MOVEMENT,
			"rarity": Rarity.COMMON,
			"max_stacks": 1,
		},
		{
			"id": "air_dash",
			"name": "AIR DASH",
			"desc": "Dash in the air",
			"category": Category.MOVEMENT,
			"rarity": Rarity.COMMON,
			"max_stacks": 1,
		},
		{
			"id": "overdrive_dash",
			"name": "OVERDRIVE",
			"desc": "Aimed air dash (hold + aim)",
			"category": Category.MOVEMENT,
			"rarity": Rarity.RARE,
			"max_stacks": 1,
		},
		{
			"id": "double_jump",
			"name": "DOUBLE JUMP",
			"desc": "Jump again in mid-air",
			"category": Category.MOVEMENT,
			"rarity": Rarity.UNCOMMON,
			"max_stacks": 1,
		},
		{
			"id": "wall_jump",
			"name": "WALL JUMP",
			"desc": "Jump off walls",
			"category": Category.MOVEMENT,
			"rarity": Rarity.COMMON,
			"max_stacks": 1,
		},
		{
			"id": "fast_fall",
			"name": "FAST FALL",
			"desc": "Hold down to fall faster",
			"category": Category.MOVEMENT,
			"rarity": Rarity.COMMON,
			"max_stacks": 1,
		},
		# ── PASSIVE ─────────────────────────────────────────
		{
			"id": "magnet",
			"name": "MAGNET",
			"desc": "+40px pickup pull radius",
			"category": Category.PASSIVE,
			"rarity": Rarity.COMMON,
			"max_stacks": 5,
		},
		{
			"id": "xp_boost",
			"name": "XP BOOST",
			"desc": "+25% XP gain",
			"category": Category.PASSIVE,
			"rarity": Rarity.COMMON,
			"max_stacks": 4,
		},
		{
			"id": "extra_hp",
			"name": "EXTRA HP",
			"desc": "+1 max health",
			"category": Category.PASSIVE,
			"rarity": Rarity.UNCOMMON,
			"max_stacks": 5,
		},
		{
			"id": "speed_boost",
			"name": "SPEED BOOST",
			"desc": "+15% run speed",
			"category": Category.PASSIVE,
			"rarity": Rarity.COMMON,
			"max_stacks": 4,
		},
		{
			"id": "armor",
			"name": "ARMOR",
			"desc": "Reduce damage taken by 1",
			"category": Category.PASSIVE,
			"rarity": Rarity.UNCOMMON,
			"max_stacks": 2,
		},
		{
			"id": "second_wind",
			"name": "SECOND WIND",
			"desc": "Survive one lethal hit",
			"category": Category.PASSIVE,
			"rarity": Rarity.RARE,
			"max_stacks": 1,
		},
		{
			"id": "fire_rate_up",
			"name": "FIRE RATE UP",
			"desc": "-10% fire cooldown",
			"category": Category.PASSIVE,
			"rarity": Rarity.COMMON,
			"max_stacks": 5,
		},
		{
			"id": "thorns",
			"name": "THORNS",
			"desc": "Damage enemies on contact",
			"category": Category.PASSIVE,
			"rarity": Rarity.UNCOMMON,
			"max_stacks": 1,
		},
	]


## Apply a card to a player. Returns true if applied successfully.
static func apply_card(card_id: String, player: CharacterBody2D) -> bool:
	var tracker : Node = player.get("xp_tracker")
	if not tracker:
		return false
	var mu : Node = player.get("move_upgrades")

	match card_id:
		# Weapon
		"multi_shot":
			tracker.multi_shot += 1
		"pierce":
			tracker.pierce += 1
		"homing":
			tracker.has_homing = true
		"blast_radius":
			tracker.blast_radius += 30.0
		"extended_range":
			tracker.range_bonus += 0.5
		"faster_projectiles":
			tracker.projectile_speed_bonus += 0.3
		# Movement
		"dash":
			if mu: mu.add(MoveUpgrades.Type.DASH)
		"air_dash":
			if mu: mu.add(MoveUpgrades.Type.AIR_DASH)
		"overdrive_dash":
			if mu: mu.add(MoveUpgrades.Type.OVERDRIVE_DASH)
		"double_jump":
			if mu: mu.add(MoveUpgrades.Type.DOUBLE_JUMP)
		"wall_jump":
			if mu: mu.add(MoveUpgrades.Type.WALL_JUMP)
		"fast_fall":
			if mu: mu.add(MoveUpgrades.Type.FAST_FALL)
		# Passive
		"magnet":
			tracker.magnet_bonus += 40.0
		"xp_boost":
			tracker.xp_mult += 0.25
		"extra_hp":
			tracker.extra_hp += 1
			player.health += 1
		"speed_boost":
			tracker.speed_bonus += 0.15
		"armor":
			tracker.armor += 1
		"second_wind":
			tracker.has_second_wind = true
		"fire_rate_up":
			tracker.fire_rate_bonus += 0.1
		"thorns":
			tracker.has_thorns = true
		_:
			return false
	return true


## Get N random cards, weighted by rarity. Excludes maxed-out cards.
static func pick_random_cards(count: int, player: CharacterBody2D) -> Array:
	var tracker : Node = player.get("xp_tracker")
	var mu : Node = player.get("move_upgrades")
	var all := get_all_cards()
	var available : Array = []

	for card in all:
		var stacks := _get_current_stacks(card["id"], tracker, mu)
		if stacks >= card["max_stacks"]:
			continue
		available.append(card)

	# Weighted selection
	var picked : Array = []
	for _i in count:
		if available.is_empty():
			break
		var card := _weighted_pick(available)
		picked.append(card)
		available.erase(card)

	return picked


static func _weighted_pick(cards: Array) -> Dictionary:
	var total_weight := 0
	for card in cards:
		total_weight += RARITY_WEIGHTS.get(card["rarity"], 1)
	var roll := randi() % maxi(total_weight, 1)
	var cumulative := 0
	for card in cards:
		cumulative += RARITY_WEIGHTS.get(card["rarity"], 1)
		if roll < cumulative:
			return card
	return cards[0]


static func _get_current_stacks(card_id: String, tracker: Node, mu: Node) -> int:
	if not tracker:
		return 0
	match card_id:
		"multi_shot": return tracker.multi_shot
		"pierce": return tracker.pierce
		"homing": return 1 if tracker.has_homing else 0
		"blast_radius": return int(tracker.blast_radius / 30.0)
		"extended_range": return int(tracker.range_bonus / 0.5)
		"faster_projectiles": return int(tracker.projectile_speed_bonus / 0.3)
		"magnet": return int(tracker.magnet_bonus / 40.0)
		"xp_boost": return int((tracker.xp_mult - 1.0) / 0.25)
		"extra_hp": return tracker.extra_hp
		"speed_boost": return int(tracker.speed_bonus / 0.15)
		"armor": return tracker.armor
		"second_wind": return 1 if tracker.has_second_wind else 0
		"fire_rate_up": return int(tracker.fire_rate_bonus / 0.1)
		"thorns": return 1 if tracker.has_thorns else 0
		"dash": return 1 if mu and mu.has(MoveUpgrades.Type.DASH) else 0
		"air_dash": return 1 if mu and mu.has(MoveUpgrades.Type.AIR_DASH) else 0
		"overdrive_dash": return 1 if mu and mu.has(MoveUpgrades.Type.OVERDRIVE_DASH) else 0
		"double_jump": return 1 if mu and mu.has(MoveUpgrades.Type.DOUBLE_JUMP) else 0
		"wall_jump": return 1 if mu and mu.has(MoveUpgrades.Type.WALL_JUMP) else 0
		"fast_fall": return 1 if mu and mu.has(MoveUpgrades.Type.FAST_FALL) else 0
	return 0
