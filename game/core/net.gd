extends Node
## Autoload "Net". Keeps the game state in sync through the Render server.
## Outside a room every function does nothing, so the game still runs offline.

signal room_created(code: String)
signal joined(partner_here: bool)
signal partner_changed(partner_here: bool)
signal state_received(changes: Dictionary)
signal failed(reason: String)
signal connection_lost

const PERMANENT_FLAGS := ["poster_restored", "constellation_done", "ring_taken", "computer",
	"music", "cross_taken", "notes_taken", "drawer_open"]
const SERVER_URL := "wss://yesterdaystomorrow-sg.onrender.com"

var socket := WebSocketPeer.new()
var was_open := false
var connecting := false
var in_room := false
var direct_turns := false
var partner_here := false
var last := {}          # state as the server knows it
var joined_state := {}  # state received when joining
var queue: Array = []   # messages waiting for the connection to open
var ping_time := 0.0


func connect_to_server(url := SERVER_URL) -> void:
	socket = WebSocketPeer.new()
	was_open = false
	connecting = true
	in_room = false
	partner_here = false
	last = {}
	socket.connect_to_url(url)


func leave_room() -> void:
	# A deliberate exit must not trigger the lobby's reconnect logic.
	was_open = false
	connecting = false
	in_room = false
	partner_here = false
	queue.clear()
	last.clear()
	joined_state.clear()
	ping_time = 0.0
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.close()


func create_room() -> void:
	send({"type": "create"})


func join_room(code: String, role: String) -> void:
	send({"type": "join", "protocol": 2, "code": code, "role": role})


## Call after the game state may have changed. Sends only what changed.
func push(progress: Object) -> void:
	if not in_room:
		return
	var now := snapshot(progress)
	var changes := {}
	for key in now:
		# A late initial snapshot must never send an unsolved flag to the relay.
		if key in PERMANENT_FLAGS and not now[key]:
			continue
		# Both clients can publish their initial state at different times.
		# Empty shelves and round zero must not overwrite a live puzzle.
		if key in ["music_parts", "adult_scraps", "child_scraps", "drawer_digits"] and now[key].max() == 0:
			if not last.has(key):
				continue
		if key in ["book_order", "returned_books", "book_turn"] and now[key].is_empty():
			continue
		if not last.has(key) or last[key] != now[key]:
			changes[key] = now[key]
	if changes.is_empty():
		return
	last.merge(changes, true)
	send({"type": "patch", "state": changes})


func retry_books(progress: Object) -> void:
	# Retry only the pending message, not the button press or the full game state.
	if progress.book_turn.is_empty():
		send({"type": "patch", "state": {"returned_books": progress.returned_books, "book_order": progress.book_order}})
	else:
		send({"type": "patch", "state": {"book_turn": progress.book_turn}})


## Writes received values into the game state.
func apply(progress: Object, changes: Dictionary) -> void:
	for key in changes:
		if key == "book_turn":
			continue # Restore the shelf layout before validating a saved turn.
		var current = progress.get(key)
		if current == null:
			continue
		var value = changes[key]
		# Ignore duplicate or older room data after a retry or reconnect.
		if key in ["music_parts", "adult_scraps", "child_scraps"]:
			if not value is Array or value.size() != current.size():
				continue
			for i in current.size():
				value[i] = maxi(current[i], int(value[i]))
		if key == "returned_books" and value.size() < current.size():
			continue
		if key == "book_order" and not current.is_empty():
			# Keep the original layout and normalize JSON numbers on reconnect.
			last[key] = current.duplicate()
			continue
		if key in PERMANENT_FLAGS and current and not value:
			continue
		if typeof(current) == TYPE_INT:
			value = int(value)  # JSON turns every number into a float
		if typeof(current) == TYPE_ARRAY:
			current.assign(value)  # set() cannot fill a typed array
			value = current.duplicate()
		else:
			progress.set(key, value)
		last[key] = value
	if changes.has("book_turn"):
		var restoring := changes.has("book_order") and changes.has("returned_books")
		if progress.receive_book_turn(changes.book_turn, restoring, direct_turns):
			last["book_turn"] = progress.book_turn.duplicate()
		elif restoring or progress.is_book_retry(changes.book_turn):
			# Only a repeated offer/receipt for this book needs another reply.
			last.erase("book_turn")


func snapshot(progress: Object) -> Dictionary:
	var result := {}
	for property in progress.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value = progress.get(property["name"])
			if typeof(value) == TYPE_ARRAY:
				value = value.duplicate()  # a copy, so push() can see later changes
			result[property["name"]] = value
	return result


func send(data: Dictionary) -> void:
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(data))
	else:
		queue.append(data)


func _process(delta: float) -> void:
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not was_open:
			was_open = true
			connecting = false
			for data in queue:
				socket.send_text(JSON.stringify(data))
			queue.clear()
		ping_time += delta
		if ping_time > 20.0:
			ping_time = 0.0
			socket.send_text(JSON.stringify({"type": "ping"}))
		while socket.get_available_packet_count() > 0:
			handle_message(socket.get_packet().get_string_from_utf8())
	elif state == WebSocketPeer.STATE_CLOSED and (was_open or connecting):
		was_open = false
		connecting = false
		in_room = false
		connection_lost.emit()


func handle_message(text: String) -> void:
	var msg = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	match msg.get("type", ""):
		"created":
			room_created.emit(msg["code"])
		"joined":
			direct_turns = msg.get("direct", false)
			in_room = true
			joined_state = msg["state"]
			last = joined_state.duplicate()
			partner_here = msg["partner_here"]
			joined.emit(partner_here)
		"partner":
			partner_here = msg["here"]
			partner_changed.emit(partner_here)
		"patch":
			state_received.emit(msg["state"])
		"error":
			failed.emit(msg["reason"])
