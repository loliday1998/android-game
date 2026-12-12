extends RefCounted

const P = preload("res://cars/parts.gd")
const D = preload("res://cars/dyno.gd")
const V = preload("res://garage_view.gd")
const Shop = preload("res://tyre_shop.gd")
const GOLD := V.GOLD
const SOFT := Color("bdc4d0")
const ICE := Color("69e2ec")
const PANEL := Color("1d2027")
var message := ""
var slot := "turbo"
var selected := "t15"
var setup := {}
var fields := []
var group := ""
var options := []
var conflict := ""
const GROUPS := {
	"intake":["intake","exhaust","muffler","piston","rod","bearing","cam","head","spring"],
	"feed":["feed","spark","ecu","injectors","pump"],
	"turbo":["turbo","cooler","radiator"],
	"weight":["weight","battery"],
	"diff":["diff"],
	"box":["box","clutch","flywheel"]
}


func _init(initial := "turbo") -> void:
	group = initial
	slot = initial
	selected = P.ITEMS[slot].keys()[1]


static func frame(g, width: int, height: int) -> void:
	g.draw_rect(Rect2(0,0,1280,720),Color("0e1015"))
	g.draw_texture_rect(V.NIGHT,Rect2(0,70,width,height),false)
	g.draw_rect(Rect2(0,70,width,height),Color(0.06,0.07,0.1,0.26))
	g.draw_rect(Rect2(0,0,1280,70),V.DARK)
	V.title(g,"Тюнинг",206,48,36)
	g.draw_style_box(g.panel(Color("242427")),Rect2(1045,8,212,54))
	V.title(g,Shop.rubles(P.Tyres.balance(g.records)),1151,45,29,GOLD)
	g.draw_line(Vector2(0,70),Vector2(1280,70),Color("8c622e"),2)


func choose(g, key: String, id: String) -> void:
	slot = key
	selected = id
	message = ""
	g.show_screen(g.Screen.TECH)


func commit(g, next: ConfigFile) -> void:
	if message.is_empty():
		if next.save(g.save_path) != OK:
			message = "Ошибка сохранения"
		else:
			g.records = next
			g.sound.play("part")
	g.show_screen(g.Screen.TECH)


func copy_config(g) -> ConfigFile:
	var next := ConfigFile.new()
	next.parse(g.records.encode_to_text())
	message = ""
	return next


func transact(g, buy: bool) -> void:
	var next := copy_config(g)
	message = P.change(next,slot,selected,buy)
	commit(g,next)


func boost(g, delta: float) -> void:
	var next := copy_config(g)
	var id: String = setup.ids.turbo
	next.set_value(P.Fleet.section(next,"setup"),id,clampf(snappedf(setup.target+delta,0.05),0.05,P.ITEMS.turbo[id].max_bar))
	commit(g,next)


func compatible_options(key: String) -> Array:
	return P.ITEMS[key].keys().filter(func(id): return P.fits(setup.car,key,id))


func restore(g) -> void:
	var next := copy_config(g)
	var car: String = setup.car
	if slot=="feed":
		for key in ["ecu","injectors","pump"]:
			next.set_value(car,key,P.stock_id(car,key))
	if setup.ids.turbo=="t25" and slot in ["feed","exhaust"]:
		next.set_value(car,"turbo","na")
	message = P.change(next,slot,selected,false)
	commit(g,next)


func controls(g) -> void:
	setup = P.snapshot(g.records)
	var carb: bool = setup.ids.feed=="carb"
	var tabs: Array = GROUPS[group].duplicate()
	if group=="feed":
		tabs = ["feed","spark"] if carb else ["feed","ecu","injectors","pump"]
	if slot not in tabs: slot = tabs[0]
	options = compatible_options(slot)
	if selected not in options: selected = options.back()
	var gearbox := slot == "box"
	var x := 22
	if gearbox:
		ratio_controls(g)
		for i in tabs.size():
			var key: String = tabs[i]
			g.control(P.SLOTS[key],Rect2(20+i*171,332,164,54),"tab",choose.bind(g,key,compatible_options(key).back()),key==slot)
	else:
		var columns := 3 if tabs.size()>6 else mini(4,tabs.size())
		for i in tabs.size():
			var key: String = tabs[i]
			var width := 770.0/columns
			g.control(P.SLOTS[key],Rect2(21+i%columns*width,373+floori(i/float(columns))*67,width-8,59),
				"tab",choose.bind(g,key,compatible_options(key).back()),slot==key)
		if slot == "turbo" and setup.target > 0:
			g.control("−",Rect2(850,419,74,62),"tab",boost.bind(g,-0.05))
			g.control("+",Rect2(1163,419,74,62),"tab",boost.bind(g,0.05))
	for id in options:
		var label: String = P.ITEMS[slot][id].title
		var width := 250.0 if gearbox else 770.0/options.size()-10
		g.control(label,Rect2(x,397 if gearbox else 603,width,80),"tab",choose.bind(g,slot,id),id==selected)
		x += width+10
	var buying := not P.owned(g.records,slot,selected)
	var action := "Купить за "+Shop.rubles(P.ITEMS[slot][selected].price) if buying else "Установить"
	if selected == setup.ids[slot]: action = "Установлено"
	var rect := Rect2(33,600,488,80) if gearbox else Rect2(845,600,398,80)
	var proposed: Dictionary = setup.ids.duplicate()
	proposed[slot] = selected
	conflict = P.conflict(proposed)
	if conflict and not buying and slot in ["feed","exhaust"]:
		g.control("Вернуть сток и снять",rect,"action",restore.bind(g))
	else:
		var btn = g.control(action,rect,"action",transact.bind(g,buying))
		btn.disabled = selected == setup.ids[slot] or not conflict.is_empty()


