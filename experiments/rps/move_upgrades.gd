class_name MoveUpgrades
extends Node
## Manages 3 movement upgrade slots. Enemies drop these on death.
## Overdrive and regular air dash are mutually exclusive — overdrive wins.

signal upgrades_changed(slots: Array)

enum Type { DASH, AIR_DASH, OVERDRIVE_DASH, FAST_FALL, DOUBLE_JUMP, WALL_JUMP }

var slots: Array = []  # Array of Type values
const MAX_SLOTS := 3

# Display names
const NAMES := {
	Type.DASH: "DASH",
	Type.AIR_DASH: "AIR DASH",
	Type.OVERDRIVE_DASH: "OVERDRIVE",
	Type.FAST_FALL: "FAST FALL",
	Type.DOUBLE_JUMP: "DOUBLE JUMP",
	Type.WALL_JUMP: "WALL JUMP",
}

# Colors for each upgrade
const COLORS := {
	Type.DASH: Color(0, 0.9, 0.8),
	Type.AIR_DASH: Color(0.4, 0.8, 1.0),
	Type.OVERDRIVE_DASH: Color(1.0, 0.5, 0.0),
	Type.FAST_FALL: Color(1.0, 0.8, 0.2),
	Type.DOUBLE_JUMP: Color(0.2, 1.0, 0.4),
	Type.WALL_JUMP: Color(0.8, 0.4, 1.0),
}


func has(upgrade: Type) -> bool:
	return upgrade in slots


func add(upgrade: Type) -> void:
	# Mutual exclusivity: overdrive and air_dash can't coexist
	if upgrade == Type.OVERDRIVE_DASH and has(Type.AIR_DASH):
		# Overdrive replaces air dash in its slot
		var idx := slots.find(Type.AIR_DASH)
		slots[idx] = Type.OVERDRIVE_DASH
		upgrades_changed.emit(slots)
		return
	if upgrade == Type.AIR_DASH and has(Type.OVERDRIVE_DASH):
		# Downgrade: overdrive stays, air dash replaces it
		var idx := slots.find(Type.OVERDRIVE_DASH)
		slots[idx] = Type.AIR_DASH
		upgrades_changed.emit(slots)
		return

	# Don't duplicate
	if has(upgrade):
		return

	if slots.size() < MAX_SLOTS:
		slots.append(upgrade)
	else:
		# Replace last slot
		slots[MAX_SLOTS - 1] = upgrade
	upgrades_changed.emit(slots)


func get_slots() -> Array:
	return slots


func get_upgrade_name(upgrade: Type) -> String:
	return NAMES.get(upgrade, "???")


func get_color(upgrade: Type) -> Color:
	return COLORS.get(upgrade, Color.WHITE)


func reset() -> void:
	slots.clear()
	upgrades_changed.emit(slots)


static func random_type() -> Type:
	return [Type.DASH, Type.AIR_DASH, Type.OVERDRIVE_DASH, Type.FAST_FALL, Type.DOUBLE_JUMP, Type.WALL_JUMP].pick_random()
