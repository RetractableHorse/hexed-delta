class_name XPTracker
extends Node
## Tracks XP, levels, and magnet radius for a player.

signal leveled_up(level: int)
signal xp_changed(current: int, needed: int)

var current_xp := 0
var current_level := 0
var magnet_bonus := 0.0  # Extra magnet radius from upgrades
var xp_mult := 1.0  # XP gain multiplier from upgrades

# Passive stat bonuses accumulated from cards
var speed_bonus := 0.0
var fire_rate_bonus := 0.0
var extra_hp := 0
var armor := 0
var has_second_wind := false
var _second_wind_used := false
var has_thorns := false
var multi_shot := 0  # Extra projectiles per shot
var pierce := 0  # Enemies a projectile can pass through
var has_homing := false
var blast_radius := 0.0
var range_bonus := 0.0
var projectile_speed_bonus := 0.0

const MAGNET_BASE := 40.0


func get_xp_for_level(level: int) -> int:
	return level * 8 + 5


func get_magnet_radius() -> float:
	return MAGNET_BASE + magnet_bonus


func add_xp(amount: int) -> void:
	current_xp += int(amount * xp_mult)
	var needed := get_xp_for_level(current_level + 1)
	xp_changed.emit(current_xp, needed)
	while current_xp >= needed:
		current_xp -= needed
		current_level += 1
		needed = get_xp_for_level(current_level + 1)
		leveled_up.emit(current_level)
		xp_changed.emit(current_xp, needed)


func get_progress() -> float:
	var needed := get_xp_for_level(current_level + 1)
	if needed <= 0:
		return 0.0
	return float(current_xp) / float(needed)
