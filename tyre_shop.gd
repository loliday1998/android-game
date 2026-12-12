extends RefCounted

const Tyres = preload("res://cars/tyres.gd")
const View = preload("res://garage_view.gd")
const BAY = preload("res://assets/garage/tyres.webp")
var selected := "sport"
var message := ""


static func rubles(amount: int) -> String:
	var digits := str(amount)
	for i in range(digits.length()-3, 0, -3):
		digits = digits.insert(i, " ")
	return digits + " ₽"


func choose(g, id: String) -> void:
	selected = id
	message = ""
	g.show_screen(g.Screen.TECH)


func apply(g, id: String, buying: bool) -> void:
	# A stale purchase callback must never turn into an installation.
	if buying == Tyres.owned(g.records, id) or id == Tyres.installed(g.records):
		return
	var next := ConfigFile.new()
	next.parse(g.records.encode_to_text())
	if buying:
		message = Tyres.purchase(next, id)
	else:
		next.set_value(Tyres.Fleet.active(next), "tyres", id)
	if message.is_empty():
		if next.save(g.save_path) == OK:
			g.records = next
			g.sound.play("part")
		else:
			message = "Ошибка сохранения"
	g.show_screen(g.Screen.TECH)


func controls(g) -> void:
	var current := Tyres.installed(g.records)
	var x := 22
	for id in Tyres.SETS:
		var item: Dictionary = Tyres.SETS[id]
		var card = g.control(item.title, Rect2(x, 579, 435, 119), "tyre", choose.bind(g,id), selected == id)
		card.preview = item.image
		card.status = "Установлены" if current == id else ("В наличии" if Tyres.owned(g.records,id) else rubles(item.price))
		x += 453
	var buying := not Tyres.owned(g.records, selected)
	var action := "Купить за " + rubles(Tyres.SETS[selected].price) if buying else "Установить"
	if current == selected:
		action = "Установлены"
	var btn = g.control(action, Rect2(947, 604, 307, 84), "action", apply.bind(g,selected,buying))
	btn.disabled = current == selected


func draw(g) -> void:
	var item: Dictionary = Tyres.SETS[selected]
	g.draw_rect(Rect2(0,0,1280,720), Color("0d0e10"))
	g.draw_texture_rect(BAY, Rect2(0,70,925,490), false)
	g.draw_rect(Rect2(0,0,1280,70), View.DARK)
	View.title(g,"Тюнинг",206,48,36)
	g.draw_style_box(g.panel(Color("242427")),Rect2(1045,8,212,54))
	View.title(g,rubles(Tyres.balance(g.records)),1151,45,29,View.GOLD)
	var box = g.panel(Color("191a1d"))
	box.border_color = Color("39393c")
	box.set_border_width_all(2)
	g.draw_style_box(box,Rect2(931,80,339,629))
	View.title(g,item.title,1100,133,33)
	View.title(g,"шины",1100,171,31)
	g.draw_line(Vector2(955,194),Vector2(1245,194), Color("49494a"),2)
	var gain := roundi((item.grip - 1.0) * 100)
	View.title(g,"Сцепление  +%d%%" % gain if gain else "Базовое сцепление",1100,235,24,View.GOLD)
	for i in range(16):
		g.draw_circle(Vector2(1100,425),160-i*8,Color(1,0.63,0.25,0.012))
	var size: Vector2 = item.image.get_size() * (284.0 / item.image.get_height())
	g.draw_texture_rect(item.image, Rect2(Vector2(1100,407)-size/2,size),false)
	View.title(g,message,1100,582,22,Color.CORAL)
