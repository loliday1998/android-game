extends RefCounted

# The flat layer array is always the paint order. Group headers only exist in the UI.
const Art = preload("res://vinyl/catalog.gd")


static func members(layers: Array, id: int) -> Array:
	var result := []
	for i in layers.size():
		if layers[i].get("group",0)==id:
			result.append(i)
	return result


static func prune(layers: Array, groups: Dictionary) -> void:
	for id in groups.keys():
		if members(layers,id).is_empty(): groups.erase(id)
	for layer in layers:
		if not groups.has(layer.get("group",0)): layer.erase("group")


static func next_id(groups: Dictionary) -> int:
	var id := 1
	while groups.has(id): id += 1
	return id


static func rows(layers: Array, groups: Dictionary, multi: bool) -> Array:
	# Positive/zero entries are layer indices. Negative entries are headers.
	var result := []
	for index in range(layers.size()-1,-1,-1):
		var id: int = layers[index].get("group",0)
		if multi or id==0:
			result.append(index)
		elif not result.has(-id):
			result.append(-id)
			if not groups[id].folded:
				var children := members(layers,id)
				children.reverse()
				result.append_array(children)
	return result


# Bounds in the group's rotated frame keep the pivot stable as it turns.
static func bounds(layers: Array, id: int, angle: float) -> Rect2:
	var rect := Rect2()
	var first := true
	for i in members(layers,id):
		var layer: Dictionary = layers[i]
		var half := Art.texture(layer.id).get_size()/2.0
		var pose := Art.transform(layer).rotated(-angle)
		for corner in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
			var p: Vector2 = pose*(corner*half)
			if first: rect = Rect2(p,Vector2.ZERO)
			else: rect = rect.expand(p)
			first = false
	return rect


static func center(layers: Array, id: int, group: Dictionary) -> Vector2:
	var angle := deg_to_rad(group.angle)
	return bounds(layers,id,angle).get_center().rotated(angle)


static func transform(layers: Array, id: int, group: Dictionary, before: Dictionary) -> void:
	# Always work from the start of the slider gesture, never rounded intermediate values.
	var source: Dictionary = before.groups[id]
	var pivot := center(before.layers,id,source)
	var ratio: float = float(group.size)/source.size
	var delta: int = group.angle-source.angle
	for i in members(layers,id):
		var src: Dictionary = before.layers[i]
		layers[i].pos = pivot+(src.pos-pivot).rotated(deg_to_rad(delta))*ratio
		layers[i].angle = wrapi(src.angle+delta,-180,180)
		layers[i].size = src.size*ratio
