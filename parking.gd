extends RefCounted

const Opp = preload("res://cars/opponents.gd")
const BG = preload("res://assets/garage/parking.png")
const Fleet = Opp.Fleet
const Wallet = Opp.Parts.Tyres
const Missions = preload("res://missions.gd")

var rank := 0
var reward := 0
var settled := false
var mission := ""
var bonus := 0


func begin(g) -> void:
	settled = false
	reward = 0
	bonus = 0
	mission = Missions.eligible(g)


func driver(index: int) -> Dictionary:
	return Opp.DRIVERS[Opp.order(index)[rank]]


func config(index: int) -> ConfigFile:
	return Opp.config(Opp.order(index)[rank])


func cycle(g, step: int) -> void:
	rank = posmod(rank+step,Opp.DRIVERS.size())
	g.show_screen(g.Screen.PARKING)


func controls(g) -> void:
	var basis: Dictionary = g.review.saved(g,g.selected)
	if not basis.is_empty():
		g.control("Основа   •   "+basis.ai.name,Rect2(995,165,250,62),"choice",g.review.repeat_run.bind(g,basis))
	g.control("Задания",Rect2(995,89,250,65),"choice",g.show_screen.bind(g.Screen.MISSIONS),not Missions.active(g.records).is_empty())
	g.control("Назад",Rect2(12,6,95,60),"back",g.show_screen.bind(g.Screen.SELECT))
	for step in [-1,1]:
		g.control("‹" if step<0 else "›",Rect2(24 if step<0 else 1162,277,94,105),"arrow",cycle.bind(g,step))
	g.control("Заезд",Rect2(942,579,305,103),"go",g.start)


func show_car(g) -> void:
	g.rival.configure(config(g.selected))
	g.rival.get_node("Body").modulate = Color.WHITE
	g.rival.modulate = Color("e2e8fa")
	g.rival.scale = Vector2.ONE*0.47
	g.rival.position = Vector2(640,490)-Vector2(1024,723)*0.47
	g.rival.roll(0)


func draw(g) -> void:
	var d := driver(g.selected)
	var car: Dictionary = Fleet.CARS[d.car]
	g.draw_texture_rect(BG,Rect2(0,0,1280,720),false)
	g.draw_rect(Rect2(0,0,1280,72),Color("0a101bf2"))
	g.Garage.title(g,"Парковка",235,50,34)
	g.caption(g.label_for(g.selected),640,47,26,g.GOLD)
	var active := Missions.active(g.records)
	if active:
		var task: Dictionary = Missions.TASKS[active]
		var need := Missions.requirement(task,Opp.Parts.snapshot(g.records),g.selected,g.NAMES)
		g.caption(task.title if need.is_empty() else "Нужно   "+need,264,119,21,g.GOLD)
	g.caption("Баланс   %d ₽" % Wallet.balance(g.records),1100,46,24)
	g.draw_line(Vector2(0,72),Vector2(1280,72),Color("be873a"),2)
	for i in Opp.DRIVERS.size():
		g.draw_rect(Rect2(561+55*i,108,48,5),g.GOLD if i==rank else Color("8a95ac"))
	g.draw_rect(Rect2(0,546,1280,174),Color("0c111bef"))
	g.draw_line(Vector2(0,546),Vector2(1280,546),g.GOLD,2)
	for x in [316,632,912]:
		g.draw_line(Vector2(x,575),Vector2(x,687),Color("3a4455"),2)
	g.Garage.title(g,d.name,158,611,35)
	g.caption(car.title+"   •   Класс "+car.group,158,661,23)
	g.caption(Opp.LEVELS[rank],474,609,29,[Color("69e5ae"),g.GOLD,Color("ff836d")][rank])
	g.caption("Ориентир   %.3f с" % d.times[g.selected],474,657,22)
	g.caption("За победу",772,606,22)
	g.Garage.title(g,"+%d ₽" % Opp.WIN[g.selected][rank],772,660,36,g.GOLD)
	g.draw_style_box(g.panel(Color("09101edc")),Rect2(388,477,504,51))
	g.caption(d.build,640,511,23)


# Called only on the player's finish crossing, after both cars advanced that tick.
# A still-running opponent has already lost. Results/telemetry never grant money.
func settle(g) -> void:
	if settled or g.player.finish<0 or g.story.mode!=g.Story.Mode.FREE: return
	settled = true
	var won: bool = g.bot.finish<0 or g.player.finish<g.bot.finish
	reward = Opp.WIN[g.selected][rank] if won else Opp.FINISH[g.selected]
	var balance := Wallet.balance(g.records)
	bonus = Missions.complete(g.records,mission,won,g.player.longest_cut)
	Wallet.credit(g.records,reward+bonus)
	g.save_failed = g.records.save(g.save_path)!=OK
	if g.save_failed:
		if bonus > 0:
			g.records.erase_section_key("missions",mission)
			g.records.set_value("missions","active",mission)
			bonus = 0
		g.records.set_value("wallet","rubles",balance)
		reward = 0
