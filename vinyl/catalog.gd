extends RefCounted

const LIMIT := 100
const CANVAS := Vector2i(2048,720)
const GROUPS := ["Полосы","Линии","Фигуры","Звёзды","Цифры","Рамки","Узоры"]
const TYPES := ["stripe","line","shape","star","digit","plate","race"]
const COUNTS := [20,15,20,10,10,10,15]
static var textures := {}


static func code(group: int, index: int) -> String:
	return TYPES[group]+"_"+str(index)


static func texture(id: String) -> Texture2D:
	if not textures.has(id):
		var group := TYPES.find(id.get_slice("_",0))
		var number := id.get_slice("_",1).to_int()
		if group < 0 or number < 0 or number >= COUNTS[group] or code(group,number)!=id:
			return null
		textures[id] = load("res://assets/vinyl/"+id+".svg")
	return textures[id]


static func layer(id: String) -> Dictionary:
	return {"id":id,"pos":Vector2(1030,480),"angle":0,"size":100,
		"flip":false,"color":Color.WHITE,"opacity":100,"visible":true}


static func read(cfg: ConfigFile, car: String) -> Array:
	var result := []
	var rows = cfg.get_value(car,"vinyl",[])
	if rows is Array:
		for item in rows:
			if item is Dictionary and texture(str(item.get("id",""))) != null:
				result.append(item.duplicate())
				if result.size()==LIMIT: break
	return result


static func transform(item: Dictionary) -> Transform2D:
	return Transform2D(deg_to_rad(item.angle),item.pos).scaled_local(
		Vector2(-1 if item.flip else 1,1)*item.size/100.0)
