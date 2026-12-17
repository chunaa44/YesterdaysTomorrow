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