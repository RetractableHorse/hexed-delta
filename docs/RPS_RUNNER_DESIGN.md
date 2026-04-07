# RPS Runner — Design Document

A comprehensive reference for building this game from the Hexed Delta skeleton.

---

## What Is This?

**RPS Runner** is a fast-paced infinite auto-scrolling 2D platformer with rock-paper-scissors combat. Built on the **Hexed Delta** codebase (Godot 4.6, GDScript, geometric primitives). The player is a triangle navigating procedurally generated platforms while managing weapons to defeat or avoid enemies based on RPS matchups.

**Core Fantasy:** You're not aiming. You're *routing under pressure.* The auto-scroll is the clock. The RPS system creates hard gates you can't brute force. Every pickup is a routing decision.

**Base Project:** Hexed Delta v1.9
**Engine:** Godot 4.6, GDScript
**Viewport:** 640x360, stretch mode `canvas_items`, nearest-neighbor filtering

---

## Core Loop

1. Auto-scroll pushes the world left at increasing speed
2. Enemies block platforms — they don't chase, they **gate progress**
3. Player picks up weapons (Rock, Paper, or Scissors) while running
4. Weapons auto-fire when enemies are in range
5. **RPS determines outcome:**
   - **Advantage:** Fast kill, keep moving
   - **Neutral:** Slow kill, costs time, scroll catches up
   - **Disadvantage:** Cannot kill — must route around or die
6. Scroll stops for boss fights
7. Boss defeated → scroll resumes
8. Repeat until death

---

## RPS System

### Matchup Table

| Weapon | Beats | Loses To | Neutral |
|--------|-------|----------|---------|
| Rock | Scissors | Paper | Rock |
| Paper | Rock | Scissors | Paper |
| Scissors | Paper | Rock | Scissors |

### Combat Outcomes

| Matchup | Result | Time Cost |
|---------|--------|-----------|
| Advantage (e.g., Rock vs Scissors) | Fast kill | ~0.3s |
| Neutral (e.g., Rock vs Rock) | Slow kill | ~1.5s |
| Disadvantage (e.g., Rock vs Paper) | **Cannot kill** | N/A — must avoid |

### Design Implications

- Advantage lets you plow through
- Neutral is survivable but risky — scroll pressure punishes hesitation
- Disadvantage forces routing decisions: jump over? go under? find another path?

---

## Weapon System

### Slots

- Player holds **2 weapons** at a time
- **One active**, one secondary
- Only the active weapon fires

### Swapping

- Dedicated button (suggest: Dash input repurposed, or new binding)
- Swapping is instant, no animation lock

### Pickup Behavior

- Pickups are visible on platforms with RPS icon above them
- Walking into a pickup **replaces the secondary slot**
- Active weapon is "protected" — swap something to secondary if you're okay losing it

### Starting State

- Player starts with **no weapons** (naked)
- Must pick up first weapon to have any offense
- Can still platform and avoid enemies while naked

---

## Enemy System

### Enemy Design

- Enemies are **geometric shapes** (varied designs — squares, hexagons, diamonds, whatever)
- Enemy **type** is shown via large RPS icon floating above their head
- Icons must be: large, high contrast, always visible — readability is king

### Enemy Behavior

- Enemies are **stationary blockers** — they don't chase
- They occupy platform space
- Contact with enemy = death (unless you kill them first via auto-fire)

### Enemy Spawning Rules

See **Solvability Guarantee** section.

---

## Visual Hierarchy

```
      ✂️       ← RPS icon (big, clear, always visible)
       
      ◇        ← Enemy shape (geometric, varied)
   ═══════     ← Platform
```

Weapon pickups:

```
      🪨       ← RPS icon above pickup
      ──       ← Pickup sprite on platform
```

Player HUD:

```
   [🪨] [📄]   ← Two slots, active weapon highlighted/bordered
                 Swap button toggles which is active
```

---

## Boss System

### Trigger

- Scroll stops when player reaches boss arena
- Boss spawns, fight begins
- No weapon pickups in arena — you fight with what you brought

### Boss Mechanics

- **Multi-phase:** Boss changes RPS type between phases
- **Platform control:** Boss can spawn, destroy, or move platforms
- **Deduction:** Player uses knowledge of RPS to deduce current boss type based on what works/doesn't work

### Boss Phase Example

```
Phase 1: Boss is Rock
  → Player with Paper = advantage, fast damage
  → Player with Scissors = disadvantage, must survive until phase shift

Phase 2: Boss shifts to Scissors
  → Now Rock is advantage
  → Paper is disadvantage
```

### Boss Defeat

- Boss dies → scroll resumes
- Speed may increase post-boss
- Continue infinite run

---

## Solvability Guarantee

**The game MUST guarantee a valid path forward at all times.**

### Spawner Rules

1. **Never spawn an unpassable enemy.** At any point, at least one of these must be true:
   - Player has advantage weapon for that enemy
   - Player has neutral weapon (slow kill but possible)
   - There's a route around (platforms above/below the enemy)

2. **Before a boss, guarantee useful weapon access.** If boss Phase 1 is Rock, there must be a Paper pickup reachable before the arena.

3. **No soft-locks.** If player holds Scissors/Scissors and a Rock enemy blocks the only path with no pickup before it — that's a broken seed. This cannot happen.

### Implementation Approach

The platform spawner needs to track:
- Player's current weapon loadout (or "naked" state)
- Upcoming enemy types in the spawn queue
- Available routing options (multi-path platforms)

Before spawning an enemy, validate that at least one solution exists given current player state.

---

## Hexed Delta Systems to Reuse

