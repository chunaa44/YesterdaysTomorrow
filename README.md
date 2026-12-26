# YesterdaysTomorrow

A two-player cooperative point-and-click puzzle game built with Godot 4.7 for the browser. The Adult explores a dim room in the present. The Child explores a childhood memory of the same room. Each player sees clues the other needs.

Talk to each other as you explore. Each player needs a wooden X and O to unlock the boxes in the exit cabinets. The game ends when both doors are open. The game is in Mongolian.

## Getting started

Open [game/project.godot](game/project.godot) in Godot 4.7 and press **F5**. Both players should run the same version of the game.

### Play together online

1. Choose **Том хүн** (Adult) or **Хүүхэд** (Child). A gold arrow marks your selection.
2. One player clicks **Өрөө үүсгэх** and shares the four-character room code.
3. The other player selects the opposite role, enters the code in the four blank spaces and clicks **Нэгдэх** or presses **Enter**.

The online lobby connects to the Singapore Render relay (`wss://yesterdaystomorrow-sg.onrender.com`) configured in [game/core/net.gd](game/core/net.gd). The first connection may take longer after a period of inactivity.

### Test both roles alone

1. Click **Дотооддоо турших**, choose a player and click **Тоглох**.
2. Press **Esc**, choose the other player and click **Үргэлжлүүлэх** to continue with the same progress.
3. Use **Шинээр эхлэх** only when you want to reset the game.

Use the side arrows or left and right arrow keys to turn around. Click objects to inspect them. Use the down arrow to close a close-up.

When the Child clicks a blurry object, **Санахгүй байна…** (“I can’t remember…”) appears. Solve other puzzles with your partner and come back when the object comes into focus.

On the chest lock, click above or below a digit to turn the wheel, or type the code with the number keys. **Backspace** clears the previous digit.

### Test two clients on one computer

1. Open [server/project.godot](server/project.godot) separately and press **F5**. Check that port 9080 starts with error code 0.
2. Temporarily set `SERVER_URL` in [game/core/net.gd](game/core/net.gd) to `"ws://127.0.0.1:9080"`.
3. In the game project, open **Debug → Customize Run Instances**, enable two instances and press **F5**.
4. Create a room in one window and join from the other. Restore the Render URL before committing.

## Puzzle walkthrough

<details>
<summary>Show puzzle solutions, item locations and unlock conditions</summary>

### Rocket poster and constellation

Both posters are in the library. The Adult describes the diagram beside the paper slots. The Child starts at the upper-right cluster indicated by the rocket and connects the six clusters in this order.

1. Upper right
2. Upper middle
3. Upper left
4. Lower left
5. Lower right
6. Lower middle

A complete wrong route turns red. Use **Буцаах** to undo the last connection. The correct route turns green and reveals the Child's corkboard.

The Adult collects papers **2** in the study, **3** in the lower desk drawer, **4** under the pillow, **5** in the exit cabinet and **6** in the library. Paper **1** is pinned in place.

**Match each paper to the star count at the same position on the Child's poster.** The flight path only determines how to connect the stars.

| Adult's poster | Left | Middle | Right |
|---|---:|---:|---:|
| Top | 4 | 1 | 5 |
| Bottom | 2 | 6 | 3 |

The two stages can finish in either order. When both are correct, the picture returns and the Child's wall clock and desk book become available.

### Clock, window and laptop

1. The Adult finds the battery in the upper study desk drawer and powers the bedroom clock. It shows **9:30**.
2. The Child can rearrange the corkboard notes to spell **ОРОЙ** (evening). Set the bedroom clock to **9:30** by clicking its hands. The room changes to night and the hands lock.
3. The Child inspects the study window. Use the **+** and **−** buttons in the notebook beside it to record guesses. This notebook is separate from the collectible desk book.
4. The Adult reads the equations on the corkboard. Square + triangle = 7, square + circle = 5, triangle + circle = 4, and square + circle = moon.
5. Read the panes in the order shown on the Adult's board.

| Order | Pane | Symbol | Value |
|---:|---|---|---:|
| 1 | Bottom right | Triangle | 3 |
| 2 | Top right | Moon (solid) | 5 |
| 3 | Top left | Square | 4 |
| 4 | Bottom left | Circle (outline) | 1 |

The Adult enters **3541** on the laptop. This unlocks the recording and reveals the Child's music toy. For the Child's drawer lock, use the window symbols in their physical positions, **4 1** above **5 3**.

### Library chest — Adult X

Collect four code scraps. The Adult finds two in the library after restoring the poster and solving the bookshelf. The Child finds two in the bedroom after setting the clock to night and growing the flower. Read the scraps in the order **Н · УУ · Ц · ҮГ** (poster, clock, books, flower). The Adult enters **6812** on the library chest and takes the wooden X.

### Plant — Adult O

