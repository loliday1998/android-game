extends RefCounted

const NIGHT = preload("res://assets/garage/night.webp")
const KIT = preload("res://assets/garage/kit.webp")
const STANCE = preload("res://assets/garage/stance.webp")
const BOOTH = preload("res://assets/garage/booth.webp")
const GOLD := Color("ffaf30")
const DARK := Color("17171a")
const SEPARATOR := Color("88623b")


static func title(g, text: String, x: int, y: int, size: int, color := Color.WHITE) -> void:
	var face := FontVariation.new()
	face.base_font = ThemeDB.fallback_font
	face.variation_embolden = 0.75
	g.draw_string(face, Vector2(x-200,y), text,HORIZONTAL_ALIGNMENT_CENTER,400,size,color)


static func draw(g) -> void:
	var car: Dictionary = g.Fleet.CARS[g.Fleet.active(g.records)]
	var home: bool = g.screen == g.Screen.GARAGE_VIEW
	var bg := NIGHT
	var heading := ""
	var bottom := 604
	match g.screen:
		g.Screen.RIMS:
			bg = KIT
			heading = "Диски"
			bottom = 574
		g.Screen.TINT:
			bg = BOOTH
			heading = "Тонировка"
		g.Screen.EXTERIOR:
			heading = "Внешний тюнинг"
		g.Screen.TUNING:
			bg = KIT
			heading = "Обвес"
			bottom = 574
		g.Screen.SUSPENSION:
			bg = STANCE
			heading = "Посадка"
			bottom = 572
		g.Screen.PAINT:
			bg = BOOTH
			heading = "Покраска"
			bottom = 586
	# Keep the rear edge of the floor behind the tyres.
	g.draw_texture_rect(bg,Rect2(0,0,1280,655 if bg == NIGHT else 615),false)
	if g.screen == g.Screen.TUNING:
		g.draw_rect(Rect2(0,0,1280,600),Color(0.06,0.02,0.08,0.3))
	if g.screen in [g.Screen.SUSPENSION,g.Screen.RIMS]:
		g.draw_style_box(g.panel(Color("15171ae6")),Rect2(899,74,356,44))
		g.caption("Только внешний вид",1077,104,21,GOLD)
	if g.screen == g.Screen.SUSPENSION:
		platform(g)
	g.draw_rect(Rect2(0,0,1280,62),Color("101013ed"))
	g.draw_line(Vector2(0,61),Vector2(1280,61),SEPARATOR,1)
	if home:
		title(g,car.title,146,44,34)
		title(g,"%d л.с.  •  %d кг" % [g.garage_ps,g.garage_mass],958,40,22,Color("dedbd7"))
		g.draw_line(Vector2(1084,14),Vector2(1084,48),SEPARATOR,1)
	else:
		g.draw_line(Vector2(97,12),Vector2(97,50),SEPARATOR,2)
		title(g,car.title,230,43,31)
		g.draw_polyline([Vector2(339,61),Vector2(447,61),Vector2(471,66),Vector2(809,66),Vector2(833,61),Vector2(960,61)],GOLD,2,true)
		title(g,heading,640,45,32 if g.screen == g.Screen.EXTERIOR else 38,GOLD)
	g.draw_rect(Rect2(0,bottom,1280,720-bottom),DARK)
	g.draw_rect(Rect2(0,bottom,1280,36),Color("202023"))
	g.draw_line(Vector2(0,bottom),Vector2(1280,bottom),SEPARATOR,2)
	if g.screen == g.Screen.TINT:
		title(g,"Затемнение  %d%%" % g.vehicle.darkness,156,667,24,GOLD)
	if g.screen == g.Screen.SUSPENSION:
		for i in range(2):
			var y := 609+i*67
			var slot := "front" if i==0 else "rear"
			var row = g.panel(Color("101013"))
			row.border_color = Color("665039")
			row.set_border_width_all(1)
			g.draw_style_box(row, Rect2(24,y-29,973,58))
			title(g, "Перед" if i==0 else "Зад",101,y+9,25)
			title(g,"%+d мм" % g.vehicle.heights[slot],225,y+9,25,GOLD)
	if g.save_failed:
		g.caption("Не удалось сохранить выбор",640,99,23,Color.CORAL)


static func platform(g) -> void:
	var rail := Color("30353b")
	var mint := Color("31ffc6")
	g.draw_colored_polygon([Vector2(94,453),Vector2(1186,453),Vector2(1242,515),Vector2(38,515)], Color("101214"))
	g.draw_colored_polygon([Vector2(94,453),Vector2(1186,453),Vector2(1220,487),Vector2(60,487)], rail)
	for x in [89,1170]:
		var d: int = -1 if x < 640 else 1
		for j in range(2):
			var p := Vector2(x-d*j*17,454)
			g.draw_line(p,p+Vector2(d*39,58),Color("d89b2a"),8,true)
	for i in range(12):
		g.draw_line(Vector2(100-i*3,454+i*3),Vector2(1180+i*3,454+i*3),Color("454950"))
	g.draw_line(Vector2(60,488),Vector2(1220,488),Color("acafb4"),2)
	for x in [142,640,1138]:
		g.draw_line(Vector2(x-35,501),Vector2(x+35,501),mint,4)
	for wheel in ["RearWheel","FrontWheel"]:
		var x: float = g.vehicle.get_node(wheel).global_position.x
		g.draw_rect(Rect2(x-70,468,140,17),Color("080909"))
		g.draw_rect(Rect2(x-60,472,120,7),Color("909399"))
		for i in range(-6,7):
			g.draw_line(Vector2(x+i*8,512),Vector2(x+i*8,499 if i==0 else 506),Color.WHITE,1)
