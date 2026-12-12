extends RefCounted

const P = preload("res://cars/parts.gd")
const Fleet = P.Fleet
const SECTION := "control_runs"
const TRACK := "strip-v1"
const CONDITIONS := {"air_c":25.0, "countdown_s":3.0, "track":TRACK}
var current := {}
var basis := {}
var page := 0
var note := ""
var pinned := false
var pending := {}
var details := []


static func key(car: String, index: int) -> String:
	return car+"_"+str(index)


static func saved(g, index: int) -> Dictionary:
	var car := Fleet.active(g.records)
	var run: Dictionary = g.records.get_value(SECTION,key(car,index),{})
	if index>=0 and index<g.LENGTHS.size() and not run.is_empty() and run.setup.car==car and run.conditions==CONDITIONS and run.distance==g.LENGTHS[index]:
		return run
	return {}


func remember(g) -> bool:
	if current.is_empty() or not current.has("result"): return false
	var cfg := ConfigFile.new()
	cfg.parse(g.records.encode_to_text())
	cfg.set_value(SECTION,key(current.setup.car,current.index),current.duplicate(true))
	cfg.set_value(SECTION,current.setup.car,current.index)
	if cfg.save(g.save_path)!=OK:
		note = "Ошибка сохранения"
		g.show_screen(g.Screen.RESULT)
		return false
	g.records = cfg
	pending.erase(current.setup.car)
	pinned = true
	note = "Основа сохранена"
	g.show_screen(g.Screen.RESULT)
	return true


func tune(g) -> void:
	# A one-off tuning session must not overwrite an explicitly pinned result.
	pending[current.setup.car] = current if basis.is_empty() or pinned else basis
	g.show_screen(g.Screen.GARAGE_VIEW)


func repeat_run(g, run: Dictionary) -> void:
	if run.is_empty() or Fleet.active(g.records)!=run.setup.car: return
	var index: int = run.index
	g.selected = index
	g.parking.rank = run.rank
	g.start(run)


func start(g, opponent: ConfigFile, reference: Dictionary) -> void:
	pinned = false
	basis = reference
	note = ""
	page = 0
	current = {}
	if g.story.mode!=g.Story.Mode.FREE: return
	if not basis.is_empty():
		g.player.motor.coolant = basis.temp
		g.player.road_grip = basis.surface
		g.bot.motor.coolant = basis.bot_temp
	current = {"setup":g.player.motor.setup.duplicate(true),"temp":g.player.motor.coolant,
		"index":g.selected,"distance":g.distance,"surface":g.player.road_grip,
		"appearance":appearance(g),
		"conditions":CONDITIONS,"rank":g.parking.rank,"ai":g.ai.duplicate(true),
		"opponent":opponent.encode_to_text(),"bot_temp":g.bot.motor.coolant}


static func appearance(g) -> Dictionary:
	var v = g.vehicle
	var look := {"Покраска":g.COLORS[v.paint],"Диски":v.RIMS[v.rim],"Тонировка":"%d%%" % v.darkness,
		"Перед":"%d мм" % v.heights.front,"Зад":"%d мм" % v.heights.rear}
	var slots := {"front":"Передний бампер","rear":"Задний бампер","skirt":"Порог",
		"front_arch":"Передняя арка","rear_arch":"Задняя арка"}
	for slot in slots: look[slots[slot]] = v.equipped[slot].name
	look.vinyl = g.records.get_value(v.model,"vinyl",[]).duplicate(true)
	return look


static func result(r, logbook) -> Dictionary:
	var split: float = r.split-r.reaction
	return {"reaction":r.reaction,"split":split,"net":r.finish-r.reaction,
		"elapsed":r.finish,"speed":r.speed*3.6,"spin":r.launch_spin,"cut":r.cut_seconds,
		"boost":r.peak_boost,"force":r.launch_impulse/split,"clutch":r.peak_clutch,
		"temp":r.peak_temperature,"hot":r.protected_seconds,"changes":logbook.changes.duplicate(true)}


func finish(g) -> void:
	current.result = result(g.player,g.logbook)
	current.rival_time = g.bot.finish
	if not basis.is_empty(): summarize()


