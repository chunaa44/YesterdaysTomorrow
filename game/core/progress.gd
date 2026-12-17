extends RefCounted
## Only failed interactions return a message. Success is visible in the room.
const TARGET_HOUR := 9
const TARGET_TICK := 6
const PIN := "5219"
const MELODY := [2, 0, 3, 1]
const COLORS := ["Улаан", "Шар", "Ногоон", "Цэнхэр"]
const BOOK_LINK := [2, 0, 3, 1]
const BOOK_ORDER := [1, 3, 0, 2]
const MISSING_BOOKS := {2: "case", 5: "desk_lower"}

var carried_books: Array[int] = []
var returned_books: Array[int] = []
var held_book := -1
var raised_spine := -1

var hour := 1
var tick := 3
var night := false
var reed := false
var battery := false
var digits := ""
var computer := false
var notes := 0
var music := false
var book := -1
var locks := 0
var torch := false
var light := false
var remembered := false
var lifted := false
var key := false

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
			if not adult or night:
				return "Цагийн зүү хөдлөхгүй байна."
			if action == "hour":
				hour = hour % 12 + 1
			else:
				tick = (tick + 1) % 12
			night = hour == TARGET_HOUR and tick == TARGET_TICK
		"reed":
			if not adult:
				reed = true
		"battery":
			if adult:
				battery = true
		"clear":
			if adult:
				digits = ""
		"digit":
			if not adult or not night or computer or index not in range(10):
				return ""
			digits += str(index)
			if digits.length() == PIN.length():
				computer = digits == PIN
				digits = ""
				if not computer:
					return "Нууц код таарахгүй байна."
		"note":
			if adult or not reed or not computer or music or index not in range(4):
				return ""
			if MELODY[notes] != index:
				notes = 0
				return "Ая зөрлөө."
			notes += 1
			music = notes == MELODY.size()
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
			if adult and torch:
				if not battery:
					return "Гар чийдэн зайгүй байна."
				light = true
		"remember":
			if not adult and light:
				remembered = true
		"lift":
			if not adult or not remembered:
				return "Ёроолын хавтан гацчихаж."
			lifted = true
		"key":
			if adult and lifted:
				key = true
	return ""

func melody_text() -> String:
	var names := PackedStringArray()
	for i in MELODY:
		names.append(COLORS[i])
	return "   ·   ".join(names)
