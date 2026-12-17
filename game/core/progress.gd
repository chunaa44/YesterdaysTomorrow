extends RefCounted
## Only failed interactions return a message. Success is visible in the room.
const TARGET_HOUR := 9
const TARGET_TICK := 6
const PIN := "5219"
const MELODY := [0, 1, 0, 0, 1]
const COLORS := ["Улаан", "Шар", "Ногоон", "Цэнхэр"]
const BOOK_LINK := [2, 0, 3, 1]
const BOOK_ORDER := [1, 3, 0, 2]
const MISSING_BOOKS := {2: "case", 5: "desk_lower"}
const STAR_COUNTS := [4, 1, 5, 2, 6, 3]
const PAPER_SOURCES := {"pillow": 4, "nightstand": 6, "desk_lower": 3, "case": 2, "compartment": 5}

var found_papers: Array[int] = []
var poster_slots: Array[int] = [0, 1, 0, 0, 0, 0]

var carried_books: Array[int] = []
var returned_books: Array[int] = []
var held_book := -1
var raised_spine := -1

var hour := 1
var tick := 3
var night := false
var clock_powered := false
var battery_sources: Array[String] = []
var digits := ""
var computer := false
var heard := false
var notes := 0
var wrong_note := false
var music := false
var cross_taken := false
var ring_taken := false
var cross_set := false
var ring_set := false
var book := -1
var locks := 0
var torch := false
var light := false
var remembered := false
var key := false

func poster_done() -> bool:
	return poster_slots == STAR_COUNTS

func collect_paper(source: String) -> void:
	var number: int = PAPER_SOURCES.get(source, 0)
	if number > 0 and number not in found_papers:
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
	return battery_sources.size() - int(clock_powered) - int(light)

func take_battery(source: String) -> void:
	if source in ["drawer", "nightstand"] and source not in battery_sources:
		battery_sources.append(source)

func hour_angle() -> float:
	return hour * 30.0 + tick * 2.5

func box_open() -> bool:
	return cross_set and ring_set

func reset_phrase() -> void:
	notes = 0
	wrong_note = false

func shelf_complete() -> bool:
	return returned_books.size() == MISSING_BOOKS.size()

func take_book(page: String, index: int) -> void:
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
	held_book = -1 if carried_books.is_empty() else carried_books[0]
	return ""

func apply(adult: bool, action: String, index: int = 0) -> String:
	match action:
		"hour", "minute":
			if adult or night or not clock_powered:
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
			if not night:
				return "Товчлуур идэвхгүй байна."
			digits += str(index)
			if digits.length() == PIN.length():
				computer = digits == PIN
				digits = ""
				if not computer:
					return "Нууц код таарахгүй байна."
		"listen":
			if adult and computer:
				heard = true
		"note":
			if adult or music or index not in range(2):
				return ""
			if not heard:
				return "Бичлэг тоглоогүй байна."
			wrong_note = wrong_note or MELODY[notes] != index
			notes += 1
			if notes == MELODY.size():
				music = not wrong_note
				reset_phrase()
				if not music:
					return "Ая зөрлөө."
		"take_cross":
			if not adult and music:
				cross_taken = true
		"take_ring":
			if not adult and shelf_complete():
				ring_taken = true
		"insert_cross":
			if not cross_taken:
				return "X дүрс алга."
			cross_set = true
		"insert_ring":
			if not ring_taken:
				return "O дүрс алга."
			ring_set = true
		"book":
			if torch:
				return ""
			if not adult:
				if index not in range(8) or not shelf_complete() or not music:
					return ""
				raised_spine = index
				book = index % COLORS.size()
				return ""
			if not music:
				return "Ном гацчихаж."
			if index not in range(4):
				return ""
			if book == -1 or BOOK_LINK[book] != index:
				return "Ном сугарахгүй байна."
			elif BOOK_ORDER[locks] != index:
				return "Түгжээ тайлагдсангүй."
			else:
				locks += 1
				book = -1
				raised_spine = -1
				torch = locks == BOOK_ORDER.size()
		"torch":
			if adult and torch and not light:
				if battery_count() == 0:
					return "Гар чийдэн зайгүй байна."
				light = true
		"remember":
			if not adult and light:
				remembered = true
		"key":
			if box_open():
				key = true
	return ""
