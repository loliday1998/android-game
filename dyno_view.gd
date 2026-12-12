extends RefCounted

const W = preload("res://workshop.gd")
const D = W.D
const P = W.P
const V = W.V
const COLORS := [W.GOLD,W.ICE,Color("d89bff")]
var gear := 4
var message := ""
var reference := {}
var last := {}
var sensors := false


func toggle(g) -> void:
	sensors = not sensors
	g.show_screen(g.Screen.TECH)


func key(prefix: String) -> String:
	return prefix + str(gear)


func choose(g, number: int) -> void:
	gear = number
	message = ""
	g.show_screen(g.Screen.TECH)


func measure(g, stock: bool) -> void:
	var cfg = ConfigFile.new()
	cfg.parse(g.records.encode_to_text())
	var run := D.pull(P.snapshot(P.Fleet.stock(P.Fleet.active(cfg)) if stock else cfg),gear)
	run.zones = D.recommend(run.setup)
	cfg.set_value(P.Fleet.section(cfg,"dyno"),key("stock" if stock else "last"),run)
	if cfg.save(g.save_path) == OK:
		g.records = cfg
		message = "Сток сохранён" if stock else "Замер сохранён"
	else:
		message = "Ошибка сохранения"
	g.show_screen(g.Screen.TECH)


func controls(g) -> void:
	reference = g.records.get_value(P.Fleet.section(g.records,"dyno"),key("stock"),{})
	last = g.records.get_value(P.Fleet.section(g.records,"dyno"),key("last"),{})
	g.control("Настройки ЭБУ",Rect2(21,92,247,54),"tab",g.show_screen.bind(g.Screen.CAL))
	g.control("График" if sensors else "Датчики",Rect2(282,92,220,54),"tab",toggle.bind(g))
	for i in 5:
		g.control(str(i+1),Rect2(24+i*97,408,89,61),"tab",choose.bind(g,i+1),gear==i+1)
	g.control("Замер стока",Rect2(23,497,479,72),"choice",measure.bind(g,true))
	g.control("Начать замер",Rect2(23,586,479,81),"action",measure.bind(g,false))


func draw(g) -> void:
	W.frame(g,526,279)
	g.draw_style_box(g.panel(W.PANEL),Rect2(536,84,730,622))
	for name in ["FrontWheel","RearWheel"]:
		var x: float = g.vehicle.get_node(name).global_position.x
		g.draw_rect(Rect2(x-54,305,108,24),Color("0f1115"))
		for dx in [-22,22]:
			var center := Vector2(x+dx,313)
			g.draw_circle(center,17,Color("15171b"))
			g.draw_circle(center,14,Color("808790"))
			g.draw_circle(center,10,Color("353b43"))
			g.draw_circle(center,4,W.GOLD)
	V.title(g,"Передача стенда",263,389,25)
	g.caption(message,263,699,20,W.SOFT)
	if last.is_empty() and reference.is_empty():
		V.title(g,"Дино-стенд",900,309,39,W.GOLD)
		g.caption("Сохраните заводскую кривую кнопкой «Замер стока».",900,378,22)
		g.caption("«Начать замер» проверит установленный комплект.",900,416,22)
		g.caption("От 1 500 об/мин    •    600 об/мин в секунду",900,519,21,W.SOFT)
		return
	var run: Dictionary = last if not last.is_empty() else reference
	if sensors and run.samples[0].size()>=6:
		draw_sensors(g,run)
		return
	var overlay := not last.is_empty() and not reference.is_empty()
	var turbo: bool = run.setup.target > 0
	var label := "Турбо" if turbo else "Атмо"
	if last.is_empty(): label = "Сток"
	V.title(g,("Сток / " if overlay else "")+label,700,132,31,W.GOLD)
	g.caption("Пунктир — сток" if overlay else "Передача %d" % gear,1110,128,20,W.SOFT)
	var stale: bool = not last.is_empty() and not same_setup(run.setup,P.snapshot(g.records))
	g.caption("Прошлый замер • конфигурация изменилась" if stale else "Мощность на колёсах  /  момент приведён к коленвалу",900,170,21,Color.CORAL if stale else W.SOFT)
	plot(g,run,overlay,false)
	if turbo:
		plot(g,run,false,true)
	for i in (3 if turbo else 2):
		var peak: Vector2 = run.peaks[i]
		var x := 664+i*235
		var units := ["л.с.","Н·м","бар"]
		V.title(g,("%.2f " if i==2 else "%.1f ") % peak.y + units[i],x,634,26,COLORS[i])
		g.caption("%d об/мин" % peak.x,x,669,20,W.SOFT)


