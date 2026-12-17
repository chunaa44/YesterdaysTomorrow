extends Node
## Relay server. Each room keeps the latest game state; clients send only
## the keys that changed, the server merges them and forwards them to the partner.

var tcp := TCPServer.new()
var clients := {}  # id -> {ws, room, role}
var rooms := {}    # code -> {state, adult, child}
var next_id := 1


func _ready() -> void:
	var port := 9080
	if OS.get_environment("PORT") != "":
		port = int(OS.get_environment("PORT"))
	var err := tcp.listen(port)
	print("Server listening on port ", port, " (error code ", err, ")")


func _process(_delta: float) -> void:
	while tcp.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.accept_stream(tcp.take_connection())
		clients[next_id] = {"ws": ws, "room": "", "role": ""}
		next_id += 1

	for id in clients.keys():
		var ws: WebSocketPeer = clients[id]["ws"]
		ws.poll()
		var state := ws.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				handle_message(id, ws.get_packet().get_string_from_utf8())
		elif state == WebSocketPeer.STATE_CLOSED:
			leave_room(id)
			clients.erase(id)


func handle_message(id: int, text: String) -> void:
	var msg = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	var type: String = msg.get("type", "")

	if type == "create":
		var code := make_code()
		rooms[code] = {"state": {}, "adult": 0, "child": 0}
		send(id, {"type": "created", "code": code})

	elif type == "join":
		var code: String = str(msg.get("code", "")).to_upper()
		var role: String = msg.get("role", "")
		if not rooms.has(code):
			send(id, {"type": "error", "reason": "no_room"})
			return
		if role != "adult" and role != "child":
			send(id, {"type": "error", "reason": "bad_role"})
			return
		var room: Dictionary = rooms[code]
		if room[role] != 0 and clients.has(room[role]):
			send(id, {"type": "error", "reason": "role_taken"})
			return
		room[role] = id
		clients[id]["room"] = code
		clients[id]["role"] = role
		var partner := get_partner(id)
		send(id, {"type": "joined", "state": room["state"], "partner_here": partner != 0})
		if partner != 0:
			send(partner, {"type": "partner", "here": true})

	elif type == "patch":
		var code: String = clients[id]["room"]
		if code == "":
			return
		var changes: Dictionary = msg.get("state", {})
		rooms[code]["state"].merge(changes, true)
		var partner := get_partner(id)
		if partner != 0:
			send(partner, {"type": "patch", "state": changes})

	# "ping" needs no reply, the traffic keeps the connection alive


func get_partner(id: int) -> int:
	var code: String = clients[id]["room"]
	if code == "" or not rooms.has(code):
		return 0
	var other := "child" if clients[id]["role"] == "adult" else "adult"
	var other_id: int = rooms[code][other]
	if other_id != 0 and clients.has(other_id):
		return other_id
	return 0


func leave_room(id: int) -> void:
	var code: String = clients[id]["room"]
	if code == "" or not rooms.has(code):
		return
	var partner := get_partner(id)
	rooms[code][clients[id]["role"]] = 0
	if partner != 0:
		send(partner, {"type": "partner", "here": false})
	if rooms[code]["adult"] == 0 and rooms[code]["child"] == 0:
		rooms.erase(code)


func send(id: int, data: Dictionary) -> void:
	if clients.has(id):
		clients[id]["ws"].send_text(JSON.stringify(data))


func make_code() -> String:
	var letters := "ABCDEFGHJKLMNPQRSTUVWXYZ"
	var code := ""
	while code == "" or rooms.has(code):
		code = ""
		for i in 4:
			code += letters[randi() % letters.length()]
	return code