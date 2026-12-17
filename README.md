# YesterdaysTomorrow

A two-player cooperative point-and-click puzzle game that runs in the browser. Made with Godot 4.7.

One player is an adult alone in a dark room. The other player is the same room as a childhood memory: bright, but with parts blurred or forgotten.

All text in the game is in Mongolian.

## Folders

| Folder | Contents |
|---|---|
| `game/` | The Godot project. Open `game/project.godot`. |
| `server/` | The room server. A small headless Godot project that runs in Docker on Render. |
| `docs/` | Project notes. |

Read these before changing anything:

- [docs/PROJECT_STATE.md](docs/PROJECT_STATE.md) - who works on what, current status, decisions
- [docs/NETWORK_PROTOCOL.md](docs/NETWORK_PROTOCOL.md) - how the two players are kept in sync

## Running the game

You need Godot 4.7.

### Alone, without a server

1. Open `game/` in Godot and press F5.
2. In the lobby click "Дотооддоо турших".
3. Pick player 1 (adult) or 2 (child) and click "Тоглох". Esc opens the menu again to switch player.

### Two players on one computer

1. Open `server/` as a project in Godot and press F5. The Output panel should say `Server listening on port 9080`.
2. In `game/core/net.gd` set `SERVER_URL` to `"ws://127.0.0.1:9080"`. Do not commit this change.
3. In the game project open Debug, Customize Run Instances, and turn on Enable Multiple Instances with 2 instances. Press F5.
4. In window 1 pick a role and click "Өрөө үүсгэх". Note the code.
5. In window 2 pick the other role, type the code and click "Нэгдэх".

### Two players over the internet

The server runs on Render and `SERVER_URL` in `game/core/net.gd` points to it. The first connection after a quiet period can take up to a minute while Render wakes the server up.

## The server

`server/` is a Godot project with no graphics. `server/Dockerfile` downloads the Godot 4.7 binary and runs it headless.

To deploy: create a Web Service on Render from this repo, runtime Docker, root directory `server`, free instance. Render sets the `PORT` variable and the server reads it.

## Working on it

Each task gets its own branch, then a pull request into `main`. See `docs/PROJECT_STATE.md` for the details and for which files need a heads-up before editing.


## Puzzle walkthrough and implementation plan

> Developer-only section — contains solutions and spoilers. Updated against the `shine` branch on 2026-12-17. The intended design below is not a claim that all puzzles are already implemented. The existing project notes describe earlier variants (including a shadow puzzle); this section records the newer design agreed in the game-design discussion.

### Goal and progress

Both players explore their own version of the same four-wall room. Each player needs their own wooden **X** and **O**, places them in the corresponding sockets of a box inside the exit-wall cabinet, retrieves their own key, and opens their own door. Finish the game when both doors are opened.

The photo restores missing memories. Clock/computer and plant can be investigated independently. Music requires the computer, while finding the missing books can begin immediately. Do not show a permanent quest list or direct solution text to players; use visible missing pieces, item feedback, and environmental changes.

### Target walkthrough (new design)

#### P01 — Photo / memory restoration

1. Child inspects the complete childhood picture and describes its contents and positions to Adult.
2. Adult searches the room for the picture pieces (four collectible pieces proposed).
3. Adult opens the picture frame and reconstructs the full image using Child's description.
4. Once the picture is correct, selected blurred objects and clues on Child's side become clear. Keep the reference picture and starting puzzle items accessible before restoration; do not create a circular dependency.
5. Indicate success visually by restoring the image and unblurring Child's affected objects. No X/O reward directly from the photo.

#### P02 — Digital clock, window and computer (Adult X)

