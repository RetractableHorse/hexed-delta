class_name WeaponManager
extends Node
## Manages the player's two weapon slots with stacking.
##
## Picking up the same type as your active weapon STACKS — fire rate increases.
## Picking up a different type replaces secondary and resets the stack.
## Swapping active/secondary preserves each slot's stack.

signal weapon_changed(active: RPS.WeaponType, secondary: RPS.WeaponType)
signal weapon_picked_up(type: RPS.WeaponType)
signal stack_changed(count: int)

var active: RPS.WeaponType = RPS.WeaponType.NONE
var secondary: RPS.WeaponType = RPS.WeaponType.NONE
var active_stack := 0   # How many consecutive same-type pickups on active
var secondary_stack := 0

const MAX_STACK := 7


func swap() -> void:
	var tmp_type := active
	var tmp_stack := active_stack
	active = secondary
	active_stack = secondary_stack
	secondary = tmp_type
	secondary_stack = tmp_stack
	weapon_changed.emit(active, secondary)
	stack_changed.emit(active_stack)


func pickup(type: RPS.WeaponType) -> void:
	if active == RPS.WeaponType.NONE:
		# First weapon — goes to active, stack 1
		active = type
		active_stack = 1
	elif type == active:
		# Same as active — STACK IT
		active_stack = mini(active_stack + 1, MAX_STACK)
	elif secondary == RPS.WeaponType.NONE:
		# Second slot empty — fill it
		secondary = type
		secondary_stack = 1
	else:
		# Different type, both full — replace secondary, reset its stack
		secondary = type
		secondary_stack = 1
	weapon_picked_up.emit(type)
	weapon_changed.emit(active, secondary)
	stack_changed.emit(active_stack)


func has_weapon() -> bool:
	return active != RPS.WeaponType.NONE


func get_active() -> RPS.WeaponType:
	return active


func get_secondary() -> RPS.WeaponType:
	return secondary


func get_stack() -> int:
	return active_stack


func get_fire_rate_mult() -> float:
	# Each stack level reduces fire interval
	# Stack 1 = 1.0x, stack 7 = ~0.25x (4x faster)
	if active_stack <= 1:
		return 1.0
	return maxf(1.0 - (active_stack - 1) * 0.12, 0.25)


func reset() -> void:
	active = RPS.WeaponType.NONE
	secondary = RPS.WeaponType.NONE
	active_stack = 0
	secondary_stack = 0
	weapon_changed.emit(active, secondary)
	stack_changed.emit(0)
