extends RefCounted

const DIR := "res://assets/cars/vaz_21099/"
# Offsets are measured from the top left of the body, in body pixels.
# Add a PNG and one entry with a unique id. The mask is optional for unpainted parts.
const PARTS := [
	{"id": "front_stock", "name": "Штатный", "slot": "front", "png": DIR + "front.png", "offset": Vector2(1740, 448)},
	{"id": "rear_stock", "name": "Штатный", "slot": "rear", "png": DIR + "rear.png", "offset": Vector2(10, 448)},
	{"id": "front_sport", "name": "Спортивный", "slot": "front",
		"png": DIR + "sport_front.png", "mask": DIR + "sport_front_mask.png", "offset": Vector2(-121, -35)},
	{"id": "rear_sport", "name": "Спортивный", "slot": "rear",
		"png": DIR + "sport_rear.png", "mask": DIR + "sport_rear_mask.png", "offset": Vector2(-17, -34)},
	{"id": "skirt_sport", "name": "Спортивная", "slot": "skirt",
		"png": DIR + "sport_skirt.png", "mask": DIR + "sport_skirt_mask.png", "offset": Vector2(613, 585)},
]


const SEVEN := "res://assets/cars/vaz_2107/"
const CLASSIC := [
	{"id":"front_classic","name":"Штатный","slot":"front","png":"res://assets/cars/vaz_2107/front.png","offset":Vector2(1801,468)},
	{"id":"rear_classic","name":"Штатный","slot":"rear","png":"res://assets/cars/vaz_2107/rear.png","offset":Vector2(65,466)},
	{"id":"classic_front_sport","name":"Спортивный","slot":"front","png":SEVEN+"front_sport.svg",
		"mask":SEVEN+"front_sport_mask.svg","offset":Vector2(1798,461)},
	{"id":"classic_rear_sport","name":"Спортивный","slot":"rear","png":SEVEN+"rear_sport.svg",
		"mask":SEVEN+"rear_sport_mask.svg","offset":Vector2(53,459)},
	{"id":"classic_skirt_sport","name":"Спортивная","slot":"skirt","png":SEVEN+"skirt_sport.svg",
		"mask":SEVEN+"skirt_sport_mask.svg","offset":Vector2(683,562)}
]


static func options(slot: String, classic := false) -> Array:
	var choices := (CLASSIC if classic else PARTS).filter(func(part): return part.slot == slot and ResourceLoader.exists(part.png))
	var empty := {"id": "none", "name": "Снять", "slot": slot, "png": "", "offset": Vector2.ZERO}
	if slot == "skirt":
		empty.name = "Без накладки"
		choices.push_front(empty)
	else:
		choices.append(empty)
	return choices


static func lookup(slot: String, id: String, classic := false) -> Dictionary:
	for part in options(slot,classic):
		if part.id == id:
			return part
	return options(slot,classic)[0]