func details(item: Dictionary) -> Array:
	match slot:
		"piston","rod","bearing":
			var lines := ["%.2f кг   •   %d Н·м" % [item.kg,item.nm],"До %d об/мин" % item.limit]
			if slot=="piston": lines.append("Сжатие %.1f : 1" % item.cr)
			return lines
		"spring": return ["До %d об/мин" % item.limit]
		"cam": return ["Фаза %d°" % item.duration,"Перенос тяги вверх" if item.phase else "Штатное наполнение"]
		"head": return ["Коэффициент потерь %.3f" % item.loss]
		"cooler": return ["Удаление %.0f%% тепла наддува" % (100*item.eff),"Действует с турбиной"]
		"radiator": return ["Теплоотдача %.2f кВт/К" % item.kw_per_k,"Защита при 105 °C"]
		"clutch": return ["До %d Н·м" % item.nm]
		"flywheel": return ["%.1f кг   •   %.3f кг·м²" % [item.kg,item.inertia]]
		"diff":
			if item.has("bias"): return ["Перераспределение %.1f : 1" % item.bias,"Сцепление слева — в калибровке"]
			return ["Блокировка %.0f%%" % (item.lock*100),"Преднатяг %d Н·м" % item.preload if item.has("preload") else "Общая скорость колёс"]
		"weight","battery":
			var ids: Dictionary = setup.ids.duplicate()
			ids[slot] = selected
			var body := P.chassis(setup.car,ids)
			return ["%.1f кг  •  перед %.1f%%" % [body.kg,body.front*100],"Старт — в калибровке"]
		"turbo":
			if not item.max_bar: return ["Без наддува","Атмосферный коллектор"]
			return ["Турбоколлектор  •  A/R %.2f" % item.ar,"%.0f–%.0f об/мин  •  до %.2f бар" % [item.onset,item.full,item.max_bar]]
		"intake": return ["Потери при номинальном потоке","Коэффициент  %.3f" % item.loss]
		"exhaust": return ["Смена коллектора с турбиной","Атмо  %.3f  /  Турбо  %.3f" % [item.loss,item.turbo_loss]]
		"muffler": return ["Громкость ×%.2f  ·  %s" % [item.gain,"яркий" if item.harmonic else "мягкий"],"Сопротивление  %.3f" % item.loss]
		"feed":
			if selected=="mpi": return ["Дроссель, рампа, форсунки, насос","Регулятор, датчики, проводка, ЭБУ","Целый комплект • мотор прежний"]
			return ["Топливо до %d кг/ч" % item.flow] if selected=="carb" else ["Распределённый впрыск"]
		"spark": return ["Коррекция угла ±%d°" % item.trim]
		"ecu": return ["Предел блока %d об/мин" % item.limit,"Карты λ и угла" if selected=="pro_ecu" else "Заводская программа"]
		"injectors","pump": return ["Подача до %d кг/ч" % item.flow]
	return []


func draw(g) -> void:
	if slot == "box":
		draw_box(g)
		return
	frame(g,806,289)
	g.draw_style_box(g.panel(PANEL),Rect2(820,89,446,613))
	var item: Dictionary = P.ITEMS[slot][selected]
	V.title(g,P.Engines.specs(setup.engine).name,144,117,23,GOLD)
	var status := "Установлено" if selected == setup.ids[slot] else ("В наличии" if P.owned(g.records,slot,selected) else "В продаже")
	V.title(g,item.title,1043,155,28)
	g.caption("%s   ·   %s" % [status,Shop.rubles(item.price)],1043,199,22,GOLD)
	g.draw_line(Vector2(850,227),Vector2(1236,227),Color("454750"),2)
	var detail := details(item)
	if slot=="turbo" and setup.target>0:
		if setup.ids.ecu=="pro_ecu":
			g.caption("По передачам — в калибровке",1043,510,18,GOLD)
		g.caption("Цель установленной турбины",1043,390,22,SOFT)
		V.title(g,"%.2f бар" % setup.target,1043,461,30,GOLD)
	for i in detail.size():
		g.caption(detail[i],1043,275+i*39,21,SOFT)
	var note := conflict if conflict else message
	g.caption(note if note else "Сейчас: "+P.ITEMS[slot][setup.ids[slot]].title,1043,556,20,Color.CORAL if note else SOFT)


