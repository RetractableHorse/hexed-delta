# Hexed Delta — Multiplayer Brainstorm

*Based on actual Mira multiplayer code at `project-mira/multiplayer/`*

## Concept
4-player shared-screen infinite runner. All players run the same auto-scrolling gauntlet simultaneously.

## Two Modes Worth Considering

### Mode A: Race (Competitive)
- 4 triangles, each a different color (cyan, magenta, yellow, green)
- Same auto-scrolling screen, same platforms
- If you fall off or hit the death wall, you're OUT
- Last player alive wins the round
- Score = survival time, bonus for being furthest right
- The speed boost zone (right 25%) benefits whoever's ahead
- Power-ups TBD — speed burst is risky (can make platforming feel bad), 
shield has no clear purpose yet (spikes?), platform bomb is OP. 
Need to think about what power-ups actually fit an infinite runner where
 the challenge is the terrain, not other players directly

### Mode B: Relay (Cooperative)
- 4 players share one life pool (e.g., 4 lives total)
- When you die, you respawn after 3 seconds if lives remain
- Shared score — everyone contributes
- If all lives are gone, game over for everyone

## What Already Exists in Mira (Can Reuse)

### Network.gd (`project-mira/multiplayer/autoloads/Network.gd`) — 790 lines
Full networking autoload, production-ready:
- **Steam P2P** via SteamMultiplayerPeer (primary) + **ENet fallback** for LAN
- Lobby creation (friends-only Steam lobby or ENet server)
- Player registration with display names
- Ready-up system
- Vote kick (host-authoritative, unanimous consensus)
- Chat system
- Version handshake authentication
- Dedicated server support (`--server --headless`)
- Late join handling
- Gamemode selection + team assignment
- State machine: OFFLINE → LOBBY → CONNECTING → CONNECTED → IN_MATCH

**Can be copied almost directly.** Only changes needed:
- `MAX_PLAYERS` from 32 to 4
- Remove team assignment (no teams in this game)
- Change lobby metadata from "project_mira_versus" to "hexed_landscape"

### MultiplayerPlayer.gd (`project-mira/multiplayer/sync/MultiplayerPlayer.gd`)
Networked player wrapper pattern:
- **Local player**: instances the real player scene with full input
- **Remote player**: lightweight representation + interpolation from synced state
- Node name = peer_id as string (for `set_multiplayer_authority`)
- Sync at 20 Hz with snapshot interpolation for remote players
- Synced vars: position, velocity, state_name, facing, is_dead, visual state

**Adaptation for Hexed Delta:** Much simpler — we only need:
```
sync_position: Vector2
sync_velocity: Vector2
sync_state_name: String
sync_facing: float
sync_is_dead: bool
sync_visual_scale: Vector2  (for squash/stretch juice)
sync_visual_rotation: float (for dash rotation)
```

That's 7 properties vs Mira's 19. Way less bandwidth.

### PlayerStateSync.gd (`project-mira/multiplayer/sync/PlayerStateSync.gd`)
MultiplayerSynchronizer configuration:
- Programmatically builds a `SceneReplicationConfig`
- Position/velocity: `REPLICATION_MODE_ALWAYS` (every tick)
- Everything else: `REPLICATION_MODE_ON_CHANGE` (only when changed)
- 20 Hz replication interval

**Can reuse this pattern directly.**

### Authority Model (from Mira)
- `multiplayer/authority/HostDamage.gd` — host validates all damage
- `multiplayer/authority/HostGameState.gd` — host owns match state
- `multiplayer/authority/HostGems.gd` — host owns score/pickup state

**For Hexed Delta:**
- Host owns: scroll position, platform seed, score, death confirmation
- Clients own: their own movement (synced to others)
- Client request → Host validate → Host broadcast (same as Mira)

## Key Insight: Deterministic Platforms

The platform spawner uses `RandomNumberGenerator` with a seed. If all clients use the SAME seed, they generate the SAME platforms without syncing individual platform data. Only the seed needs to be sent once at match start.

**This is huge** — zero bandwidth for level geometry.

