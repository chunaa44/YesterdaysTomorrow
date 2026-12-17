# Project state

Last updated: 2026-12-17

Read this before changing anything. It is meant for both developers and anyone helping them (including AI assistants).

## The game

Two players, one shared set of puzzles, two versions of the same room.

- Player 1 is the **Adult** (`role = adult`, shown in the lobby as "Том хүн"): a man alone in a dark, cluttered room.
- Player 2 is the **Child** (`role = child`, "Хүүхэд"), the same room as his childhood memory: warm and bright, but with parts blurred or forgotten. Also called "the Memory" in the design notes.

Changing something in one room changes the matching thing in the other. The long-term goal is to open the door and let the light in. The tone is gentle and hopeful, with no explicit depiction of depression. All text in the game is Mongolian.

The story is flexible and serves the puzzles. If a better puzzle needs a story change, change the story.

## Agreed puzzles

| # | Puzzle | What happens |
|---|---|---|
| 1 | Picture | The Memory sees the whole picture. The Adult assembles a 3x3 picture. When it is done, the blurred puzzle items in the Memory room become clear |
| 2 | Shadow | The Memory moves a toy to place a shadow left and right. The Adult turns the lamp on, which makes the shadow appear, and adjusts it up and down. Solved when both directions are right |
| 3 | Round clock and window | The clock hands can be turned. The Memory sets the time it heard from the Adult. The right time reveals secret marks on the window |
| 4 | Music box | Two buttons play two different notes and the order pressed is checked. When the sequence heard from the Adult is played correctly, the box opens |
| 5 | Bookshelf | The Memory side shows the selected book moving. When a book moves on the Adult side, the Memory answers by pressing the matching book. Both sides use the same book numbers and turn order |
| 6 | Final box | The Memory puts two figures into the box and gets it ready. When both players do their open action, both boxes open together and the ending starts |

None of these is built as described yet. Every puzzle should be a few shared state variables so it works with simple syncing. Each one should use a different kind of teamwork, and neither player should be idle.

## What the code does today

`main` still contains an older puzzle chain: set the wall clock to night, read the star pattern in the window as a PIN, enter it on the computer, play a four-note melody on the music box (needs the reed from the Child), raise and answer the books on the shelf, find the torch and its battery, read the hidden note, lift the false bottom, take the key and open the door. Three of those pieces (clock, music, bookshelf) are close to puzzles 3, 4 and 5 above, but the rules differ. Picture, shadow and final box do not exist.

Whether the old chain is rebuilt into the six above on the current structure is still to be agreed (see Open decisions).

## Code layout

```
game/
  main.tscn, main.gd     The whole game screen. Menu, story text, wall switching, all clicks
  core/
    progress.gd          All puzzle state and puzzle rules in one object
    net.gd               Autoload "Net": syncs the state through the server
  ui/
    lobby.gd             Create or join a room (built in code, added by main.gd)
    menu.tscn            The old menu, still used for offline play
    inspect.gd           Pop-up pages (clock, computer, music box, drawers)
    feedback.gd          Short message above what you clicked
    arrow.gd             Left and right wall arrows
    theme.tres           Shared look
  rooms/
    adult.tscn, child.tscn   Each room has four walls: bedroom, study, library, exit
    adult/, child/           The wall scenes
  puzzles/               Pop-up page scenes
  assets/                SVG pictures, by area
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
| D2 | `server/`, `game/core/net.gd`, `game/ui/lobby.gd`, `docs/NETWORK_PROTOCOL.md`, the shadow, bookshelf and final box puzzles |
| D1 | Art and `game/assets/`, the room and wall scenes, the story text, the picture, clock and music puzzles |
| Both, tell the other first | `game/main.gd`, `game/core/progress.gd`, `game/project.godot`, `game/main.tscn` |

Godot rewrites a lot of `main.tscn` whenever it is saved (it adds UIDs and reorders lines), so pull before editing it and merge soon after.

## Conventions

- Code, comments and docs are in English. Everything the player reads is in Mongolian.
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

## Status

Done:
- Room server on Render and the sync layer. Tested with simulated clients, including a late join, a reconnect, a wrong code and a taken role.
- Lobby with role pick, room code, waiting for the partner and reconnecting.

Not done:
- A full test through Render with two real browsers.
- Web export and the itch.io upload.
- The six agreed puzzles.
- `docs/GAME_DESIGN.md` and `docs/ASSET_LIST.md` from the original plan.

## Open decisions

- Rebuild the old chain into the six agreed puzzles on the current structure, or something else? Who edits `progress.gd` while that happens?
- The final box replaces the key and door at the end. How the ending screen should look is not decided.
- Pixel art or the current SVG look for the final version.