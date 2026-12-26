# Moving the multiplayer relay from Oregon to Singapore

Render requires a new service to change regions. Keep Oregon running until the published game connects to Singapore from both players’ browsers. Rooms live in one server process. A room code from Oregon cannot resume a session in Singapore.

## 1. Prepare the source and fallback

- Record the Oregon service name, URL, branch, deployed commit, instance type and any custom settings. Save a copy of the current playable web build.
- Push the relay and matching game changes to GitHub through the team's pull request workflow. Check that the chosen branch contains the protocol 2 changes in [server.gd](../server/server.gd) and [net.gd](../game/core/net.gd).
- If Oregon auto-deploys from that branch, disable its auto-deploy before merging to keep the old build available. Schedule deployments between sessions. A restart clears all rooms.

## 2. Create a second Web Service

Open the [Render Dashboard](https://dashboard.render.com/), select **New → Web Service**, connect the GitHub repository and use these settings.

| Setting | Value |
|---|---|
| Repository | `chunaa44/YesterdaysTomorrow` |
| Branch | `main` after merging, or the pushed branch you intend to test |
| Name | A unique name such as `yesterdaystomorrow-sg` |
| Region | **Deploy in a new region → Singapore** |
| Language / runtime | Docker |
| Root directory | `server` |
| Dockerfile path | `./Dockerfile` |
| Docker build context | `.` |
| Docker command | Leave blank to use the Dockerfile's CMD |
| Instances | One. Separate processes do not share room state. |
| Instance type | Match the old plan if available. Check any cost before deploying. |
| Health check path | Leave blank for the default TCP check. The relay has no HTTP health endpoint. |
| Environment | Use Render's supplied `PORT`. No game secrets or database are required. |

Paths are relative to the root directory. The [Dockerfile](../server/Dockerfile) copies the contents of that directory into the image. Using the entire repository as the context puts the Godot project in the wrong place.

Click **Deploy Web Service**. Check **Events** for the expected commit and **Logs** for `Server listening on port ... (error code 0)`. Wait for **Live**. A plain browser visit to the service URL does not test the WebSocket game.

## 3. Point a test build at Singapore

Copy the exact public URL shown by Render. Change only the scheme from `https://` to `wss://`. Replace the existing constant in [game/core/net.gd](../game/core/net.gd). For example, if the public URL is `https://yesterdaystomorrow-sg.onrender.com`, use

```gdscript
const SERVER_URL := "wss://yesterdaystomorrow-sg.onrender.com"
```

Use the assigned hostname, including any suffix. Leave off the internal port. The address is compiled into the client. Changing an environment variable on Render cannot update a browser build.

Open [game/project.godot](../game/project.godot) in Godot 4.7. In **Project → Export → Web → Export Project**, choose an empty output directory and save as `index.html`. Stage all generated files together on the web host. If the host accepts a ZIP, put `index.html` at the archive root. A previous export still contains the previous endpoint.

## 4. Verify the move

1. Open the staged game in two browsers, ideally on the players’ usual networks. In each browser's developer tools open **Network → WS** before connecting. Confirm both use the assigned Singapore hostname.
2. Create a room as Adult and join as Child. Check that the server's `joined` message includes `"direct":true`. If the game reports a missing room, check for a cached build or mismatched hosts.
3. Test simultaneous pot taps, reset and bloom. Complete six bookshelf turns. Check that both players see the same outcome. Briefly disconnect one player while the other stays online and check that the room recovers.
4. Compare responsiveness with Oregon after both services are awake. Compare the same client and relay versions when measuring the difference between regions.
5. Commit the verified URL through a pull request, publish the tested web build and repeat the connection check on the public game. Ask both players to reload and create a fresh room.

**Rollback before deletion** — If connections or latency are worse, republish the saved Oregon build and restore the previous URL in source. Keep the two services separate while investigating.

## 5. Retire only Oregon

Once the public build works and old sessions have ended, open the old service in Render. Confirm the region is **Oregon** and the hostname matches the saved old URL. Open **Settings**, find **Delete Web Service** near the bottom, and follow the confirmation prompt. Leave the Singapore service and the web host in place. Old cached clients will need a reload. Test a fresh room after deletion.

## Render references

- [Regions and region changes](https://render.com/docs/regions)
- [Web services](https://render.com/docs/web-services) and [Docker](https://render.com/docs/docker)
- [Root directories and build context](https://render.com/docs/monorepo-support)
- [WebSockets](https://render.com/docs/websocket) and [health checks](https://render.com/docs/health-checks)