1. Adult searches for the square battery and inserts it into the blank digital alarm clock on the bedside cabinet.
2. The alarm clock displays **9:30**; Adult tells Child the time.
3. Child inspects the wall clock and moves its hour and minute hands to 9:30. Correct setting changes Child's room to night.
4. Child inspects the window and reads the four symbols in their displayed order. Child communicates them to Adult.
5. Adult finds the symbol-to-number chart in the room and translates each symbol to its matching digit. Do not use binary in this revised design.
6. Adult enters the resulting four-digit password into the computer.
7. On success the computer reveals the code for the locked drawer and makes the music recording available.
8. Adult uses the drawer code and collects the wooden X.

The exact symbols, chart digits, drawer code and hiding place for the battery must match the final art and scripts. They are not yet fixed by the discussion. Incorrect entries must not consume items or permanently lock the puzzle.

#### P03 — Plant / hidden growth rule (Adult O)

1. Adult finds the watering can and waters the plant. The matching plant in Child's room becomes active too.
2. Adult sees a clue for target leaf count; Child sees a clue for target height. Both observe plant changes and communicate.
3. Either player may press their plant at any time; turns are not enforced. The hidden rule for Adult's action is +2 leaves and -1 height; for Child's action it is -1 leaf and +2 height.
4. Start with 2 leaves and height 2 (discrete levels). Both values must remain in the range 1–6. Reject an action if it would exceed the range; provide visible feedback and a reset option.
5. Target: 5 leaves and height 5. The players infer the rule through experimentation rather than being shown a formula.
6. Example valid solution (not displayed to players): Adult, Child, Child, Adult, Adult, Child. The states are (2,2) → (4,1) → (3,3) → (2,5) → (4,4) → (6,3) → (5,5).
7. The flower blooms and reveals Adult's wooden O.

This replaces the older shadow/lamp puzzle. Synchronize the accepted plant actions and the two values; simultaneous actions must not silently overwrite one another.

#### P04 — Missing books (Child O)

1. Child inspects the bookshelf and notices two empty book slots.
2. Search the room for the two missing books. In the current prototype one is in the case and the other in the lower desk drawer; use those locations unless the art layout changes.
3. Take each book into inventory and place or drag it into its matching empty slot. Wrong slots should reject the book without consuming it.
4. Once both missing books are placed, reveal the wooden O in the shelf and let Child collect it.

The latest simplified reward design is two missing books → O. The earlier cross-room book-press/turn-order challenge is not required in this version; if retained later it must be documented as an additional mechanic and playtested.

#### P05 — Two-note music toy (Child X)

1. Child inspects the music toy and finds one missing button/key.
2. Child finds the missing piece (the existing prototype hides its reed under the pillow; the final button location can follow the room art). Insert it to enable both buttons.
3. After unlocking the computer in P02, Adult plays the recording consisting of two distinguishable pitches, high and low.
4. Adult communicates the order of those sounds to Child. Allow replay without penalty.
5. Child presses the two music buttons in the correct sequence. On a wrong input, reset the sequence rather than removing the button.
6. The music compartment opens and Child collects the wooden X.

No cassette player is required: the computer supplies the sound. The exact sequence and audio assets remain to be selected. The current code still uses four notes, so the two-note design requires a change.

#### P06 — Final boxes and doors

1. Adult collects X from the locked drawer and O from the plant. Child collects X from the music toy and O from the bookshelf.
2. Each player opens their exit-wall cabinet to inspect their own box.
3. Place X and O into the corresponding empty sockets. Both figures must be present before that player's box can open.
4. Collect each box's key and use it on that player's door.
5. If one player finishes first, wait for the other. End only after both doors are open.
6. Show Adult's room becoming warmer and the recovered childhood dream or memory. The ending conveys reconnection and hope, not an instant cure for a mental illness.

### Target dependency map

