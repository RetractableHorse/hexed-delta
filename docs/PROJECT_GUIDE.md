# Hexed Delta — Project Guide

A comprehensive reference for anyone (human or AI) working on this codebase.

## What Is This?

**Hexed Delta** is a fast-paced infinite auto-scrolling 2D platformer built in **Godot 4.6** with GDScript. Every visual in the game is drawn with geometric primitives — no sprite assets. You play as a **triangle** navigating procedurally generated platforms that scroll left. The game has a heavy digital/cyber aesthetic with CRT shaders, synthesized SFX, and hexagonal UI elements.

**Current version:** v1.9
**Target platforms:** Desktop (Windows/Mac/Linux), Web (Newgrounds), Steam, Mobile (Android/iOS)
**Viewport:** 640x360, stretch mode `canvas_items`, nearest-neighbor filtering

---

## How the Game Works

1. The **scroll manager** pushes the world left at increasing speed (70-281 units/s)
2. The **platform spawner** procedurally generates platforms ahead of the camera
3. The **stage manager** cycles through 10 color palettes every 30 seconds
4. The player must keep up — falling off the left edge or bottom = death
5. Score is based on distance traveled and time survived
6. High scores are saved locally

---

## Project Structure

```
hexed-landscape/
  autoload/           — 8 singletons (audio, music, settings, save data, etc.)
  player/             — Player CharacterBody2D + FSM states
    states/           — 8 state scripts (idle, run, jump, fall, dash, wall_slide, hurt, dead)
  levels/             — Test level, scroll manager, platform spawner, stage manager, grid bg
  ui/                 — Title screen, score HUD, pause menu, options, touch controls
  multiplayer/        — Online multiplayer (currently shelved), couch co-op works
  shaders/            — CRT scanline shader, glow outline shader
  audio/              — Audio bus layout
  music/              — 25 music tracks (electronic/chiptune)
  fonts/              — Game fonts
  enemies/square/     — Empty (planned: square enemies)
  allies/circle/      — Empty (planned: circle allies)
  docs/               — This file, store descriptions, design notes
```

---

## Autoload Singletons

Registered in `project.godot` under `[autoload]`. All are always available globally.

| Singleton | File | Purpose |
|-----------|------|---------|
| `Audio` | `autoload/audio.gd` | Music player + 12-voice SFX pool. Always use `Audio.play_sfx(stream)` and `Audio.play_music(stream)`. |
| `MusicManager` | `autoload/music_manager.gd` | Shuffled playlist playback. Tracks auto-advance. Shows notification banner on track change. |
| `SaveData` | `autoload/save_data.gd` | High score, distance, landings, death count. Saved to `user://highscores.dat`. `reset_all()` clears everything. |
| `PlaylistLoader` | `autoload/playlist_loader.gd` | Loads 25 tracks from `res://music/` at startup into `MusicManager.playlist`. |
| `SfxGen` | `autoload/sfx_gen.gd` | Generates all SFX at runtime via PCM synthesis. Jump chirps, dash bursts, death buzzes, land thuds — no audio files needed. |
| `Settings` | `autoload/settings.gd` | Audio volumes (master/music/sfx), player count, device assignments, `force_touch` flag. Saved to `user://settings.dat`. |
| `SteamInit` | `multiplayer/steam_init.gd` | Lazy Steam SDK init. Only initializes when multiplayer is entered, not on startup. Falls back to ENet if unavailable. |
| `GlobalMP` | `multiplayer/global_mp.gd` | Server-authoritative multiplayer state. Player registry, RPCs, lobby management. See Multiplayer section. |

---

## Player Architecture

**Main script:** `player/player.gd` (extends CharacterBody2D)

### Movement Constants

