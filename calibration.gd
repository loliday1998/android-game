extends RefCounted

const P = preload("res://cars/parts.gd")
const V = preload("res://garage_view.gd")
var rows := []
var message := ""
var page := 0


func add(key: String, title: String, unit: String, low: float, high: float, step: float, value: float) -> void:
	rows.append([key,title,unit,low,high,step,value])


func change(g, row: Array, dir: int) -> void:
	var cfg := ConfigFile.new()
	cfg.parse(g.records.encode_to_text())
	var value := clampf(snappedf(row[6]+dir*row[5],row[5]),row[3],row[4])
	cfg.set_value(P.Fleet.section(cfg,"setup"),row[0],value)
	if cfg.save(g.save_path)==OK:
		g.records = cfg
	else: message = "Ошибка сохранения"
	g.show_screen(g.Screen.CAL)


func controls(g) -> void:
	var s := P.snapshot(g.records)
	rows.clear()
	g.control("Назад",Rect2(15,9,90,62),"back",g.show_screen.bind(g.Screen.TECH))
	if s.ids.ecu=="pro_ecu":
		add("limit","Отсечка","об/мин",4500,s.ceiling,100,s.limit)
	else:
		message = "Регулировка отсечки требует программируемого ЭБУ"
	add("lamp","Лампа переключения","об/мин",0,s.limit-100,100,s.lamp)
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
