extends RefCounted
## Only failed interactions return a message. Success is visible in the room.
const TARGET_HOUR := 9
const TARGET_TICK := 6
# Window panes are indexed in reading order. Both boards and the laptop use these values.
enum Shape { SQUARE, MOON, CIRCLE, TRIANGLE }
const PANES := [Shape.SQUARE, Shape.MOON, Shape.CIRCLE, Shape.TRIANGLE]
const SYMBOL_VALUES := [4, 5, 1, 3]
const ORDER := [3, 1, 0, 2]
const ADULT_PAPERS := 4
const CHILD_PAPERS := 6
enum Scrap { ROCKET, BOOKS, CLOCK, FLOWER }
# Digit positions on the Adult's lock, in Scrap order.
const SCRAP_POSITIONS := [0, 2, 1, 3]
const CHEST_CODE := "6812"
const WATER_SECONDS := 3.0
const PLANT_LIMIT := 7
const TARGET_LEAVES := 5
const TARGET_STEMS := 3
const MELODY := [1, 0, 0, 1, 0, 1]
const ADULT_BEATS := [0, 2, 5]
const MISSING_BOOKS := {0: "desk", 2: "case", 5: "desk_lower"}
const BOOK_ROUNDS := 6
const STAR_COUNTS := [4, 1, 5, 2, 6, 3]

# Flight order only applies to drawing the constellation. Papers use cluster positions.
const FLIGHT := [2, 1, 0, 3, 5, 4]
var constellation_done := false
var poster_restored := false

var found_papers: Array[int] = []
var poster_slots: Array[int] = [0, 1, 0, 0, 0, 0]

var carried_books: Array[int] = []
var returned_books: Array[int] = []
var held_book := -1
var book_order: Array[int] = []
# Relay a single tuple so a receipt can never be paired with a different book.
# [round, shelf index (-1 for the reward), phase]
enum BookPhase { OFFER, ACK, ACTIVE }
var book_turn: Array[int] = []

var hour := 1
var tick := 3
var night := false
var symbol_notes: Array[int] = [-1, -1, -1, -1]
var clock_powered := false
var battery_taken := false
var digits := ""
var computer := false
# Flat x,y pairs survive the JSON relay. The two players move independent boards.
var child_pins: Array[int] = []
var adult_pins: Array[int] = []
var child_layers: Array[int] = []
var adult_layers: Array[int] = []
var notes_taken := false
var drawer_digits: Array[int] = [0, 0, 0, 0]
var drawer_open := false
# 0 in the room, 1 carried, 2 installed on the instrument.
var music_parts: Array[int] = [0, 0]
# Each player publishes only their own pickups, including simultaneous ones.
var adult_scraps: Array[int] = [0, 0]
var child_scraps: Array[int] = [0, 0]
var chest_open := false
var adult_cross_taken := false
var adult_cross_set := false
var heard := false
var notes := 0
var wrong_note := false
var music := false
var cross_taken := false
var can_taken := false
var seed_taken := false
var seed_planted := false
var watered := false
var watering := false
var leaves := 0
var stems := 0
# Adult applies growth in order, even if both players tap at once.
var child_plant_taps := 0
var child_reset_at := 0
var applied_plant_taps := 0
var adult_ring_taken := false
var adult_ring_set := false
var adult_key := false
var ring_taken := false
var cross_set := false
var ring_set := false
var key := false
var adult_door_open := false
var child_door_open := false

func poster_done() -> bool:
	return poster_restored or papers_correct()

func reconcile_poster() -> void:
	# A solved poster is permanent for this room, even across a reconnect.
	if not poster_done():
		return
	poster_restored = true
	poster_slots.assign(STAR_COUNTS)

func papers_correct() -> bool:
	return poster_slots == STAR_COUNTS

func collect_paper(number: int) -> void:
	if number in range(2, 7) and number not in found_papers:
		found_papers.append(number)

