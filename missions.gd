extends RefCounted

const Parts = preload("res://cars/parts.gd")
const Fleet = Parts.Fleet
const TASKS := {
	"stock": {"title":"На стоке", "distance":0, "car":Fleet.FIRST, "stock":true, "win":true, "bonus":300},
	"seven": {"title":"Первый выезд на семёрке", "distance":0, "car":Fleet.SEVEN, "bonus":250},
	"clean": {"title":"Чистые переключения", "distance":1, "max_cut":0.30, "bonus":450}
}
const INTERNALS := ["piston","rod","bearing","cam","head","spring"]


static func active(cfg: ConfigFile) -> String:
	var id: String = cfg.get_value("missions","active","")
	return id if TASKS.has(id) and not cfg.get_value("missions",id,false) else ""


static func requirement(task: Dictionary, setup: Dictionary, distance: int, names: Array) -> String:
	var needs := PackedStringArray()
	if task.has("car") and setup.car != task.car:
		needs.append(Fleet.CARS[task.car].title)
	if distance != task.distance:
		needs.append(names[task.distance])
	if task.get("stock",false) and setup.car == task.car:
		if setup.engine not in [Fleet.CARS[task.car].engine,"vaz_21083"]:
			needs.append("штатный двигатель")
		if setup.ids.turbo != "na":
			needs.append("снять турбину")
		for slot in INTERNALS:
			if setup.ids[slot] != Parts.stock_id(task.car,slot):
				needs.append(Parts.SLOTS[slot] + " (сток)")
				break
	return " · ".join(needs)


static func eligible(g) -> String:
	var id := active(g.records)
	if id.is_empty() or g.story.mode != g.Story.Mode.FREE:
		return ""
	return id if requirement(TASKS[id],g.player.motor.setup,g.selected,g.NAMES).is_empty() else ""


# Called by parking as part of the same save as the wallet and race record.
static func complete(cfg: ConfigFile, id: String, won: bool, longest_cut: float) -> int:
	if id.is_empty() or active(cfg) != id: return 0
	var task: Dictionary = TASKS[id]
	if task.get("win",false) and not won: return 0
	if task.has("max_cut") and longest_cut > task.max_cut + 0.000001: return 0
	cfg.set_value("missions",id,true)
	cfg.set_value("missions","active","")
	return task.bonus


static func select(g, id: String) -> void:
	var previous := active(g.records)
	g.records.set_value("missions","active",id)
	g.save_failed = g.records.save(g.save_path) != OK
	if g.save_failed: g.records.set_value("missions","active",previous)
	g.show_screen(g.Screen.MISSIONS)


static func controls(g) -> void:
	g.control("Назад",Rect2(12,6,95,60),"back",g.show_screen.bind(g.Screen.PARKING))
	var current := active(g.records)
	var y := 148
	for id in TASKS:
		var chosen: bool = current == id
		if not g.records.get_value("missions",id,false):
			var label := "Снять" if chosen else ("Принять" if current.is_empty() else "Сменить")
			g.control(label,Rect2(980,y,225,72),"choice",select.bind(g,"" if chosen else id),chosen)
		y += 173


static func draw(g) -> void:
	var current := active(g.records)
	var setup := Parts.snapshot(g.records)
	g.draw_texture_rect(g.parking.BG,Rect2(0,0,1280,720),false)
	g.draw_rect(Rect2(0,0,1280,720),Color("060d19cb"))
	g.Garage.title(g,"Задания",222,51,34)
	g.caption(Fleet.CARS[setup.car].title+"   •   "+g.NAMES[g.selected],1030,48,25,g.GOLD)
	var y := 105
	for id in TASKS:
		var task: Dictionary = TASKS[id]
		var done: bool = g.records.get_value("missions",id,false)
		var chosen: bool = current == id
		var need := requirement(task,setup,g.selected,g.NAMES)
		var color: Color = Color("72e3b2") if done else (g.GOLD if chosen else g.ICE)
		var box = g.panel(Color("24202af5") if chosen else Color("101b2af5"))
		box.border_color = color if chosen else Color("36445a")
		box.set_border_width_all(2)
		g.draw_style_box(box,Rect2(42,y,1196,157))
		g.caption(task.title,405,y+44,30)
		var condition := "Победа" if task.get("win",false) else "Финишировать"
		condition += "  •  "+g.NAMES[task.distance]
		if task.has("car"): condition += "  •  "+Fleet.CARS[task.car].title
		if task.get("stock",false): condition += "  •  Штатный мотор без турбо"
		if task.has("max_cut"): condition += ("  •  Отсечка до %.2f с подряд" % task.max_cut).replace(".",",")
		g.caption(condition,410,y+89,21)
		var state := "Выполнено" if done else ("Принято" if chosen else "Доступно")
		if not done and not need.is_empty(): state += "    •    Нужно   "+need
		g.caption(state,405,y+132,22,color)
		g.caption("+%d ₽" % task.bonus,850,y+89,31,g.GOLD)
		if done: g.caption("Получено",1092,y+89,25,color)
		y += 173
	var hint := "Снимите задание, чтобы ехать без него" if current else "Выберите одно задание или вернитесь к соперникам"
	g.caption("Не удалось сохранить выбор" if g.save_failed else hint,640,675,22,g.ICE)