| System | File(s) | Modifications Needed |
|--------|---------|---------------------|
| Player FSM | `player/player.gd`, `player/states/*.gd` | Add weapon state, remove dash (repurpose input) |
| Scroll Manager | `levels/scroll_manager.gd` | Add pause/resume for boss fights |
| Platform Spawner | `levels/platform_spawner.gd` | Add enemy spawning, pickup spawning, solvability validation |
| Stage Manager | `levels/stage_manager.gd` | Add boss triggers, phase management |
| Audio System | `autoload/audio.gd`, `autoload/sfx_gen.gd` | Add new SFX: weapon fire, enemy death, boss phase shift |
| Input System | `player/player.gd` | Add swap weapon input |
| Save Data | `autoload/save_data.gd` | Same structure (high score, distance, deaths) |
| Touch Controls | `ui/touch_controls.gd` | Add swap button, remove dash button or repurpose |

---

## New Systems to Build

### Weapon Manager

**Location:** `player/weapon_manager.gd` (or integrate into player.gd)

Responsibilities:
- Track primary and secondary weapon slots (enum: NONE, ROCK, PAPER, SCISSORS)
- Handle swap input
- Handle pickup collision → replace secondary
- Expose `get_active_weapon()` for combat system

### Combat System

**Location:** `player/combat.gd` or `autoload/combat.gd`

Responsibilities:
- Detect enemies in range of player
- Auto-fire active weapon
- Calculate RPS matchup → determine kill speed or immunity
- Emit signals: `enemy_killed`, `enemy_immune`

### Enemy Base

**Location:** `enemies/enemy.gd`

Properties:
- `type`: ROCK, PAPER, or SCISSORS
- `health`: 1 (dies in one "hit" but hit timing varies by matchup)

Behavior:
- Stationary
- Display RPS icon above head (child node: Sprite2D or Label)
- On hit: check matchup, start kill timer or ignore if immune

### RPS Icon

**Location:** `ui/rps_icon.gd` + `ui/rps_icon.tscn`

Reusable component for:
- Enemy overhead icons
- Pickup icons
- HUD weapon slots

Should support: ROCK, PAPER, SCISSORS, NONE (empty) states

### Boss Base

**Location:** `enemies/boss.gd`

Properties:
- `phases`: Array of RPS types
- `current_phase`: int
- `health_per_phase`: int

Behavior:
- Phase-based type shifting
- Platform manipulation (spawn, destroy, move)
- Signals: `phase_changed`, `defeated`

### Pickup

**Location:** `pickups/weapon_pickup.gd`

Properties:
- `type`: ROCK, PAPER, or SCISSORS

Behavior:
- Display RPS icon above
- On player collision: call `player.weapon_manager.pickup(type)`

### HUD Weapon Display

**Location:** `ui/weapon_hud.gd`

Displays:
- Two weapon slots with RPS icons
- Active slot highlighted (border, glow, scale, whatever)
- Updates on swap, updates on pickup

---

## Input Map Additions

| Action | Keyboard | Gamepad | Purpose |
|--------|----------|---------|---------|
| `swap_weapon` | Left Shift (or Tab) | B (Button 1) or Right Trigger | Toggle active weapon |

Note: If repurposing dash, remove dash from player states entirely. Or keep dash and add a new binding — designer's call.

---

## Enum Definitions

```gdscript
enum WeaponType { NONE, ROCK, PAPER, SCISSORS }

# Matchup helper
func get_matchup(attacker: WeaponType, defender: WeaponType) -> int:
    if attacker == WeaponType.NONE:
        return -1  # Can't attack
    if attacker == defender:
        return 0  # Neutral
    match attacker:
        WeaponType.ROCK:
            return 1 if defender == WeaponType.SCISSORS else -1
        WeaponType.PAPER:
            return 1 if defender == WeaponType.ROCK else -1
        WeaponType.SCISSORS:
            return 1 if defender == WeaponType.PAPER else -1
    return -1

# Returns: 1 = advantage, 0 = neutral, -1 = disadvantage/none
```

---

## Constants to Define

```gdscript
const KILL_TIME_ADVANTAGE := 0.3   # Seconds to kill with advantage
const KILL_TIME_NEUTRAL := 1.5    # Seconds to kill with neutral
const AUTO_FIRE_RANGE := 120.0    # Pixels — how close enemy must be to trigger auto-fire
const WEAPON_PROJECTILE_SPEED := 400.0  # If using projectiles
```

---

## Open Questions for Implementation

1. **Auto-fire visual:** Projectile that travels? Or instant hit with VFX on enemy?
2. **Dash:** Keep dash as a movement ability? Or cut it entirely to simplify?
3. **Wall slide:** Keep or cut?
4. **Enemy death VFX:** Shatter like player death? Or simpler pop?
5. **Boss health bar:** Standard bar at top? Or phase pips?
6. **Working title:** "RPS Runner" is placeholder. Final name TBD.

---

## Implementation Order (Suggested)

1. **Weapon Manager** — Get slots, swap, and pickup working
2. **RPS Icon component** — Reusable for everything
3. **HUD weapon display** — Visual feedback for slots
4. **Basic enemy** — Stationary blocker with type and icon
5. **Combat system** — Auto-fire + matchup logic
6. **Spawner modifications** — Enemy spawning + solvability checks
7. **Pickup spawning** — Weapon pickups on platforms
8. **Scroll pause/resume** — For boss fights
9. **Boss base** — Multi-phase, platform control
10. **Polish** — VFX, SFX, juice

---

## Reference

**Base project:** Hexed Delta PROJECT_GUIDE.md
**Design lineage:** Vampire Survivors (auto-combat, build decisions) + traditional platformer (routing, execution) + RPS (hard counters, deduction)