func place_paper(number: int, slot: int) -> bool:
	if slot not in range(6) or number not in found_papers or poster_done():
		return false
	if poster_slots[slot] in [1, number]:
		return false
	var origin := poster_slots.find(number)
	if origin >= 0:
		poster_slots[origin] = poster_slots[slot]
	poster_slots[slot] = number
	return true

func battery_count() -> int:
	return int(battery_taken and not clock_powered)

func hour_angle() -> float:
	return hour * 30.0 + tick * 2.5

func box_open() -> bool:
	return adult_cross_set and adult_ring_set and cross_set and ring_set

func has_key(adult: bool) -> bool:
	return adult_key if adult else key

func sprouted() -> bool:
	return stems > 0 or leaves > 0

func bloomed() -> bool:
	return leaves == TARGET_LEAVES and stems == TARGET_STEMS

# The Child previews unconfirmed taps without publishing predicted counts or rewards.
func plant_display(adult: bool) -> Vector2i:
	var result := Vector2i(leaves, stems)
	if adult or bloomed() or not sprouted():
		return result
	var applied := applied_plant_taps
	if child_reset_at > applied:
		result = Vector2i(0, 1)
		applied = child_reset_at
	for i in mini(PLANT_LIMIT, child_plant_taps - applied):
		result = _growth(result, false)
		if result == Vector2i(TARGET_LEAVES, TARGET_STEMS):
			break
	return result

static func _growth(counts: Vector2i, adult: bool) -> Vector2i:
	var delta := Vector2i(2, -1) if adult else Vector2i(-1, 2)
	return (counts + delta).clampi(0, PLANT_LIMIT)

func apply_child_taps() -> void:
	if applied_plant_taps >= child_plant_taps:
		return
	var result := plant_display(false)
	leaves = result.x
	stems = result.y
	applied_plant_taps = child_plant_taps

func sprout() -> void:
	watering = false
	stems = 1
	leaves = 0

func touch_plant(adult: bool) -> String:
	if not sprouted():
		if adult:
			if watered or watering:
				return ""
			if not can_taken:
				return "Хөрс хуурай байна."
			watering = true
		elif not seed_planted:
			if not seed_taken:
				return "Хөрсөнд юу ч алга."
			seed_planted = true
		return ""
	if bloomed():
		return ""
	var result := _growth(Vector2i(leaves, stems), adult)
	leaves = result.x
	stems = result.y
	return ""

static func window_code() -> String:
	var code := ""
	for pane in ORDER:
		code += str(SYMBOL_VALUES[PANES[pane]])
	return code

func notes_correct() -> bool:
	return symbol_notes == SYMBOL_VALUES

func adjust_drawer(pane: int, delta: int) -> void:
	if drawer_open:
		return
	drawer_digits[pane] = wrapi(drawer_digits[pane] + delta, 0, 10)
	for i in PANES.size():
		if drawer_digits[i] != SYMBOL_VALUES[PANES[i]]:
			return
	drawer_open = true

func key_available(i: int) -> bool:
	return music_parts[i] == 0 and (constellation_done if i == 0 else drawer_open)

func install_key(i: int) -> void:
	if computer and music_parts[i] == 1:
		music_parts[i] = 2

func can_open_music() -> bool:
	return computer and (music_parts[0] > 0 or music_parts[1] > 0)

func keys_ready() -> bool:
	return computer and music_parts[0] == 2 and music_parts[1] == 2

static func owns_scrap(adult: bool, i: int) -> bool:
	return i in [Scrap.ROCKET, Scrap.BOOKS] if adult else i in [Scrap.CLOCK, Scrap.FLOWER]

func has_scrap(i: int) -> bool:
	if owns_scrap(true, i):
		return adult_scraps[i] == 1
	return owns_scrap(false, i) and child_scraps[i - Scrap.CLOCK] == 1

