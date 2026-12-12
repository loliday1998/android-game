extends RefCounted

const P = preload("res://cars/parts.gd")
const V = preload("res://garage_view.gd")
var rows := []
var message := ""
var page := "Мотор"


func switch_tab(g, name: String) -> void:
	page = name
	g.show_screen(g.Screen.CAL)


func add(key: String, title: String, unit: String, low: float, high: float, step: float, value: float) -> void:
	rows.append([key,title,unit,low,high,step,value])


func change(g, row: Array, dir: int) -> void:
	var cfg := ConfigFile.new()
	cfg.parse(g.records.encode_to_text())
	var value := clampf(snappedf(row[6]+dir*row[5],row[5]),row[3],row[4])
	if row[0]=="launch" and value<1200: value = 1200 if dir>0 else 0
	if row[0]=="lamp" and value<2500: value = 2500 if dir>0 else 0
	cfg.set_value(P.Fleet.section(cfg,"setup"),row[0],value)
	if cfg.save(g.save_path)==OK:
		g.records = cfg
	else: message = "Ошибка сохранения"
	g.show_screen(g.Screen.CAL)


func controls(g) -> void:
	var s := P.snapshot(g.records)
	rows.clear()
	message = ""
	g.control("Назад",Rect2(15,9,90,62),"back",g.show_screen.bind(g.Screen.TECH))
	var pages := ["Мотор"]
	var t: Dictionary = s.settings
	if s.ids.feed=="carb": pages.append("Карбюратор")
	elif s.ids.ecu=="pro_ecu":
		pages.append_array(["Смесь λ","Зажигание"])
		if s.target>0: pages.append("Наддув")
	pages.append("Старт")
	if page not in pages: page = pages[0]
	for i in pages.size():
		g.control(pages[i],Rect2(55+i*233,90,225,62),"tab",switch_tab.bind(g,pages[i]),page==pages[i])
	match page:
		"Старт":
			add("launch","Предел на старте","об/мин",0,s.limit,100,t.get("launch",0))
			add("engage","Замыкание сцепления","с",0,1.5,0.05,t.get("engage",0))
			add("patch","Сцепление слева","%",25,100,5,t.get("patch",100))
			if s.target>0 and s.ids.ecu=="pro_ecu":
				var key: String = s.ids.turbo+"_gear1"
				add(key,"Наддув на первой","бар",0,P.ITEMS.turbo[s.ids.turbo].max_bar,0.05,t.get(key,s.target))
			message = "Справа 100%   •   0 об/мин — без стартового ограничителя"
		"Мотор":
			if s.ids.ecu=="pro_ecu":
				add("limit","Отсечка","об/мин",4500,s.ceiling,100,s.limit)
				message = "Предел сборки %d об/мин" % s.ceiling
			else:
				message = "Для отсечки и карт нужен впрыск и программируемый ЭБУ"
			add("lamp","Лампа переключения","об/мин",0,s.limit-100,100,s.lamp)
		"Карбюратор":
			add("fuel","Топливный жиклёр","0,01 мм",95,125,1,t.get("fuel",110))
			add("air","Воздушный жиклёр","0,01 мм",135,175,1,t.get("air",155))
			if s.ids.spark=="electronic": add("trim","Коррекция угла","°",-8,8,1,t.get("trim",0))
			else: message = "Для изменения угла установите контроллер зажигания"
		"Смесь λ","Зажигание":
			var fuel := page=="Смесь λ"
			for i in 2:
				for j in 3:
					var key := ("mix" if fuel else "angle")+str(i)+str(j)
					var title := "%d об/мин    •    нагрузка %d%%" % [1500+j*2250,50+i*50]
					if fuel: add(key,title,"λ",0.76,1.10,0.01,t.get(key,0.90))
					else: add(key,title,"°",-12,12,1,t.get(key,0))
			if not fuel: message = "Коррекция к базовому углу до ВМТ"
		"Наддув":
			for i in range(1,6):
				var key: String = s.ids.turbo+"_gear"+str(i)
				add(key,"Передача %d" % i,"бар",0,P.ITEMS.turbo[s.ids.turbo].max_bar,0.05,t.get(key,s.target))
	for i in rows.size():
		var y := 185+79*i
		for d in [-1,1]:
			g.control("+" if d>0 else "−",Rect2(884+171*d,y,88,64),"tab",change.bind(g,rows[i],d))
		if rows[i][0]=="lamp":
			g.control("Авто",Rect2(510,y,140,64),"choice",change.bind(g,rows[i],-100))


func draw(g) -> void:
	g.draw_rect(Rect2(0,0,1280,720),Color("111318"))
	V.title(g,"Калибровка",640,54,34,V.GOLD)
	for i in rows.size():
		var y := 185+79*i
		var row: Array = rows[i]
		g.draw_style_box(g.panel(Color("24272f")),Rect2(85,y-3,1110,70))
		g.draw_string(ThemeDB.fallback_font,Vector2(113,y+42),row[1],HORIZONTAL_ALIGNMENT_LEFT,540,24)
		var value: String = ("%.2f" if row[5]<1 else "%d") % row[6]+" "+row[2]
		g.caption("Авто" if row[0]=="lamp" and not row[6] else value,927,y+40,23,V.GOLD)
	g.caption(message,640,693,20,V.GOLD)
