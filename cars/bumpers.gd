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
	choices.append_array(additions(slot,classic))
	var empty := {"id": "none", "name": "Снять", "slot": slot, "png": "", "offset": Vector2.ZERO}
	if slot.ends_with("_arch"):
		choices.push_front(empty)
	elif slot == "skirt":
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


# Local sheet crops include a transparent margin. The destination rectangles
# are in body space before suspension movement and the Classic's rake.
const STYLES := ["oem_plus","rally","street"]
const FIT := {
	"front": ["front_bumper", Rect2(95,1,536,255), Rect2(1740,457,306,173)],
	"rear": ["rear_bumper", Rect2(93,20,538,245), Rect2(20,461,358,165)],
	"skirt": ["side_skirt", Rect2(10,48,400,69), Rect2(605,565,921,91)],
	"front_arch": ["front_arch_flare", Rect2(24,80,376,190), Rect2(1471,405,376,181)],
	"rear_arch": ["rear_arch_flare", Rect2(21,77,376,192), Rect2(277,405,376,181)]
}
const CLASSIC_FIT := {
	"front": ["front_bumper", Rect2(54,32,624,201), Rect2(1820,456,184,151)],
	"rear": ["rear_bumper", Rect2(221,53,372,203), Rect2(54,464,290,150)],
	"skirt": ["side_skirt", Rect2(11,40,397,65), Rect2(662,545,847,94)],
	"front_arch": ["front_arch_flare", Rect2(15,57,388,199), Rect2(1477,381,388,192)],
	"rear_arch": ["rear_arch_flare", Rect2(25,60,371,196), Rect2(313.5,394,371,192)]
}


static func additions(slot: String, classic: bool) -> Array:
	var result := []
	var car := "vaz_2107" if classic else "vaz_21099"
	var fit: Array = (CLASSIC_FIT if classic else FIT)[slot]
	var arch := slot.ends_with("_arch")
	var names := ["Расширитель"] if arch else (["OEM+", "Раллийная","Уличная"] if slot=="skirt" else ["OEM+","Раллийный","Уличный"])
	for i in names.size():
		var file: String = fit[0] if arch else fit[0]+"_"+STYLES[i]
		var png := "res://assets/kits/%s/%s.png" % [car,file]
		if ResourceLoader.exists(png):
			result.append({"slot":slot,"id":car+"_"+file,"name":names[i],"png":png,
				"offset":fit[2].position,"scale":fit[2].size/fit[1].size,"crop":fit[1],
				"flip":classic and slot in ["front","rear"]})
	return result