func summarize() -> void:
	details = differences(basis.setup,current.setup)
	if basis.has("appearance"):
		for k in current.appearance:
			if current.appearance[k]!=basis.appearance[k]:
				details.append("Изменён винил" if k=="vinyl" else "%s    %s → %s" % [k,basis.appearance[k],current.appearance[k]])
	var a: Dictionary = basis.result
	var b: Dictionary = current.result
	if absf(b.spin-a.spin)>=0.01:
		details.append("Пробуксовка до 18,3 м    %.2f → %.2f м" % [a.spin,b.spin])
	if absf(b.cut-a.cut)>=0.001:
		details.append("Время на отсечке    %.3f → %.3f с" % [a.cut,b.cut])
	if a.hot or b.hot:
		details.append("Защита от перегрева    %.3f → %.3f с" % [a.hot,b.hot])
	details.append("Средняя тяга до 18,3 м    %.0f → %.0f Н" % [a.force,b.force])
	details.append("Пиковый наддув    %.2f → %.2f бар" % [a.boost,b.boost])
	details.append("Пик скольжения сцепления    %.0f → %.0f об/мин" % [a.clutch,b.clutch])
	if not (a.hot or b.hot): details.append("Ограничение мощности по температуре не срабатывало")
	details.append("Пик температуры ОЖ    %.1f → %.1f °C" % [a.temp,b.temp])
	for k in 2:
		var run: Dictionary = [basis,current][k]
		for shift in run.result.changes:
			var end := str(roundi(shift[3])) if shift[3] else "финиш"
			details.append("%s   %d → %d    %.0f → %s об/мин    •    %.1f м" % [
				"Было" if k==0 else "Стало",shift[0],shift[1],shift[2],end,shift[4]])


static func values(s: Dictionary) -> Dictionary:
	var tags := {"Двигатель":s.engine,"Шины":P.Tyres.SETS[s.tyres].title}
	for slot in P.SLOTS: tags[P.SLOTS[slot]] = P.ITEMS[slot][s.ids[slot]].title
	for i in 6:
		tags["Главная пара" if i==5 else "Передача %d" % (i+1)] = ("%.2f" if i==5 else "%.3f") % s.ratios[i]
	var t: Dictionary = s.settings
	tags["Отсечка"] = "%d об/мин" % s.limit
	tags["Лампа"] = "%d об/мин" % s.lamp if s.lamp else "авто"
	tags["Старт"] = "%d об/мин" % minf(t.get("launch",0),s.limit) if t.get("launch",0) else "без лимита"
	tags["Замыкание сцепления"] = "%.2f с" % t.get("engage",0)
	tags["Цель наддува"] = "%.2f бар" % s.target
	if s.ids.feed=="carb":
		tags["Топливный жиклёр"] = "%d" % t.get("fuel",110)
		tags["Воздушный жиклёр"] = "%d" % t.get("air",155)
		if s.ids.spark=="electronic": tags["Коррекция угла"] = "%d°" % t.get("trim",0)
	if s.ids.ecu=="pro_ecu":
		for i in 2:
			for j in 3:
				var cell := "%d об/мин • %d%%" % [1500+j*2250,50+50*i]
				tags["λ "+cell] = "%.2f" % t.get("mix%d%d" % [i,j],0.90)
				tags["Угол "+cell] = "%d°" % t.get("angle%d%d" % [i,j],0)
		if s.target:
			for i in range(1,6):
				tags["Наддув на %d-й" % i] = "%.2f бар" % t.get(s.ids.turbo+"_gear"+str(i),s.target)
	return tags


static func differences(before: Dictionary, after: Dictionary) -> Array:
	var a := values(before)
	var b := values(after)
	var lines := []
	for label in b:
		if a.get(label)!=b[label]:
			lines.append(("%s    %s → %s" % [label,a.get(label,"—"),b[label]]).replace(".",","))
	for label in a:
		if not b.has(label): lines.append("%s    %s → —" % [label,a[label]])
	if lines.is_empty(): lines.append("Техническая сборка не менялась")
	return lines


func garage(g) -> void:
	var car := Fleet.active(g.records)
	var i: int = g.records.get_value(SECTION,car,-1)
	var run: Dictionary = pending.get(car,saved(g,i))
	if run.is_empty(): return
	g.control("Повторить   •   %s   •   %s" % [run.ai.name,g.NAMES[run.index]],Rect2(382,516,516,66),"reset",repeat_run.bind(g,run))


