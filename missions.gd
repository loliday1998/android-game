extends RefCounted

const Progress = preload("res://progress.gd")
const MINT := Color("72e3b2")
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


static func switch_tab(g, index: int) -> void:
	g.progress.tab = index
	g.show_screen(g.Screen.MISSIONS)


static func controls(g) -> void:
	var labels := ["Заезды","Ежедневные","Миссии"]
	for i in labels.size():
		g.control(labels[i],Rect2(338+i*204,8,194,61),"tab",switch_tab.bind(g,i),g.progress.tab==i)
	g.control("Назад",Rect2(12,6,95,60),"back",g.show_screen.bind(g.Screen.PARKING))
	if g.progress.tab:
		goals(g,true)
		return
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
	if g.progress.tab:
		g.caption("Баланс   %d ₽" % g.Tyres.balance(g.records),1100,49,26,g.GOLD)
		goals(g,false)
		return
	g.caption(Fleet.CARS[setup.car].title+"   •   "+g.NAMES[g.selected],1104,48,21,g.GOLD)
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


static func card(g, rect: Rect2, accent: Color, lit: bool) -> void:
	var style = g.panel(Color("30251af5") if lit else Color("101b2af5"))
	style.border_color = accent
	style.set_border_width_all(2)
	g.draw_style_box(style,rect)


static func goals(g, buttons: bool) -> void:
	var daily: bool = g.progress.tab==1
	var section := "daily" if daily else "career"
	var tasks := Progress.DAILY if daily else Progress.CAREER
	var date: String = g.progress.shown_day
	var cfg: ConfigFile = g.records
	var y := 104
	for id in tasks:
		var task: Dictionary = tasks[id]
		var ready := Progress.payable(cfg,section,id,date)>0
		if buttons:
			if ready:
				g.control("Забрать",Rect2(972,y+40,222,75),"action",
					g.progress.claim.bind(g,section,id,date))
		else:
			var paid: bool = cfg.get_value(section,id+"_paid",false)
			var n := Progress.count(cfg,section,id)
			var accent: Color = g.GOLD if ready else (MINT if paid else Color("37495e"))
			card(g,Rect2(42,y,1196,156),accent,ready)
			var goal: String = task.goal
			if id=="route": goal = goal % g.NAMES[Progress.route(Progress.day(cfg))]
			g.Garage.title(g,task.name,326,y+48,30)
			g.caption(goal,326,y+89,23,g.ICE)
			g.draw_rect(Rect2(113,y+119,426,8),Color("354152"))
			g.draw_rect(Rect2(113,y+119,426.0*n/task.target,8),MINT if paid else g.GOLD)
			g.caption("%d / %d" % [n,task.target],642,y+89,28)
			g.Garage.title(g,"+%d ₽" % task.pay,837,y+89,32,g.GOLD)
			if not ready: g.caption("Получено" if paid else "В процессе",1083,y+88,24,MINT if paid else g.ICE)
		y += 173
	if buttons: return
	var hint := "Заберите премии до полуночи по местному времени" if daily else "Постоянные цели  •  Учитываются обычные заезды с парковки"
	if daily and date < Progress.day(cfg): hint = "Проверьте дату устройства. Ежедневные задания приостановлены."
	g.caption("Не удалось сохранить прогресс" if g.save_failed else hint,640,675,22,g.ICE)


static func reward_controls(g) -> void:
	g.control("Назад",Rect2(12,6,95,60),"back",g.show_screen.bind(g.Screen.GARAGE_VIEW))
	var date: String = g.progress.shown_day
	var ready := Progress.available(g.records,date)
	g.control("Забрать" if ready else "Недоступно",Rect2(464,542,352,82),"action",
		g.progress.claim.bind(g,"login","",date)).disabled = not ready


static func draw_rewards(g) -> void:
	var cfg: ConfigFile = g.records
	var date: String = g.progress.shown_day
	var ready := Progress.available(cfg,date)
	var taken: bool = cfg.get_value("login","last","")==date
	var current := posmod(Progress.position(cfg)-int(taken),Progress.PRIZES.size())
	g.draw_texture_rect(g.Garage.NIGHT,Rect2(0,0,1280,720),false)
	g.draw_rect(Rect2(0,0,1280,720),Color("060d19bd"))
	g.draw_rect(Rect2(0,0,1280,76),Color("0c1019ef"))
	g.Garage.title(g,"Ежедневная награда",321,51,34)
	g.caption("Баланс   %d ₽" % g.Tyres.balance(cfg),1110,49,26,g.GOLD)
	g.Garage.title(g,"День %d из 7" % (current+1),640,161,45)
	for i in Progress.PRIZES.size():
		var x := 124+172*i
		var amount: int = Progress.PRIZES[i]
		var paid := i < current or (i==current and taken)
		var lit := i==current and ready
		var accent: Color = MINT if paid else (g.GOLD if lit else Color("435167"))
		card(g,Rect2(x-78,214,156,266),accent,lit)
		g.caption("ДЕНЬ %d" % (i+1),x,258,21,g.GOLD if lit else g.ICE)
		var center := Vector2(x,327)
		g.draw_circle(center,40,Color("713811"))
		g.draw_circle(center-Vector2(0,3),39,Color("ffbc50"))
		g.draw_arc(center-Vector2(0,3),32,0,TAU,64,Color("c36b15"),3,true)
		g.Garage.title(g,"₽",x,338,40,Color("713811"))
		g.Garage.title(g,"+%d" % amount,x,414,32)
		g.caption("Получено" if paid else ("Сегодня" if lit else "Впереди"),x,454,19,accent if paid or lit else g.ICE)
	var hint := "Пропуск дня не сбрасывает прогресс. После седьмого приза цикл начнётся заново."
	if taken: hint = "Сегодня приз уже получен. Следующий доступен после полуночи."
	if date < Progress.day(cfg): hint = "Проверьте дату устройства. Последняя игровая дата — "+Progress.day(cfg)
	g.caption("Не удалось сохранить награду" if g.save_failed else hint,640,681,22,g.ICE)