**Caveat:** The current spawner checks player position for spike placement (`_check_player_overlap`). This is non-deterministic across clients. Fix: remove player-position checks from spawn logic, OR only run spawner on host and sync platform positions (more bandwidth but simpler).

**Recommended approach:** Host generates platforms, broadcasts only position + width + type for each platform as it spawns. ~20 bytes per platform, spawned maybe once per second = negligible bandwidth.

## Implementation Plan

### Phase 1: Local Multiplayer First (Recommended Start)
Before touching networking, get 4 players on one screen:
1. Spawn 4 Player instances with different colors
2. Single shared camera that frames all living players (zoom out as they spread)
3. Shared ScrollManager
4. Input split: Player 1 = keyboard (WASD + Space + Shift), Players 2-4 = gamepads
5. Shared HUD showing all player statuses

This validates the fun before adding network complexity. Most gameplay code stays the same.

### Phase 2: Network Layer
1. Copy `Network.gd` from Mira, adapt constants
2. Create `MultiplayerRunner.gd` — wrapper node per player (like Mira's MultiplayerPlayer):
   - Local: instances real Player scene, captures input
   - Remote: lightweight triangle + position interpolation
3. Add `MultiplayerSynchronizer` with the 7 sync properties
4. Host runs ScrollManager (broadcasts scroll_x each frame)
5. Host runs PlatformSpawner (RPCs new platform data to clients)
6. Death: client calls `rpc("request_death")`, host confirms

### Phase 3: Lobby
1. Copy lobby UI structure from Mira (`multiplayer/lobby/`)
2. Title screen gets "Host" / "Join" / "Local" buttons
3. Ready-up, color selection
4. Steam invite flow (already built in Network.gd)

### File Structure
```
multiplayer/
  network.gd              — copied from Mira, adapted
  multiplayer_runner.gd   — per-player network wrapper
  runner_state_sync.gd    — MultiplayerSynchronizer config
  match_manager.gd        — game state, rounds, scoring
  lobby_ui.gd             — lobby screen
```

## What Needs to Change in Existing Code

| File | Change |
|------|--------|
| `player/player.gd` | Add `player_color` export. Make input conditional on `is_multiplayer_authority()` |
| `player/player.tscn` | Add MultiplayerSynchronizer node |
| `levels/scroll_manager.gd` | Host-only scroll advance. Broadcast scroll_x via sync property |
| `levels/platform_spawner.gd` | Host generates, RPCs platform data to clients. Remove player-position checks from spawn |
| `ui/score_hud.gd` | Show all player scores/alive status |
| `levels/death_zone.gd` | Only host confirms kills |
| Camera | New shared mode: frame all players, zoom out as they spread |

## Player Colors
```
Player 1: Cyan    (#00E6CC) — current default
Player 2: Magenta (#E600CC)
Player 3: Yellow  (#E6CC00)
Player 4: Green   (#00E666)
```

## Bandwidth Estimate
- 4 players × 7 sync vars × 20 Hz ≈ 3 KB/s
- Scroll position: 8 bytes × 60 Hz ≈ 0.5 KB/s
- Platform spawns: ~20 bytes × ~1/sec ≈ negligible
- **Total: ~3.5 KB/s** — trivial for any connection

## Risks & Gotchas
1. **Platform desync** if using deterministic seeding: any player-position-dependent logic in spawner breaks it. Safer to have host broadcast platform data.
2. **Physics desync**: CharacterBody2D physics diverge slightly between clients. Positions are synced so it self-corrects, but visual hiccups can occur.
3. **Death timing**: Client might see death before host confirms. Solution: client shows death immediately, host can override (unlikely to matter in practice).
4. **Scroll position drift**: All clients MUST use the host's scroll position. Clients should not calculate their own.
5. **Steam controller input**: Mira's Network.gd already calls `Steam.inputShutdown()` to prevent Steam from stealing gamepad input — this is important.

## Recommendation
**Start with local multiplayer (Phase 1).** It's one session of work, validates the fun immediately, and 90% of the gameplay code stays the same. The Mira multiplayer codebase is comprehensive and production-ready — Phase 2 is mostly wiring it up, not building from scratch.