```mermaid
flowchart TD
  Start([Explore both rooms]) --> Photo[Photo pieces + Child reference]
  Start --> Battery[Adult finds battery]
  Start --> Water[Adult finds watering can]
  Start --> Books[Child finds two books]
  Start --> Button[Child finds music button]
  Photo --> Memory[Restore selected Child clues]
  Battery --> Clock[Adult clock to Child clock]
  Clock --> Window[Child window symbols]
  Window --> PC[Adult symbol chart + computer PIN]
  PC --> Drawer[Drawer code and Adult X]
  PC --> Audio[Adult plays recording]
  Audio --> Music[Child plays sequence]
  Button --> Music
  Music --> CX[Child X]
  Water --> Plant[Cooperative plant rule]
  Plant --> AO[Adult O]
  Books --> CO[Child O]
  Drawer --> AB[Adult X and O box]
  AO --> AB
  CX --> CB[Child X and O box]
  CO --> CB
  AB --> AK[Adult key and door]
  CB --> CK[Child key and door]
  AK --> End([Both doors open])
  CK --> End
```

Memory restoration can reveal a selected clue or item, but it must not hide everything needed to start the other branches.

### Room objects and inventory required by the target design

| Adult | Child |
|---|---|
| Exit cabinet, mirror, X/O box, door | Exit cabinet, mirror, X/O box, door |
| Bed, bedside cabinet, blank digital clock | Bed, window, adjustable round clock |
| Picture frame and picture pieces, desk drawers | Complete reference picture, dream board |
| Computer, symbol-to-number chart, coded drawer | Window symbols, two-button music toy |
| Plant and leaf-count clue | Plant and height clue |
| Battery, watering can, picture pieces, X, O, key | Missing books ×2, missing music button, X, O, key |

### Existing `shine` prototype — actual solution from code

The following is a code-derived solution for the older chain still present in `game/core/progress.gd`, `game/main.gd` and `game/ui/inspect.gd`. It is included to help developers distinguish the current implementation from the target plan; it was not verified by a full live playthrough.

1. Child reads the diary clue: lights go out at 09:30. The old clock is controlled by Adult, who sets the hour to 9 and the minute hand to 30.
2. Adult can now inspect the window and enter the four-digit PIN **5219** on the computer. The window displays a four-column star encoding for each digit in the old implementation.
3. Child moves the pillow and collects the reed. Adult reads the computer's four-color melody and communicates **green, red, blue, yellow**. Child presses those notes in order. Wrong notes reset progress.
4. Child collects the missing books from the case (index 2) and lower desk drawer (index 5), and places both in their matching shelf slots. This and the solved melody enable the old bookshelf link.
5. Adult reads the board/diary's book order: **yellow, blue, red, green**. For each Adult book, Child raises the corresponding linked book, then Adult presses the raised book. With zero-based indices, the Adult order is [1, 3, 0, 2]; the matching Child indices modulo four are [3, 2, 1, 0].
6. Completing the four book locks reveals Adult's torch. Adult finds the battery in the drawer and activates the torch.
7. Child reads the hidden note once the light is active. It identifies the false bottom of the exit drawer. Adult lifts that bottom, takes the key, and opens the Adult door.

The inspected `shine` code does not yet implement the new digital-clock battery rule, two-note music reward, plant logic, photo assembly, or separate final X/O boxes. The existing README startup and deployment instructions above are retained as written; the inspected `main.gd` does not currently wire the lobby/network state into its game loop, so do not assume this branch has verified online co-op. Test those instructions after integrating the shared network work.

### Developer handoff

- D1: room and asset scenes; photo, clock/computer and music; story and ending.
- D2: plant, bookshelf, final boxes/doors and shared networking.
- Coordinate changes to `game/main.gd`, `game/core/progress.gd`, `game/main.tscn`, and `game/project.godot` before editing (per PROJECT_STATE).
- Keep the existing Godot project structure. Do not replace the server or network architecture merely to implement the new puzzle design.
- Existing network protocol is last-write-wins state synchronization. Test simultaneous plant presses specifically and avoid a shared-key lost update.
- Test each puzzle alone, then two real clients together, including invalid input, resetting, reconnecting, both inventory rewards, and both doors open.


