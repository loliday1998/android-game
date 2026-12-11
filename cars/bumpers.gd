extends RefCounted

const DIR := "res://assets/cars/vaz_21099/"
# Offsets are measured from the top left of the body, in body pixels.
# Add a PNG and one entry with a unique id. The garage cycles through the slot.
const PARTS := [
	{"id": "front_stock", "name": "Штатный", "slot": "front", "png": DIR + "front.png", "offset": Vector2(1740, 448)},
	{"id": "rear_stock", "name": "Штатный", "slot": "rear", "png": DIR + "rear.png", "offset": Vector2(10, 448)},
]


static func options(slot: String) -> Array:
	var choices := PARTS.filter(func(part): return part.slot == slot)
	choices.append({"id": "none", "name": "Снять", "slot": slot, "png": "", "offset": Vector2.ZERO})
	return choices


static func lookup(slot: String, id: String) -> Dictionary:
	for part in options(slot):
		if part.id == id:
			return part
	return options(slot)[0]
