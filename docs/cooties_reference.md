# Cooties Multiplayer Reference Notes

Cloned to `ref/cooties/`. Based on Bear (bearlikelion)'s tutorial.

## Architecture Summary

### Autoloads
- **Global.gd** — Players dict, peer connect/disconnect signals, player data sync RPCs, scene changing via signal
- **SteamInit.gd** — Steam init (App ID 480), run_callbacks in _process, holds lobby_id and peer

### Scene Structure
- **Main.tscn** — Root scene. Has a `Level` node that gets swapped via `Global.change_level()` signal
- **MainMenu** → **Lobby** → **Game** (level swap flow)
- **MultiplayerSpawner** is in the Game scene, spawn_path points to `Players` node

### Connection Flow
1. Host presses Host → creates ENet server or Steam lobby
2. `multiplayer.multiplayer_peer = peer`
3. `Global.add_local_player()` — adds host to players dict
4. Client joins → `_on_connected_to_server` → sends player data to host via RPC
5. Host receives → stores → syncs all players back to client via `_sync_players_to_peer.rpc_id()`
6. Client receives sync → emits `players_synced` → changes to lobby scene

### Player Spawning
- **MultiplayerSpawner** node with `spawn_function = spawn_player`
- Server loops `Global.players.keys()` and calls `spawn(peer_id)` for each
- `spawn_player(peer_id)` → instantiate player scene → `set_multiplayer_authority(peer_id)` → `player.name = str(peer_id)`
- MultiplayerSpawner automatically replicates spawned nodes to all clients

### Player Sync
- **MultiplayerSynchronizer** on each player scene
- Syncs: position, animation, name, sprite flip_h
- Replication mode: On Change, during physics tick
- Non-authority players use `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON`

### Key Patterns
- Node names = peer_id as string (for authority and lookup)
- `is_multiplayer_authority()` gates input in _physics_process
- Server-only game logic (infection, scoring, round management)
- RPCs: `@rpc("any_peer", "call_remote", "reliable")` for client→server, `@rpc("authority", "call_local", "reliable")` for server→all
