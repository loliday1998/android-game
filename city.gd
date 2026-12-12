extends RefCounted

const Fleet = preload("res://cars/fleet.gd")
const Shop = preload("res://tyre_shop.gd")
const V = preload("res://garage_view.gd")
const MAP = preload("res://assets/garage/city_map.png")
const LOCATIONS := [
	{"title":"Кирилл","icon":"flag","point":Vector2(498,493),"screen":"STORY"},
	{"title":"Гараж","icon":"home","point":Vector2(306,285),"screen":"GARAGE_VIEW"},
	{"title":"Автосалон","icon":"shop","point":Vector2(913,211),"screen":"DEALER"},
	{"title":"Трасса","icon":"flag","point":Vector2(803,602),"screen":"SELECT"}
]
var group := "A"
var selected := Fleet.SEVEN
var message := ""


func visit(g, screen: String) -> void:
	message = ""
	g.show_screen(g.Screen[screen])


func filter_class(g, code: String) -> void:
	group = code
	for id in Fleet.CARS:
		if Fleet.CARS[id].group == code:
			preview(g,id)
			return
	preview(g,"")


func preview(g, id: String) -> void:
	selected = id
	visit(g,"DEALER")


func checkout(g, id: String) -> void:
	if not Fleet.CARS.has(id) or g.screen != g.Screen.DEALER or selected != id:
		return
	var cfg := ConfigFile.new()
	cfg.parse(g.records.encode_to_text())
	if not Fleet.owned(cfg,id):
		message = Shop.Tyres.pay(cfg,"garage",id,Fleet.CARS[id].price)
		if message:
			g.show_screen(g.Screen.DEALER)
			return
	cfg.set_value("garage","active",id)
	if cfg.save(g.save_path) != OK:
		message = "Ошибка сохранения"
		g.show_screen(g.Screen.DEALER)
		return
	g.records = cfg
	visit(g,"GARAGE_VIEW")


func controls(g) -> void:
	var city: bool = g.screen == g.Screen.CITY
	g.control("Назад",Rect2(0,4,94,62),"back",visit.bind(g,"GARAGE_VIEW" if city else "CITY"))
	if city:
		for place in LOCATIONS:
			if place.screen=="STORY" and not g.story.unlocked(g): continue
			var btn = g.control(place.title,Rect2(place.point-Vector2(112,99),Vector2(224,108)),
				"pin",g.story.enter.bind(g,true) if place.screen=="STORY" else visit.bind(g,place.screen))
			btn.status = place.icon
		return
	var x := 24
	for code in Fleet.CLASSES:
		g.control(code,Rect2(x,88,102,58),"tab",filter_class.bind(g,code),group==code)
		x += 115
	if selected.is_empty():
		return
	x = 24
	for id in Fleet.CARS:
		var car: Dictionary = Fleet.CARS[id]
		if car.group != group:
			continue
		var card = g.control(car.title,Rect2(x,580,393,112),"model",preview.bind(g,id),id==selected)
		card.status = "В гараже" if Fleet.owned(g.records,id) else Shop.rubles(car.price)
		x += 411
	var owned := Fleet.owned(g.records,selected)
	var title := "В гараже" if owned else "Купить за "+Shop.rubles(Fleet.CARS[selected].price)
	g.control(title,Rect2(887,590,340,86),"action",checkout.bind(g,selected))


func draw(g) -> void:
	var city: bool = g.screen == g.Screen.CITY
	g.draw_rect(Rect2(0,0,1280,720),Color("101115"))
	if city:
		g.draw_texture_rect(MAP,Rect2(0,0,1280,720),false)
	g.draw_rect(Rect2(0,0,1280,70),Color("18191df7"))
	g.draw_line(Vector2(0,70),Vector2(1280,70),V.SEPARATOR,2)
	V.title(g,"Город" if city else "Автосалон",222,48,33)
	V.title(g,Shop.rubles(Shop.Tyres.balance(g.records)),1146,46,29,V.GOLD)
	if city:
		return
	V.title(g,Fleet.CLASSES[group],1058,127,25,V.GOLD)
	if selected.is_empty():
		g.caption("В этом классе пока нет автомобилей",640,405,32)
		return
	g.draw_texture_rect(V.NIGHT,Rect2(0,166,845,390),false)
	g.draw_style_box(g.panel(Color("202126")),Rect2(861,166,395,528))
	var car: Dictionary = Fleet.CARS[selected]
	var engine := Fleet.Engines.specs(car.engine)
	V.title(g,car.title,1058,229,37)
	g.caption(engine.name,1058,267,22,V.GOLD)
	var specs := [["Класс",group],["Мощность","%d л.с." % engine.peak_ps],["Масса","%d кг" % car.kg],
		["Привод","Задний" if car.rear else "Передний"],["Цена",Shop.rubles(car.price)]]
	var y := 319
	for row in specs:
		g.draw_line(Vector2(887,y-31),Vector2(1227,y-31),Color("393a3f"))
		g.draw_string(ThemeDB.fallback_font,Vector2(888,y),row[0],HORIZONTAL_ALIGNMENT_LEFT,155,22,Color("c0c3cc"))
		g.draw_string(ThemeDB.fallback_font,Vector2(1045,y),row[1],HORIZONTAL_ALIGNMENT_RIGHT,181,23,Color.WHITE)
		y += 48
	g.caption(message,1058,561,23,Color.CORAL)