func collect_scrap(adult: bool, i: int) -> void:
	if not owns_scrap(adult, i) or not scrap_available(i):
		return
	if adult:
		adult_scraps[i] = 1
	else:
		child_scraps[i - Scrap.CLOCK] = 1

func scrap_available(i: int) -> bool:
	if chest_open or has_scrap(i):
		return false
	match i:
		Scrap.ROCKET: return poster_done()
		Scrap.BOOKS: return books_solved()
		Scrap.CLOCK: return night
		Scrap.FLOWER: return bloomed()
	return false

func paper_layers(adult: bool) -> Array[int]:
	return adult_layers if adult else child_layers

func pin_at(adult: bool, piece: int) -> Vector2:
	var pins := adult_pins if adult else child_pins
	return Vector2(pins[2 * piece], pins[2 * piece + 1])

func clamp_pin(adult: bool, point: Vector2) -> Vector2:
	if adult:
		return point.round().clamp(Vector2(98,87), Vector2(642,471))
	# The pin on the child sheets is near the left edge. Leave the symbol column clear.
	return point.round().clamp(Vector2(78,77), Vector2(373,385))

func move_paper(adult: bool, piece: int, point: Vector2) -> void:
	if piece not in range(ADULT_PAPERS if adult else CHILD_PAPERS):
		return
	var pin := clamp_pin(adult, point)
	var pins := adult_pins if adult else child_pins
	pins[2 * piece] = int(pin.x)
	pins[2 * piece + 1] = int(pin.y)
	var layers := paper_layers(adult)
	layers.erase(piece)
	layers.append(piece)

func try_chest(code: String) -> void:
	if code == CHEST_CODE:
		chest_open = true

func reset_phrase() -> void:
	notes = 0
	wrong_note = false

func shelf_complete() -> bool:
	return returned_books.size() == MISSING_BOOKS.size()

func book_step() -> int:
	if book_turn.is_empty():
		return -1
	return book_turn[0] if book_turn[2] == BookPhase.ACTIVE else book_turn[0] - 1

func books_solved() -> bool:
	return shelf_complete() and book_step() == BOOK_ROUNDS

func visible_book(adult: bool) -> int:
	if book_turn.is_empty() or book_turn[2] != BookPhase.ACTIVE:
		return -1
	return book_turn[1] if adult == (book_turn[0] % 2 == 0) else -1

func _offer_book(round_id: int) -> void:
	var index := book_order[round_id] if round_id < BOOK_ROUNDS else -1
	book_turn = [round_id, index, BookPhase.OFFER]

func receive_book_turn(data: Variant, restoring: bool, direct := false) -> bool:
	if not data is Array or data.size() != 3 or not shelf_complete() or book_order.size() != BOOK_ROUNDS:
		return false
	for part in data:
		if typeof(part) not in [TYPE_INT, TYPE_FLOAT] or int(part) != part:
			return false
	var round_id := int(data[0])
	var phase := int(data[2])
	if round_id < 0 or round_id > BOOK_ROUNDS or phase not in BookPhase.values():
		return false
	var expected := book_order[round_id] if round_id < BOOK_ROUNDS else -1
	if int(data[1]) != expected:
		return false
	if direct:
		# WebSockets preserve order. Only a reconnect snapshot may skip a round.
		if phase != BookPhase.ACTIVE or (not restoring and round_id != book_step() + 1):
			return false
		book_turn.assign(data)
		return true
	var current := -1 if book_turn.is_empty() else 3 * book_turn[0] + book_turn[2]
	var incoming := 3 * round_id + phase
	# Only a saved room snapshot can skip intermediate messages.
	if incoming < current or (not restoring and incoming > current + 1):
		return false
	book_turn.assign(data)
	return true

func is_book_retry(data: Variant) -> bool:
	return not book_turn.is_empty() and data is Array and data.size() == 3 \
		and data[0] == book_turn[0] and data[1] == book_turn[1] \
		and book_turn[2] > BookPhase.OFFER and data[2] == book_turn[2] - 1