func ratio_controls(g) -> void:
	fields.clear()
	if not P.ITEMS.box[setup.ids.box].adjustable:
		return
	for i in 6:
		var y := 174+i*65
		var field := LineEdit.new()
		field.text = ("%.3f" if i < 5 else "%.2f") % setup.ratios[i]
		field.position = Vector2(753,y)
		field.size = Vector2(104,54)
		field.expand_to_text_length = false
		field.custom_minimum_size = Vector2.ZERO
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		field.select_all_on_focus = true
		field.add_theme_constant_override("minimum_character_width",3)
		field.add_theme_font_size_override("font_size",24)
		field.text_changed.connect(func(_value): message = ""; g.queue_redraw())
		g.add_child(field)
		fields.append(field)
		g.control("−",Rect2(688,y,58,54),"tab",adjust.bind(g,i,-1))
		g.control("+",Rect2(864,y,58,54),"tab",adjust.bind(g,i,1))
	g.control("Сбросить",Rect2(579,616,273,66),"choice",apply_ratios.bind(g,true))
	g.control("Применить",Rect2(870,616,370,66),"action",apply_ratios.bind(g,false))


func value(i: int) -> float:
	var s: String = fields[i].text.replace(",",".")
	return s.to_float() if s.is_valid_float() else 0.0


func adjust(g, i: int, direction: int) -> void:
	fields[i].text = "%.2f" % clampf(snappedf(value(i),0.01)+0.01*direction,P.LOW[i],P.HIGH[i])
	message = ""
	g.queue_redraw()


func draft() -> Array:
	if fields.is_empty():
		return setup.ratios
	var values := []
	for i in 6:
		var v := value(i)
		values.append(v if v == P.factory(setup.car)[i] else snappedf(v,0.01))
	return values


func apply_ratios(g, reset: bool) -> void:
	var values := P.factory(setup.car) if reset else draft()
	if not P.valid(values):
		message = "Проверьте диапазоны и порядок 1 > 2 > 3 > 4 > 5"
		g.queue_redraw()
		return
	var next := copy_config(g)
	next.set_value(P.Fleet.section(next,"setup"),"ratios",values)
	commit(g,next)


func draw_box(g) -> void:
	frame(g,548,302)
	g.draw_style_box(g.panel(PANEL),Rect2(556,88,709,614))
	var editable := not fields.is_empty()
	V.title(g,"Регулируемая КПП" if editable else "Штатная КПП",778,124,26)
	var limit: float = setup.limit
	g.caption("Отсечка  %d об/мин" % limit,1112,122,20,GOLD)
	var values := draft()
	var ok := P.valid(values)
	for i in 6:
		var y := 174+i*65
		g.draw_line(Vector2(580,y-6),Vector2(1241,y-6),Color("353944"))
		V.title(g,str(i+1) if i<5 else "ГП",622,y+26,23,GOLD)
		g.caption("%.2f–%.2f" % [P.LOW[i],P.HIGH[i]],622,y+49,16,SOFT)
		if not editable:
			g.caption("%.3f" % values[i],802,y+36,25)
		if ok and i<5:
			g.caption("%.1f" % D.Motor.cutoff(values,i+1,limit),1013,y+36,24)
			g.caption(str(roundi(limit*values[i+1]/values[i])) if i<4 else "—",1172,y+36,24,ICE)
		if i == 5:
			g.caption("Главная пара",1080,y+35,22,SOFT)
	for i in 3:
		g.caption(["Число","км/ч","Далее, об/мин"][i],[802,1013,1172][i],158,18,SOFT)
	g.caption(message if message else ("Шаг 0,01   ·   Числа передач должны убывать" if editable else "Для настройки установите регулируемую КПП"),909,593,19,Color.CORAL if message else SOFT)
	var status := "Установлена" if selected == setup.ids.box else ("В наличии" if P.owned(g.records,slot,selected) else "В продаже")
	V.title(g,"%s   ·   %s" % [status,Shop.rubles(P.ITEMS.box[selected].price)],274,523,24,GOLD)
	g.caption("До %d Н·м  •  разрыв тяги 0,35 с" % P.ITEMS.box[selected].nm,274,565,22,SOFT)
