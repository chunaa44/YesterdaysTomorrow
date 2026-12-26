# Project state

[Play instructions and puzzle walkthrough](../README.md) · [Network protocol](NETWORK_PROTOCOL.md) · [Render migration](RENDER_MIGRATION.md)

## Current game

Two players explore the same room in different periods. The Adult (Том хүн) sees the present and the Child (Хүүхэд) sees a memory. Each collects a wooden X and O. Once both players have inserted both pieces, they can collect their keys and open their doors.

| Puzzle | What changes |
|---|---|
| Constellation and poster | The constellation reveals the Child’s board. Restoring the poster reveals the clock and desk book. |
| Clock and window | Night reveals the window puzzle. The same symbols give the laptop and drawer combinations in different orders. |
| Plant | Both players control growth. A bloom awards the Adult’s O. |
| Bookshelf | After returning three books, players alternate clues for six rounds to earn the Child’s O. |
| Recording | The Child installs two keys and combines both recordings to earn the Child’s X. |
| Chest | Four scraps from the poster, clock, bookshelf and flower give the combination for the Adult’s X. |

## Code layout

```
game/
  main.tscn, main.gd     The whole game screen. Menu, story text, wall switching, all clicks
  core/
    progress.gd          All puzzle state and puzzle rules in one object
    net.gd               Autoload "Net": syncs the state through the server
  ui/
    lobby.gd             Create or join a room (built in code, added by main.gd)
    menu.tscn            Local play and pause menu
    inspect.gd           Pop-up pages (clock, computer, music box, drawers)
    feedback.gd          Short message above what you clicked
    arrow.gd             Left and right wall arrows
    theme.tres           Shared look
  rooms/
    adult.tscn, child.tscn   Each room has four walls: bedroom, study, library, exit
    adult/, child/           The wall scenes
  puzzles/               Pop-up page scenes
  assets/                Textures and other art, by area
server/                  Room server (see docs/NETWORK_PROTOCOL.md)
docs/                    Notes
```

How it fits together:

- Buttons that can be clicked are in the group `interact` and carry an `intent` meta string. `main.gd` handles them in `_click()`.
- `progress.apply(adult, action, index)` is the one place where puzzle rules run. It returns a Mongolian failure message, or an empty string when the action worked.
- `main.gd` redraws everything from the state in `_refresh()`, and `_refresh()` also sends the changes to the partner.
- To add shared state, add a `var` to `progress.gd` (see docs/NETWORK_PROTOCOL.md).

## Who works on what

| | Files |
|---|---|
| D2 | `server/`, `game/core/net.gd`, `game/ui/lobby.gd`, `docs/NETWORK_PROTOCOL.md`, bookshelf and final box puzzles |
| D1 | Art and `game/assets/`, the room and wall scenes, the story text, poster, clock and music puzzles |
| Both, tell the other first | `game/main.gd`, `game/core/progress.gd`, `game/project.godot`, `game/main.tscn` |

Godot rewrites a lot of `main.tscn` whenever it is saved (it adds UIDs and reorders lines), so pull before editing it and merge soon after.

## Conventions

- Code, comments and docs are in English. Gameplay text is in Mongolian.
- Only the project and repo name `YesterdaysTomorrow` is written with a capital first letter. Files, folders and assets start with a lowercase letter, with underscores between words. Existing scenes use capitalised node names, so keep doing that there.
- Keep the code plain and simple. No clever shortcuts, no extra layers.
- Do not restructure existing files. Add new files where you can, so we do not edit the same file at the same time.
- Everything must work in a browser export, so no threads, no UDP or ENet, no local files.

## Git workflow

1. Switch to `main`, Fetch origin, Pull origin.
2. New branch, named by owner and task, for example `d2/lobby`.
3. Commit in small steps with a short message.
4. Publish branch, Create Pull Request, Merge (no approval needed between the two of us), delete the branch.
5. Back on `main`, Fetch origin, Pull origin before starting the next branch.

If a branch falls behind, use Branch, Update from main. If Desktop shows a conflict, stop and ask before choosing.

## Multiplayer release status

- The Singapore relay (`wss://yesterdaystomorrow-sg.onrender.com`) accepted two test clients and exchanged patches in both directions with direct turns enabled. The default relay address is the `SERVER_URL` constant in [net.gd](../game/core/net.gd). The browser build must be exported again after changing it.
- Two local Godot clients tested simultaneous plant taps, reset, bloom, six bookshelf turns and reconnect with 120 ms of added delay per received patch. The direct protocol used six turn patches. The legacy handshake used eighteen.
- These results cover the local relay. Verify the deployed build in two browsers on the players’ usual networks before retiring Oregon. Room state cannot move between services.