func sync_books(adult: bool, handshake: bool) -> bool:
	if not shelf_complete() or book_order.size() != BOOK_ROUNDS:
		return false
	if book_turn.is_empty():
		if handshake and not adult:
			return true # Child waits for Adult to propose the first book.
		_offer_book(0)
	var proposer := adult == (book_turn[0] % 2 == 0)
	if not handshake:
		book_turn[2] = BookPhase.ACTIVE
	elif book_turn[2] == BookPhase.OFFER and not proposer:
		# The view stops its old motion before main sends this receipt.
		book_turn[2] = BookPhase.ACK
	elif book_turn[2] == BookPhase.ACK and proposer:
		book_turn[2] = BookPhase.ACTIVE
	return book_turn[2] != BookPhase.ACTIVE

func take_book(page: String, index: int) -> void:
	if page == "desk" and not poster_done():
		return
	if MISSING_BOOKS.get(index) != page or index in returned_books or index in carried_books:
		return
	carried_books.append(index)
	held_book = index

func place_book(slot: int) -> String:
	if slot not in MISSING_BOOKS or slot in returned_books:
		return ""
	if held_book not in carried_books:
		return "Энд ном дутуу байна."
	if held_book != slot:
		return ""
	carried_books.erase(slot)
	returned_books.append(slot)
	if shelf_complete():
		# Only the player returning the last book generates the shared sequence.
		book_order.assign(range(8))
		book_order.shuffle()
		book_order.resize(BOOK_ROUNDS)
	held_book = -1 if carried_books.is_empty() else carried_books[0]
	return ""

func apply(adult: bool, action: String, index: int = 0) -> String:
	match action:
		"hour", "minute":
			if adult or night:
				return "Цагийн зүү хөдлөхгүй байна."
			if action == "hour":
				hour = hour % 12 + 1
			else:
				tick = (tick + 1) % 12
			night = hour == TARGET_HOUR and tick == TARGET_TICK
		"digital_clock":
			if adult and not clock_powered:
				if battery_count() == 0:
					return "Цаг зайгүй байна."
				clock_powered = true
		"clear":
			if adult:
				digits = ""
		"backspace":
			if adult:
				digits = digits.left(-1)
		"digit":
			if not adult or computer or index not in range(10):
				return ""
			digits += str(index)
			if digits.length() == ORDER.size():
				computer = digits == window_code()
				digits = ""
				if not computer:
					return "Нууц код таарахгүй байна."
		"listen":
			if adult and computer:
				heard = true
		"note":
			if adult or not keys_ready() or music or index not in range(2):
				return ""
			wrong_note = wrong_note or MELODY[notes] != index
			notes += 1
			if notes == MELODY.size():
				music = not wrong_note
				reset_phrase()
				if not music:
					return "Ая зөрлөө."
		"take_cross":
			if adult and chest_open:
				adult_cross_taken = true
			elif not adult and music:
				cross_taken = true
		"reset_plant":
			if sprouted() and not bloomed():
				sprout()
		"plant":
			return touch_plant(adult)
		"book":
			var expected := visible_book(not adult)
			if expected >= 0 and index == expected:
				_offer_book(book_step() + 1)
		"take_ring":
			if adult and bloomed():
				adult_ring_taken = true
			elif not adult and books_solved():
				ring_taken = true
		"insert_cross":
			if not (adult_cross_taken if adult else cross_taken):
				return "X дүрс алга."
			if adult:
				adult_cross_set = true
			else:
				cross_set = true
		"insert_ring":
			if not (adult_ring_taken if adult else ring_taken):
				return "O дүрс алга."
			if adult:
				adult_ring_set = true
			else:
				ring_set = true
		"door":
			if not has_key(adult):
				return "Хаалга түгжээтэй байна."
			if adult:
				adult_door_open = true
			else:
				child_door_open = true
		"key":
			if box_open():
				if adult:
					adult_key = true
				else:
					key = true
	return ""