| Constant | Value | Notes |
|----------|-------|-------|
| `RUN_SPEED` | 180 | Max horizontal speed |
| `ACCELERATION` | 1600 | Ground acceleration |
| `AIR_ACCELERATION` | 1280 | Air control (slightly less) |
| `FRICTION` | 1400 | Ground deceleration |
| `JUMP_VELOCITY` | -420 | Initial jump impulse |
| `GRAVITY_UP` | 980 | Gravity while rising |
| `GRAVITY_DOWN` | 1400 | Gravity while falling (heavier) |
| `MAX_FALL_SPEED` | 500 | Terminal velocity |
| `DASH_SPEED` | 380 | Dash velocity |
| `DASH_DURATION` | 0.18s | Dash length |
| `WALL_SLIDE_SPEED` | 60 | Max wall slide fall speed |
| `WALL_JUMP_VELOCITY` | (280, -320) | Wall jump impulse |
| `COYOTE_TIME` | 0.1s | Jump grace period after leaving ground |
| `BUFFER_TIME` | 0.1s | Input buffer window |
| `FAST_FALL_SPEED` | 600 | Speed when holding down while falling |

### Input System

The player uses a device-aware input system for couch co-op:

- **Solo mode** (`Settings.player_count <= 1`): Uses `Input.is_action_pressed()` / `Input.is_action_just_pressed()` directly
- **Co-op mode**: Each player has a `device` assignment (-1 = keyboard, 0+ = gamepad index). The `_input(event)` handler filters events by device and maintains per-player `_held_actions` and `_just_pressed_actions` dictionaries

**Input buffering:** `jump_buffer`, `dash_buffer`, and `attack_buffer` are set to `BUFFER_TIME` (0.1s) when the action is pressed, then tick down each physics frame. States check these buffers instead of raw input.

**IMPORTANT for touch controls:** `Input.action_press()` does NOT reliably trigger `Input.is_action_just_pressed()` because the physics frame counter can increment between `_input()` and `_physics_process()`. The touch controls bypass this by directly setting `player.jump_buffer` and `player.dash_buffer`.

### FSM (Finite State Machine)

**Brain:** `player/player_state_machine.gd` — Holds a dictionary of child `PlayerState` nodes. Calls `current_state.physics(delta)` each frame. Transitions via `player.transition("StateName")`.

**Base class:** `player/player_state.gd` — Abstract with `enter()`, `exit()`, `physics(delta)` hooks. Has `player` and `state_machine` references.

### States

| State | File | Behavior |
|-------|------|----------|
| **Idle** | `idle.gd` | Gravity, friction, reset air flags, refresh coyote. Crouch on down press. Transitions: !grounded->Fall, input->Run, try_jump, try_dash |
| **Run** | `run.gd` | Gravity, movement, reset air, coyote. Same crouch mechanic. Transitions: !grounded->Fall, !input->Idle, try_jump, try_dash |
| **Jump** | `jump.gd` | Gravity, air movement, variable jump (release to cut short). Clears jump+dash buffers on entry. Down press during rise cuts jump. Transitions: velocity.y>=0->Fall, wall_slide, try_dash |
| **Fall** | `fall.gd` | Gravity, air movement, fast fall (hold down). Transitions: grounded->Run/Idle, coyote jump, wall_slide, try_dash |
| **Dash** | `dash.gd` | Horizontal burst at DASH_SPEED, y=0 each frame. Ghost trail. Rotates triangle 90 degrees. Jump-cancellable. Wall->stop. Timer->Run/Fall. Clears dash buffer on entry. |
| **WallSlide** | `wall_slide.gd` | Slow fall, wall particles, breathing squish animation. Wall jump on jump buffer. Away input->Fall. Grounded->Idle. Lost wall->Fall. |
| **Hurt** | `hurt.gd` | Knockback, invincibility timer, white flash. Timer->Idle/Fall |
| **Dead** | `dead.gd` | Elaborate death animation: glitch rectangles, triangle shards, pixel scatter, color flash sequence (cyan->magenta->cyan), hexagonal shockwave ring. Hides player visual. |

### Visual Juice

All visuals are built from `Polygon2D` (body) and `Line2D` (outline). The player script has extensive squash/stretch methods:

- `squash()` — Land impact: flatten wide, bounce back
- `stretch()` — Jump launch: compress then shoot tall
- `dash_stretch()` — Dash: extreme horizontal stretch
- `crouch_squish()` / `crouch_release()` — Crouch: flatten, spring back on release
- `flash_white()` — Damage flash
- `spawn_particles()` — Triangle/rectangle debris particles
- `spawn_dash_ghost()` — Semi-transparent afterimage
- `death_shatter()` — Alternative death explosion (20 shards)

