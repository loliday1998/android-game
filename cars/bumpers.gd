extends RefCounted

const DIR := "res://assets/cars/vaz_21099/"
# Offsets are measured from the top left of the body, in body pixels.
# Add a PNG and one entry with a unique id. The mask is optional for unpainted parts.
const PARTS := [
	{"id": "front_stock", "name": "Штатный", "slot": "front", "png": DIR + "front.png", "offset": Vector2(1740, 451)},
	{"id": "rear_stock", "name": "Штатный", "slot": "rear", "png": DIR + "rear.png", "offset": Vector2(10, 451)},
	{"id": "front_sport", "name": "Спортивный", "slot": "front",
		"png": DIR + "sport_front.png", "mask": DIR + "sport_front_mask.png", "offset": Vector2(-119, -32), "mid":0.32},
	{"id": "rear_sport", "name": "Спортивный", "slot": "rear",
		"png": DIR + "sport_rear.png", "mask": DIR + "sport_rear_mask.png", "offset": Vector2(-13, -32), "mid":0.44},
	{"id": "skirt_sport", "name": "Спортивная", "slot": "skirt",
		"png": DIR + "sport_skirt.png", "mask": DIR + "sport_skirt_mask.png", "offset": Vector2(612, 582), "mid":0.44},
]


const SEVEN := "res://assets/cars/vaz_2107/"
const CLASSIC := [
	{"id":"front_classic","name":"Штатный","slot":"front","png":"res://assets/cars/vaz_2107/front.png","offset":Vector2(1801,463)},
	{"id":"rear_classic","name":"Штатный","slot":"rear","png":"res://assets/cars/vaz_2107/rear.png","offset":Vector2(65,458)},
	{"id":"classic_front_sport","name":"Спортивный","slot":"front","png":SEVEN+"front_sport.svg",
		"mask":SEVEN+"front_sport_mask.svg","offset":Vector2(1801,454)},
	{"id":"classic_rear_sport","name":"Спортивный","slot":"rear","png":SEVEN+"rear_sport.svg",
		"mask":SEVEN+"rear_sport_mask.svg","offset":Vector2(58,451)},
	{"id":"classic_skirt_sport","name":"Спортивная","slot":"skirt","png":SEVEN+"skirt_sport.svg",
		"mask":SEVEN+"skirt_sport_mask.svg","offset":Vector2(674,558)}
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
# For each sheet: atlas crop, destination for each style, paint midtone.
# The skirts have different end-cap margins even within a single car.
const FIT := {
	"front": ["front_bumper", Rect2(95,1,536,255), [
		Rect2(1744,458,300,177),Rect2(1744,458,300,177),Rect2(1744,458,300,179)],0.35],
	"rear": ["rear_bumper", Rect2(93,20,538,245), [
		Rect2(18,457,361,170),Rect2(18,457,361,174),Rect2(18,457,361,170)],0.38],
	"skirt": ["side_skirt", Rect2(10,48,400,69), [
		Rect2(607,562,911,94),Rect2(587,562,954,94),Rect2(606,563,912,93)],0.42],
	"front_arch": ["front_arch_flare", Rect2(24,80,376,190), [Rect2(1471,405,376,181)],0.46],
	"rear_arch": ["rear_arch_flare", Rect2(21,77,376,192), [Rect2(277,407,376,179)],0.46]
}
const CLASSIC_FIT := {
	"front": ["front_bumper", Rect2(54,32,624,201), [
		Rect2(1816,454,194,163),Rect2(1816,454,194,163),Rect2(1819,454,192,157)],0.43],
	"rear": ["rear_bumper", Rect2(221,53,372,203), [
		Rect2(54,454,277,156),Rect2(54,454,277,156),Rect2(54,454,277,156)],0.43],
	"skirt": ["side_skirt", Rect2(11,40,397,65), [
		Rect2(649,541,870,108),Rect2(646,541,873,106),Rect2(643,546,873,91)],0.54],
	"front_arch": ["front_arch_flare", Rect2(15,57,388,199), [Rect2(1481,381,380,192)],0.61],
	"rear_arch": ["rear_arch_flare", Rect2(25,60,371,196), [Rect2(313.5,394,371,192)],0.61]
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
			var dest: Rect2 = fit[2][i]
			var mask: int = {"front":2,"rear":3}.get(slot,1) if classic else 1
			result.append({"slot":slot,"id":car+"_"+file,"name":names[i],"png":png,
				"over_flare":classic and slot=="front" and i>0,
				"sheet_mask":mask,"mid":fit[3],
				"offset":dest.position,"scale":dest.size/fit[1].size,"crop":fit[1],
				"flip":classic and slot in ["front","rear"]})
	return result
