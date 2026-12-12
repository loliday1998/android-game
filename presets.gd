extends RefCounted

const P = preload("res://cars/parts.gd")
const V = preload("res://garage_view.gd")
const NAMES := ["¼ мили","½ мили","Миля"]
const EXTERIOR := ["front","rear","skirt","front_arch","rear_arch","front_mm","rear_mm","paint","rim","tint"]
var message := ""


func save_or_load(g, name: String, saving: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.parse(g.records.encode_to_text())
	var section := P.Fleet.section(cfg,"presets")
	var car := P.Fleet.active(cfg)
	if saving:
		var s := P.snapshot(cfg)
		s.appearance = {}
		for key in EXTERIOR:
			if cfg.has_section_key(car,key): s.appearance[key] = cfg.get_value(car,key)
		cfg.set_value(section,name,s)
	else:
		var s: Dictionary = cfg.get_value(section,name,{})
		if s.is_empty() or s.car!=car: return
		message = "Нет совместимых деталей для этого пресета"
		if not P.Tyres.owned(cfg,s.tyres) or P.conflict(s.ids)!="" or not P.valid(s.ratios):
			g.queue_redraw()
			return
		for slot in s.ids:
			var id: String = s.ids[slot]
			if not P.fits(car,slot,id) or not P.owned(cfg,slot,id):
				g.queue_redraw()
				return
			cfg.set_value(car,slot,id)
		cfg.set_value(car,"tyres",s.tyres)
		var tune := P.Fleet.section(cfg,"setup")
		if cfg.has_section(tune): cfg.erase_section(tune)
		for key in s.settings: cfg.set_value(tune,key,s.settings[key])
		for key in EXTERIOR:
			if cfg.has_section_key(car,key): cfg.erase_section_key(car,key)
			if s.appearance.has(key): cfg.set_value(car,key,s.appearance[key])
	if cfg.save(g.save_path)==OK:
		g.records = cfg
		g.vehicle.configure(cfg)
		g.refresh_power()
		message = name + ("  •  Сохранено" if saving else "  •  Применено")
	else:
		message = "Ошибка сохранения"
	g.show_screen(g.Screen.PRESETS)


func controls(g) -> void:
	g.control("Назад",Rect2(0,0,96,70),"back",g.show_screen.bind(g.Screen.HUB))
	for i in 3:
		var name: String = NAMES[i]
		var y := 202+132*i
		g.control("Сохранить",Rect2(490,y,285,75),"tab",save_or_load.bind(g,name,true))
		g.control("Применить",Rect2(796,y,308,75),"action",save_or_load.bind(g,name,false)).disabled = not g.records.has_section_key(P.Fleet.section(g.records,"presets"),name)


func draw(g) -> void:
	g.draw_rect(Rect2(0,0,1280,720),Color("111318"))
	V.title(g,"Пресеты",640,62,34,V.GOLD)
	g.caption(P.Fleet.CARS[P.Fleet.active(g.records)].title+"   /   внешний вид и техническая сборка",640,130,24)
	for i in 3:
		g.draw_style_box(g.panel(Color("24272f")),Rect2(143,186+i*132,994,107))
		V.title(g,NAMES[i],306,250+i*132,27)
	g.caption(message,640,650,24,V.GOLD)