### Co-op Support

- Up to 4 players with unique colors (Cyan, Magenta, Yellow, Green)
- Each player gets a device assignment from `Settings.player_devices`
- Player 2+ cameras are freed; Player 1's camera is shared
- Collision between players is disabled
- All players tracked for death/alive status

---

## Level System

### Test Level (`levels/test_level.gd` + `test_level.tscn`)

The main (and currently only) gameplay level. Orchestrates all systems:

1. Spawns N players based on `Settings.player_count`
2. Starts the scroll manager with Player 1 as the anchor
3. Creates grid background, stage manager, pause menu, touch controls
4. Connects death signals, stage change signals
5. On all-players-dead: submits score, shows death screen
6. Death screen: jump to restart, back to return to title, tap to restart (mobile)

### Scroll Manager (`levels/scroll_manager.gd`)

The core auto-scroll engine:

- Moves the world left at `scroll_speed` (starts 70, accelerates by 0.86/s, caps at ~281)
- Camera tracks the average Y position of grounded players (smoothed)
- **Speed boost:** Players ahead of camera center get a speed multiplier
- **Death zones:** Players behind the left margin (80px) or below viewport + 60px die
- Tracks `score` (time-based + speed bonus) and `distance` (total scroll)
- Emits `player_died(final_distance)` signal
- Supports multiple players via `set_players()`

### Platform Spawner (`levels/platform_spawner.gd`)

Procedural platform generation:

- Spawns platforms ahead of the camera's right edge
- **Difficulty scaling:** Over distance, platforms get thinner, gaps wider, more hazards
- **Platform types:** Normal (static), Moving (oscillate up/down), Falling (collapse when stepped on), Thin (narrow)
- **Spikes:** Random spike placement on platforms, frequency increases with difficulty
- **6 color palettes** cycling every 3000 units with 500-unit crossfade transitions
- **Chunk system:** Pre-built platform arrangements for variety
- All platforms are geometric primitives (ColorRect bodies, Line2D outlines, Polygon2D spikes)
- RPC support for multiplayer synchronization

### Stage Manager (`levels/stage_manager.gd`)

Visual progression system:

- **10 stages**, each lasting 30 seconds
- Each stage has a unique color palette (teal, crimson, ultraviolet, toxic green, molten amber, ice blue, hot pink, ghost white, acid yellow, deep void)
- Smoothly transitions background, platform, and player colors
- Emits `stage_changed(stage_num, stage_name)` for announcement overlay
- Stage names come from a separate `StageNames` constant

### Grid Background (`levels/grid_background.gd`)

Scrolling circuit-board grid:

- Vertical and horizontal lines at 32px spacing
- Subtle green tint (`Color(0, 0.5, 0.4, 0.06)`)
- Accent lines every N intervals (brighter)
- Follows camera for infinite tiling

---

## UI System

### Title Screen (`ui/title_screen.gd` + `.tscn`)

- Hero triangle with spinning/floating animation
- Title with periodic glitch effect (random character corruption)
- Buttons: Solo, 2P Co-op, Multiplayer (disabled), Audio, Fullscreen, Quit
- High score display with stats
- Staggered entrance animations
- CRT scanline shader overlay (layer 99)

### Score HUD (`ui/score_hud.gd`)

In-game overlay (layer 50):
- Score, distance, landings, player alive status
- Stage countdown timer (pulses when close)
- Death screen: shows final score (gold for new best, red otherwise), combined stats, "tap/press JUMP to restart" text, END button

### Pause Menu (`ui/pause_menu.gd`)

Layer 95, `PROCESS_MODE_ALWAYS`:
- OPTIONS button (opens volume/settings menu)
- RESUME button
- MENU button (return to title)
- ESC / gamepad Start toggles pause
- Controller focus navigation on buttons

### Options Menu (`ui/volume_menu.gd`)

