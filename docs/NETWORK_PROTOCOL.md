# Network protocol

How the two players stay in sync. Code: `game/core/net.gd` (client), `server/server.gd` (server).

## The idea

All shared game state lives in the variables of `game/core/progress.gd`. After something changes, the client sends only the values that changed. The server merges them into the room's saved state and forwards them to the partner. When a player joins, the server sends the whole saved state.

Both clients run the puzzle rules in `progress.gd`. For protocol 2 rooms the relay also filters plant and shelf fields by role and checks the sequence of book turns.

Transport is WebSocket (`wss://` in production, because Render adds TLS). Every message is a JSON object with a `type`.

## Messages from the client

| Message | Meaning |
|---|---|
| `{"type":"create"}` | Make a new room |
| `{"type":"join","code":"ABCD","role":"adult","protocol":2}` | Join a room. `role` is `adult` or `child` |
| `{"type":"patch","state":{"hour":2}}` | These keys changed |
| `{"type":"ping"}` | Keeps the connection alive, sent every 20 seconds |

## Messages from the server

| Message | Meaning |
|---|---|
| `{"type":"created","code":"ABCD"}` | Room made. The code is 4 letters, never I or O |
| `{"type":"joined","state":{...},"partner_here":false,"direct":true}` | Join worked. `state` is everything saved so far |
| `{"type":"partner","here":true}` | The partner arrived (`true`) or left (`false`) |
| `{"type":"patch","state":{...}}` | The partner changed these keys |
| `{"type":"error","reason":"no_room"}` | Other reasons include `role_taken`, `bad_role` and `version_mismatch` |

## Latency-sensitive puzzles

The first join selects the room protocol. Both players should load the same build. A mismatched join returns `version_mismatch`. Older servers omit `direct`, so the new client falls back to the offer, acknowledgment and activation handshake.

- **Bookshelf** — With `direct: true`, the Child sends the shuffled order and active round 0 when placing the final book. A correct click activates the next clue locally and sends one `book_turn` patch. The relay checks the player, next round and index. A reconnect restores the saved round.
- **Plant** — The Child sends cumulative tap and reset counters and immediately previews pending growth. The Adult resolves taps against the current plant and returns confirmed counts with `applied_plant_taps`. The Child replays only pending taps over the confirmed counts. Rewards require a confirmed bloom.

## Typical flow

1. Player A connects, sends `create`, gets `created`, then sends `join` with the code and a role.
2. The server answers `joined` with `partner_here: false`. A waits in the lobby.
3. Player B connects and sends `join` with the same code and the other role. B gets `joined` with `partner_here: true` and A gets `partner`.
4. Both lobbies start the game. Only changes to shared state produce a `patch`.
5. If a connection drops, the client reconnects and sends `join` again. Recovery requires the same relay process and a room that still exists.

## Client API (`Net`, autoload)

| Name | Use |
|---|---|
| `connect_to_server()` | Open the connection. Messages sent before it opens are queued |
| `create_room()`, `join_room(code, role)` | Send the messages above |
| `push(progress)` | Compare the state with what the server has and send what changed |
| `apply(progress, changes)` | Write received values into the state |
| signals `room_created`, `joined`, `partner_changed`, `state_received`, `failed`, `connection_lost` | One for each server message, plus lost connection |

`main.gd` calls `Net.push(progress)` during `_refresh()` after resolving shared puzzle state and before rendering the room and listens to `Net.state_received` in `_remote()`.

## Rules for adding puzzle state

1. Add a `var` with a default value to `progress.gd`. It is synced automatically. Use `int`, `bool`, `String` or `float`. For collections, account for JSON numbers arriving as floats. Copy mutable values when comparing snapshots and handle typed arrays in `apply()`.
2. Change it through `progress.apply(...)` and then call `_refresh()`. Syncing happens inside `_refresh()`, so a change without a `_refresh()` call is not sent.
3. `const` values are never synced.
4. State that only one player needs (the wall you are looking at, whether the pillow is open) stays in `main.gd`. If both players must see it, move it into `Progress`.
5. What the partner sees is drawn by `_refresh()` from the state. Anything that only happens on click, like a tween that opens the door, will not show up for the partner. Drive it from the state instead.

## Server notes

- Rooms live in memory. A room is deleted when both seats are empty. A server restart loses every room.
- A room has one `adult` seat and one `child` seat. A returning player takes their seat back. If the server has not noticed the old connection closing yet, the rejoin gets `role_taken` and the game tries again after 3 seconds.
- The Render free tier sleeps when idle. The first connection can take longer while the service wakes. The lobby retries every 2 seconds, up to 40 times.
- The port comes from the `PORT` environment variable and defaults to 9080.
- There is no login. Anyone with the 4-letter code can take a free seat.

## Known limits

- For keys without role or sequence checks, the latest write wins. Keep simultaneous interactions explicit.
- Switching roles and starting a new game from the pause menu are offline features.
- One room lives in one process. A replacement service cannot recover another service’s rooms. Follow the [migration guide](RENDER_MIGRATION.md) to test a new host before switching players.