The Child moves the bedroom pillow, collects the seeds and plants them in the bedroom pot. Drag the seeds onto the pot or inspect the pot and click it again. The Adult finds the watering can in the bedroom and waters the library pot. Either action can come first. The soil stays wet after pouring.

The plant starts with **0 leaves and 1 stem**. Each count stays between 0 and 7. The two plant drawings on the Adult's board show the target when aligned.

| Player tapping the plant | Leaves | Stems |
|---|---:|---:|
| Adult | +2 | −1 |
| Child | −1 | +2 |

Reach **5 leaves and 3 stems**. One solution from the starting state is **Adult → Child → Adult → Adult → Child → Adult → Child**. Reset the plant to retry without collecting the seeds or watering again. When the flower blooms, the Adult collects the wooden O.

### Bookshelf — Child O

The Child collects three books from the desk surface, the library case and the lower desk drawer. The desk book appears after the poster is restored. Drag each book to its matching gap or select it and click the gap.

After all three books are returned, the Adult sees a moving book and tells the Child which position to press. The players alternate giving and following clues for six rounds. The sequence is randomized. The Child then collects the wooden O.

### Broken recording — Child X

The Child collects one toy key near the library picture after completing the constellation and the other inside the locked drawer. After the laptop is unlocked, install both keys on the music toy.

The Adult plays the laptop recording. The Child plays the recording below the two keys on the library toy. Either player can replay independently. Each dash is a silent beat.

| Recording | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Adult | High | — | Low | — | — | High |
| Child | — | Low | — | High | Low | — |
| Child's keys | Blue | Red | Red | Blue | Red | Blue |

An incorrect six-note attempt resets the sequence. Playing it correctly opens the toy and reveals the Child's wooden X.

### Memory restoration and ending

The corkboard, wall clock, desk book and music toy begin blurred. Once unlocked, each sharpens over about 1.2 seconds when its room is visible. Wait for the reveal to finish before clicking it. The Child's colors return and the Adult's room warms as puzzles are solved.

Each player places their X and O into their own exit-cabinet box. **All four pieces must be inserted before either key is available.** Each player collects their key and opens their door. Both doors must be open to finish.

</details>

## Development

| Path | Purpose |
|---|---|
| [game/](game/) | Godot client, rooms, interface, puzzles and art |
| [game/core/progress.gd](game/core/progress.gd) | Puzzle rules, item ownership and shared progress |
| [game/ui/lobby.gd](game/ui/lobby.gd) | Multiplayer role selection, room codes and connection status |
| [game/puzzles/digits.gd](game/puzzles/digits.gd) | Centers digits on locks, the laptop, the worksheet and the evening board |
| [game/main.gd](game/main.gd) | Player input, room changes and memory restoration |
| [game/core/net.gd](game/core/net.gd) | WebSocket client and shared state updates |
| [server/](server/) | Headless Godot room relay and Dockerfile |
| [docs/PROJECT_STATE.md](docs/PROJECT_STATE.md) | Current gameplay, team responsibilities and test status |
| [docs/NETWORK_PROTOCOL.md](docs/NETWORK_PROTOCOL.md) | Network protocol notes |

See [Moving the Render relay](docs/RENDER_MIGRATION.md) for the Oregon-to-Singapore deployment, browser checks, rollback and retirement steps.

### Typography

The game uses [Monocraft](game/ui/Monocraft.ttf) by Idrees Hassan under the [SIL Open Font License](game/ui/Monocraft-OFL.txt). Godot loads the bundled font from the project settings. No system font installation is needed.

The digit drawing helper uses Monocraft’s pixel grid. After changing fonts, check the placement of digits on both locks and verify that **Ө ө Ү ү Ё ё** display correctly.

### Server and deployment

Deploy [server/](server/) as a Docker Web Service on Render with `server` as the root directory. The [Dockerfile](server/Dockerfile) runs Godot headlessly. Use `./Dockerfile` and build context `.` relative to that root. Run a single instance. The server reads `PORT` and defaults to 9080 locally.

When changing hosts, update `SERVER_URL` in [game/core/net.gd](game/core/net.gd) to the assigned `wss://` address, then export and publish the Web client again. Existing browser builds keep their original address.

Deploy the relay before publishing the matching web build. Have both players reload the game and start a new room. The updated relay supports one update per bookshelf turn. Older relays use the original handshake. The Child sees plant taps immediately while the Adult confirms the shared growth.

The relay stores room state in memory and forwards changes to the other player. A reconnecting player can recover progress while the room exists. The server removes the room when both players disconnect. Audio, blur and growth animations run locally.

### Team workflow and testing

Work on a feature branch and open a pull request into `main`. Coordinate edits to shared scenes, progress and networking code with your teammate.

Before merging, test both roles locally and with two connected clients. Check both poster completion orders, late entry into a room after a memory unlock, planting before and after watering, wrong puzzle attempts, reconnecting while one player stays online, and both players opening their doors.