Layer 96, opened from pause menu:
- Master/Music/SFX volume sliders
- TOUCH toggle (force touch controls on non-mobile platforms)
- RESET DATA button (clears all save data, red-tinted, disables after use)
- CLOSE button

### Touch Controls (`ui/touch_controls.gd`)

Layer 60, visible only on mobile or when `Settings.force_touch` is true:

- **Left half:** Dynamic virtual analog stick (hexagonal). Appears where you first touch. Uses `Input.action_press/release` for movement (works with `Input.get_axis()`).
- **Right half:** Tap/swipe zone. Tap = jump, swipe (18px+ drag) = dash. A 70ms commit timer auto-fires jump if holding still.
- **Critical design choice:** Buttons directly set `player.jump_buffer` / `player.dash_buffer` instead of relying on `Input.action_press()` → `Input.is_action_just_pressed()`, because the physics frame counter increments between `_input()` and `_physics_process()`, making `is_action_just_pressed` unreliable for synthetic input.
- `set_players(players)` must be called from test_level to pass player references
- `set_hidden(true)` hides controls on death screen (tap-to-restart still works via test_level's `_input`)
- Mouse fallback for desktop testing (left-click simulates touch index 0)
- All shapes are hexagons (flat-top) matching the game aesthetic

### Styled Button (`ui/styled_button.gd`)

Custom `Button` with the game's digital aesthetic:
- Flat button with custom draw: dark background, teal border, corner accents on hover/focus
- Responds to both `ui_accept` and `jump` actions for gamepad navigation
- Class name: `StyledButton`

### Stage Announcement (`ui/stage_announcement.gd`)

Full-screen overlay (layer 70) for stage transitions:
- Expanding accent lines from center
- Stage number (small) + stage name (large)
- Animated entrance (0.3s), hold (2.0s), fade out (0.4s)
- Self-destructs after animation

---

## Audio System

### Architecture

Three audio buses: Master -> Music, Master -> SFX

- `Audio` singleton manages playback: `play_music(stream)`, `play_sfx(stream)`, `fade_music()`
- `MusicManager` handles playlist shuffling and track advancement
- `PlaylistLoader` loads 25 tracks with metadata (title, artist, album, cover art) at startup
- `SfxGen` synthesizes ALL sound effects at runtime via PCM generation — no audio files for SFX

### Synthesized SFX (`autoload/sfx_gen.gd`)

All SFX are generated programmatically:
- **Jump:** Rising chirp, square wave grit (400->1200 Hz)
- **Dash:** Noise burst with pitch sweep (800->200 Hz)
- **Death:** Descending glitchy buzz with sub-bass (600->80 Hz)
- **Land:** Short thud impact (300->100 Hz)
- **Wall slide:** Continuous scrape buzz (180 Hz)

---

## Shaders

### CRT Scanline (`shaders/scanline.gdshader`)

Full CRT monitor simulation applied to title screen:
- Barrel distortion (CRT curvature)
- Chromatic aberration (RGB channel separation)
- Bloom/glow on bright areas
- Scanlines (alternating dark lines)
- Rolling refresh bar
- Flicker (brightness variation)
- Vignette (corner darkening)

### Glow Outline (`shaders/glow_outline.gdshader`)

Pulsing glow effect on player outlines:
- Configurable intensity (1-5x), pulse speed, minimum brightness
- Applied to all player outline Line2D nodes

---

## Multiplayer (Currently Shelved)

Online multiplayer is built but disabled (button grayed out on title screen). Couch co-op works.

### Architecture

- **Server-authoritative** via `GlobalMP` singleton
- `SteamMultiplayerPeer` with ENet fallback
- Player data: name, color index, score, ready flag
- RPC validation: server checks `get_remote_sender_id()` matches claimed peer ID
- Connection states: connected, disconnected, failed (with 10s timeout)

### Files

| File | Purpose |
|------|---------|
| `global_mp.gd` | State manager, player registry, validated RPCs |
| `steam_init.gd` | Lazy Steam SDK initialization |
| `mp_menu.gd` | Host/Join UI with Steam lobby or IP+port |
| `mp_lobby.gd` | Pre-game lobby with ready system |
| `mp_game.gd` | Networked gameplay: player spawning, scroll sync, platform sync |
| `mp_player_spawner.gd` | MultiplayerSpawner configuration |
| `mp_main.gd` | Multiplayer scene root |

---

## Settings & Save Data

### Settings (`user://settings.dat`)

Stored via `FileAccess.store_var()`:
1. `master_volume` (float, 0-1, default 1.0)
2. `music_volume` (float, 0-1, default 0.8)
3. `sfx_volume` (float, 0-1, default 1.0)
4. `force_touch` (bool, default false)

Runtime-only (not saved):
- `player_count` (1-4, set from title screen)
- `player_devices` (Array[int], -1=keyboard, 0+=gamepad)

### Save Data (`user://highscores.dat`)

Stored via `FileAccess.store_var()`:
1. `high_score` (float)
2. `high_score_distance` (float)
3. `high_score_landings` (int)
4. `total_deaths` (int)

`SaveData.reset_all()` clears the file and resets all values.

---

## Input Map

| Action | Keyboard | Gamepad |
|--------|----------|---------|
| `move_left` | A | D-Pad Left, Left Stick Left |
| `move_right` | D | D-Pad Right, Left Stick Right |
| `move_up` | W | D-Pad Up, Left Stick Up |
| `move_down` | S | D-Pad Down, Left Stick Down |
| `jump` | Space | A (Button 0) |
| `dash` | Left Shift | Right Trigger, B (Button 1), Right Shoulder |
| `attack` | J | X (Button 2) |
| `pause` | Escape | Start (Button 6) |
| `back` | Escape | B (Button 1) |

---

## Physics & Rendering

- **Physics interpolation:** Enabled (smooth motion between physics ticks)
- **Floor settings:** snap length 8px, max angle 50 degrees, constant speed enabled
- **Rendering:** Forward Plus, D3D12 on Windows, nearest-neighbor filtering
- **Canvas textures:** No filtering (pixel-perfect geometric shapes)
- **ASTC/ETC2 compression:** Enabled for mobile

---

## Key Patterns & Gotchas

1. **FSM transitions:** States call `player.transition("StateName")`. Helper methods `_try_jump()`, `_try_dash()` return bool and handle the transition internally.

2. **Input buffering matters:** All discrete actions (jump, dash, attack) go through buffers. Never check `is_action_just_pressed` for these — check the buffer instead.

3. **`Input.action_press()` vs `Input.is_action_just_pressed()`:** These do NOT work reliably together. `action_press()` records the physics frame at call time, but `is_action_just_pressed()` checks against the physics frame during `_physics_process()`, which may have incremented. Touch controls work around this by directly setting player buffers.

4. **Audio:** Always use `Audio.play_sfx(stream)`. Never create your own AudioStreamPlayer. SFX are synthesized at startup by `SfxGen` and stored on the singleton.

5. **All visuals are primitives:** Polygon2D for fills, Line2D for outlines, ColorRect for backgrounds. No texture/sprite assets. This is a deliberate design choice.

6. **Co-op camera:** Player 1's Camera2D is the shared camera. All other players' cameras are freed on spawn. `cam.make_current()` must be called after setup to prevent deferred `queue_free()` from briefly stealing camera focus.

7. **Web export caveats:** No Jolt Physics (no WASM build), no GodotSteam (no WASM), PCK encryption breaks web exports, thread support requires CORS headers.

8. **Multiplayer is shelved:** The button is grayed out on the title screen. All multiplayer code exists and is functional but disabled. Couch co-op (local split) works fine.

---

## Design Philosophy

- **Geometric primitives only** — No sprites, no textures. Everything is shapes.
- **Synthesized audio** — SFX generated via PCM at runtime. Music is the only pre-made audio.
- **Maximalist juice** — Every action has squash/stretch, particles, screen effects. Death animations are elaborate multi-layer affairs.
- **Progressive difficulty** — Platform generation, scroll speed, and visual palette all evolve over time.
- **Digital aesthetic** — CRT shaders, glitch effects, hexagonal UI, cyan/teal color scheme.