func same_setup(a: Dictionary,b: Dictionary) -> bool:
	if a.get("settings",{})!=b.settings: return false
	if a.get("limit",6300)!=b.limit or a.get("lamp",0)!=b.lamp: return false
	if a.ids != b.ids or a.engine != b.engine or a.tyres != b.tyres or not is_equal_approx(a.target,b.target):
		return false
	for i in 6:
		if not is_equal_approx(a.ratios[i],b.ratios[i]): return false
	return true


func plot(g, run: Dictionary, overlay: bool, pressure: bool) -> void:
	var turbo: bool = run.setup.target > 0
	var y := 451 if pressure else 205
	var height := 85 if pressure else (212 if turbo else 331)
	var ticks := 2 if pressure else 4
	var maximum := 1.2 if pressure else 240.0
	for i in range(ticks+1):
		var pos := y+height*i/float(ticks)
		g.draw_line(Vector2(620,pos),Vector2(1220,pos),Color("414650"),1)
		g.caption(("%.1f" if pressure else "%d") % (maximum*(1.0-i/float(ticks))),580,pos+6,17,W.SOFT)
	for i in range(7):
		var x := 620+i*100
		g.draw_line(Vector2(x,y),Vector2(x,y+height),Color("383e47"),1)
		if pressure or not turbo:
			g.caption(str(D.FIRST+i*950),x,562,17,W.SOFT)
	if pressure or not turbo:
		var cut: int = run.setup.get("limit",6300)
		var hint: int = run.setup.get("lamp",0)
		if hint==0 and gear<5 and run.has("zones"): hint = run.zones[gear-1]
		var label := "Отсечка %d" % cut
		for point in [cut,hint]:
			if point<1500 or (point==hint and gear==5): continue
			var x: float = 620+(point-1500)/9.5
			g.draw_line(Vector2(x,200),Vector2(x,535),Color.CORAL if point==cut else Color.GREEN,2)
		if hint and gear<5: label += "    •    Подсказка %d" % hint
		g.caption(label+" об/мин",920,586,18,W.SOFT)
	for series in ([2] if pressure else [0,1]):
		for base in ([true,false] if overlay else [false]):
			var rows: Array = reference.samples if base else run.samples
			var points := PackedVector2Array()
			for i in rows.size():
				points.append(Vector2(620+600.0*i/57.0,y+height*(1.0-rows[i][series]/maximum)))
			if base:
				for i in range(0,points.size()-1,2):
					g.draw_line(points[i],points[i+1],Color(COLORS[series],0.65),2,true)
			else:
				g.draw_polyline(points,COLORS[series],3,true)


func draw_sensors(g,run: Dictionary) -> void:
	V.title(g,"Датчики  /  %d-я передача" % gear,900,138,28,W.GOLD)
	var colors := [W.GOLD,W.ICE,Color("d89bff"),Color("fa916e")]
	var labels := ["Наддув, бар","Цель λ","Факт λ","Впуск, °C"]
	for j in 4:
		var y := 171+j*112
		var points := PackedVector2Array()
		var peak := 0.0
		for i in run.samples.size():
			var v: float = run.samples[i][2+j]
			peak = maxf(peak,v)
			var f: float = v/110 if j==3 else (v/1.2 if j==0 else (v-0.6)/1.0)
			points.append(Vector2(752+492*i/57.0,y+94-90*clampf(f,0,1)))
		g.draw_rect(Rect2(752,y,492,96),Color("12151b"))
		g.draw_polyline(points,colors[j],3,true)
		g.caption(labels[j],646,y+38,21,colors[j])
		g.caption("Макс. %.2f" % peak,646,y+74,18)
	for i in 5: g.caption(str(1500+1425*i),752+i*123,638,16,W.SOFT)
	g.caption("об/мин   •   "+", ".join(run.warnings) if run.get("warnings",[]) else "Обороты двигателя, об/мин",900,676,18,W.GOLD)
