extends Node
## Relay server. Each room keeps the latest game state; clients send only
## the keys that changed, the server merges them and forwards them to the partner.

const CHILD_FIELDS := ["child_plant_taps", "child_reset_at", "seed_planted", "book_order", "returned_books"]
const ADULT_FIELDS := ["leaves", "stems", "applied_plant_taps", "watered", "watering"]
const ACTIVE := 2 # Progress.BookPhase.ACTIVE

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
		var stream := tcp.take_connection()
		stream.set_no_delay(true)
		if ws.accept_stream(stream) != OK:
			continue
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
		# The first seat selects the turn protocol for the room's lifetime.
		var direct: bool = msg.get("protocol") == 2
		if room.get("direct", direct) != direct:
			send(id, {"type": "error", "reason": "version_mismatch"})
			return
		room["direct"] = direct
		room[role] = id
		clients[id]["room"] = code
		clients[id]["role"] = role
		var partner := get_partner(id)
		send(id, {"type": "joined", "direct": direct, "state": room["state"], "partner_here": partner != 0})
		if partner != 0:
			send(partner, {"type": "partner", "here": true})

	elif type == "patch":
		var code: String = clients[id]["room"]
		if code == "":
			return
		var changes: Dictionary = msg.get("state", {})
		var room: Dictionary = rooms[code]
		if room.direct:
			# A late initial snapshot must not undo another player's taps.
			var adult: bool = clients[id].role == "adult"
			for key in (CHILD_FIELDS if adult else ADULT_FIELDS):
				changes.erase(key)
			if room.state.has("book_order"):
				changes.erase("book_order")
			if changes.has("book_turn") and not valid_turn(room.state, changes, adult):
				changes.erase("book_turn")
		if changes.is_empty():
			return
		room.state.merge(changes, true)
		var partner := get_partner(id)
		if partner != 0:
			send(partner, {"type": "patch", "state": changes})

	# "ping" needs no reply, the traffic keeps the connection alive


func valid_turn(state: Dictionary, changes: Dictionary, adult: bool) -> bool:
	var turn = changes.book_turn
	var order = state.get("book_order", changes.get("book_order", []))
	if not turn is Array or turn.size() != 3 or not order is Array or order.is_empty():
		return false
	var previous: Array = state.get("book_turn", [])
	var next_round := 0 if previous.is_empty() else int(previous[0]) + 1
	if turn[0] != next_round or turn[2] != ACTIVE or next_round > order.size():
		return false
	# Child places the last book (round 0) and answers the first clue (round 1).
	var adult_turn := next_round > 0 and next_round % 2 == 0
	var expected := int(order[next_round]) if next_round < order.size() else -1
	return adult == adult_turn and turn[1] == expected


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