func result_buttons(g) -> void:
	g.control("Сток / сборка",Rect2(142,75,240,61),"choice",g.show_screen.bind(g.Screen.PROBE))
	var label := note if note else "Взять за основу"
	g.control(label,Rect2(160,600,270,62),"choice",remember.bind(g),not note.is_empty())
	g.control("Настроить и повторить",Rect2(445,600,375,62),"reset",tune.bind(g))
	g.control("Телеметрия",Rect2(835,600,275,62),"tab",g.show_screen.bind(g.Screen.LOG))
	if not basis.is_empty():
		g.control("Было / Стало",Rect2(900,75,240,61),"choice",g.show_screen.bind(g.Screen.REVIEW))


func turn(g, direction: int) -> void:
	if details.is_empty(): return
	page = posmod(page+direction,ceili(details.size()/3.0))
	g.queue_redraw()


func controls(g) -> void:
	g.control("К результатам",Rect2(26,16,243,58),"tab",g.show_screen.bind(g.Screen.RESULT))
	g.control("Настроить и повторить",Rect2(897,16,354,58),"reset",tune.bind(g))
	for d in [-1,1]:
		g.control("‹" if d<0 else "›",Rect2(1020 if d<0 else 1150,531,80,86),"arrow",turn.bind(g,d))


func draw(g) -> void:
	table(g,false)


func table(g, probe: bool) -> void:
	g.draw_texture_rect(g.parking.BG,Rect2(0,0,1280,720),false)
	g.draw_rect(Rect2(0,0,1280,720),Color("060d19dc"))
	g.Garage.title(g,"Сток / Моя настройка" if probe else "Было / Стало",610,58,36,g.GOLD)
	if probe:
		g.caption("Полный газ • по лампе",1080,53,21,g.ICE)
	g.caption("%s    •    %s    •    %s    •    ОЖ на старте %.1f °C    •    Покрытие Л / П   %.0f / %.0f%%" % [
		Fleet.CARS[current.setup.car].title,g.NAMES[current.index],"Симуляция" if probe else current.ai.name,current.temp,
		current.surface.x*100,current.surface.y*100],640,118,22)
	g.draw_style_box(g.panel(Color("101d2eee")),Rect2(34,143,1212,307))
	for i in 4:
		g.caption(["Показатель","Сток" if probe else "Было","Моя настройка" if probe else "Стало","Разница"][i],[229,534,793,1086][i],184,22,g.ICE)
	var labels := ["Реакция, с","18,3 м без реакции, с","Далее до финиша, с","Чистое время, с","На финише, км/ч"]
	for i in 5:
		var y := 235+48*i
		if i==3: g.draw_style_box(g.panel(Color("29364a")),Rect2(47,y-34,1186,45))
		var a: float = metric(basis.result,i)
		var b: float = metric(current.result,i)
		var fmt := "%.1f" if i==4 else "%.3f"
		var delta := snappedf(b-a,0.1 if i==4 else 0.001)
		var good := delta>0 if i==4 else delta<0
		g.caption(labels[i],229,y,23)
		g.caption(fmt % a,534,y,26)
		g.caption(fmt % b,793,y,26)
		g.caption(("+" if delta>0 else "")+fmt % delta,1086,y,26,Color.WHITE if not delta else (Color("64e8aa") if good else Color("ff8479")))
	g.draw_style_box(g.panel(Color("121b2af5")),Rect2(34,466,1212,223))
	if probe:
		g.caption("По одному изменению на копии   •   минус означает быстрее",464,508,23,g.GOLD)
	else:
		g.Garage.title(g,"Сборка и телеметрия",229,508,25,g.GOLD)
	g.caption("%d / %d" % [page+1,ceili(details.size()/3.0)],1126,507,21,g.ICE)
	for i in 3:
		if page*3+i<details.size():
			g.draw_string(ThemeDB.fallback_font,Vector2(70,557+i*46),details[page*3+i],HORIZONTAL_ALIGNMENT_LEFT,934,23)


static func metric(r: Dictionary, i: int) -> float:
	return [r.reaction,r.split,r.net-r.split,r.net,r.speed][i]
