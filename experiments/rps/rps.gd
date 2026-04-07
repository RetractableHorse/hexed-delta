class_name RPS
## Core RPS types, matchup logic, and constants. Shared by all RPS systems.

enum WeaponType { NONE, ROCK, PAPER, SCISSORS }

# Combat timing
const KILL_TIME_ADVANTAGE := 0.3
const KILL_TIME_NEUTRAL := 1.5
const AUTO_FIRE_RANGE := 360.0
const PROJECTILE_SPEED := 400.0

# Matchup colors
const COLOR_ROCK := Color(0.9, 0.4, 0.2)       # Orange
const COLOR_PAPER := Color(0.3, 0.7, 1.0)       # Blue
const COLOR_SCISSORS := Color(1.0, 0.3, 0.5)    # Red-pink
const COLOR_NONE := Color(0.4, 0.4, 0.4)        # Grey


## Returns: 1 = advantage, 0 = neutral, -1 = disadvantage/can't attack
static func get_matchup(attacker: WeaponType, defender: WeaponType) -> int:
	if attacker == WeaponType.NONE:
		return -1
	if attacker == defender:
		return 0
	match attacker:
		WeaponType.ROCK:
			return 1 if defender == WeaponType.SCISSORS else -1
		WeaponType.PAPER:
			return 1 if defender == WeaponType.ROCK else -1
		WeaponType.SCISSORS:
			return 1 if defender == WeaponType.PAPER else -1
	return -1


## Kill time based on matchup result. Returns -1.0 if immune.
static func get_kill_time(matchup: int) -> float:
	match matchup:
		1: return KILL_TIME_ADVANTAGE
		0: return KILL_TIME_NEUTRAL
		_: return -1.0


static func get_color(type: WeaponType) -> Color:
	match type:
		WeaponType.ROCK: return COLOR_ROCK
		WeaponType.PAPER: return COLOR_PAPER
		WeaponType.SCISSORS: return COLOR_SCISSORS
		_: return COLOR_NONE


static func get_name(type: WeaponType) -> String:
	match type:
		WeaponType.ROCK: return "ROCK"
		WeaponType.PAPER: return "PAPER"
		WeaponType.SCISSORS: return "SCISSORS"
		_: return "NONE"
