extends RefCounted
## Only failed interactions return a message. Success is visible in the room.
const TARGET_HOUR := 9
const TARGET_TICK := 6
# Window panes are indexed in reading order. Both boards and the laptop use these values.
enum Shape { SQUARE, MOON, CIRCLE, TRIANGLE }
const PANES := [Shape.SQUARE, Shape.MOON, Shape.CIRCLE, Shape.TRIANGLE]
const SYMBOL_VALUES := [4, 5, 1, 3]
const ORDER := [3, 1, 0, 2]
const WORD := "ОРОЙ"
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
var book_step := 0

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
var word_found := false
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
	return poster_restored or (constellation_done and papers_correct())

func reconcile_poster() -> void:
	# A solved poster is permanent for this room, even across a reconnect.
	if not poster_done():
		return
	poster_restored = true
	constellation_done = true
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

func apply_child_taps() -> void:
	if applied_plant_taps >= child_plant_taps:
		return
	if child_reset_at > applied_plant_taps:
		apply(false, "reset_plant")
		applied_plant_taps = child_reset_at
	# Repeated Child taps saturate both quantities within PLANT_LIMIT moves.
	for i in mini(PLANT_LIMIT, child_plant_taps - applied_plant_taps):
		touch_plant(false)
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
	leaves = clampi(leaves + (2 if adult else -1), 0, PLANT_LIMIT)
	stems = clampi(stems + (-1 if adult else 2), 0, PLANT_LIMIT)
	return ""

static func window_code() -> String:
	var code := ""
	for pane in ORDER:
		code += str(SYMBOL_VALUES[PANES[pane]])
	return code

func board_solved() -> bool:
	return word_found

func paper_layers(adult: bool) -> Array[int]:
	return adult_layers if adult else child_layers

func pin_at(adult: bool, piece: int) -> Vector2:
	var pins := adult_pins if adult else child_pins
	return Vector2(pins[2 * piece], pins[2 * piece + 1])

func clamp_pin(adult: bool, point: Vector2) -> Vector2:
	# The cork inset and pin radius differ slightly on the two 740 x 570 boards.
	var inset := Vector2(98, 87) if adult else Vector2(78, 71)
	var limit := Vector2(740, 570) - inset
	if adult:
		limit.y -= 12 # Allow room for the larger paper at the bottom of the screen.
	return point.round().clamp(inset, limit)

func move_paper(adult: bool, piece: int, point: Vector2) -> void:
	if piece not in range(4):
		return
	var pin := clamp_pin(adult, point)
	var pins := adult_pins if adult else child_pins
	pins[2 * piece] = int(pin.x)
	pins[2 * piece + 1] = int(pin.y)
	var layers := paper_layers(adult)
	layers.erase(piece)
	layers.append(piece)
	if adult or board_solved():
		return
	# Read left to right anywhere on the board. Keep the laptop enabled after the first solve.
	var order := child_layers.duplicate()
	order.sort_custom(func(a: int, b: int): return child_pins[2*a] < child_pins[2*b])
	# The letters must be readable as one loose row, without snapping the notes.
	var top := child_pins[1]
	var bottom := top
	for i in order.size():
		if WORD[order[i]] != WORD[i]:
			return
		var y := child_pins[2*order[i]+1]
		top = mini(top, y)
		bottom = maxi(bottom, y)
		if bottom - top > 90:
			return
		if i > 0 and child_pins[2*order[i]] - child_pins[2*order[i-1]] < 74:
			return
	word_found = true

func try_chest(code: String) -> void:
	if code == CHEST_CODE:
		chest_open = true

func reset_phrase() -> void:
	notes = 0
	wrong_note = false

func shelf_complete() -> bool:
	return returned_books.size() == MISSING_BOOKS.size()

func books_solved() -> bool:
	return shelf_complete() and book_step == BOOK_ROUNDS

func moving_book(adult: bool) -> int:
	# Adult sees the first clue. Only the opposite shelf accepts the answer.
	if book_step >= book_order.size() or adult != (book_step % 2 == 0):
		return -1
	return book_order[book_step]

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
		return "Энэ ном энд таарахгүй байна."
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
			if adult or music or index not in range(2):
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
			var expected := moving_book(not adult)
			if expected >= 0:
				if index != expected:
					return "Энэ ном таарахгүй байна."
				book_step += 1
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
