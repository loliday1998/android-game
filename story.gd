extends RefCounted

const REWARD := 1000
const INTRO := [
	["Саня","На выходных на закрытой трассе гонки класса A.\nХочешь в сетку — сначала покажи зачётное время."],
	["Игрок","Сколько надо проехать?"],
	["Саня","Для начала просто закончи заезд.\nПотом посмотрим, что можно улучшить."]]
const DUEL := [
	["Кирилл","Это ты тренировался? Ну давай.\nКто первый на финише, тот идёт в сетку."],
	["Игрок","Договорились."]]
enum Mode { FREE, SOLO, KIRILL }
var mode := Mode.FREE
var line := 0
var reward := 0
var cut_time := 0.0
var start_temp := 85.0
var old_distance := 0


func unlocked(g) -> bool:
	return g.records.get_value("story","trained",false)


func enter(g, duel := false) -> void:
	if duel and not unlocked(g): return
	if not duel and unlocked(g):
		g.show_screen(g.Screen.CITY)
		return
	old_distance = g.selected
	mode = Mode.KIRILL if duel else Mode.SOLO
	line = 0
	if g.records.get_value("story","met" if duel else "intro",false):
		if duel: launch(g)
		else:
			line = INTRO.size()
			g.show_screen(g.Screen.STORY)
	else:
		g.show_screen(g.Screen.STORY)


func advance(g, skip := false) -> void:
	var count := INTRO.size() if mode==Mode.SOLO else DUEL.size()
	line = count if skip else line+1
	if line>=count:
		g.records.set_value("story","intro" if mode==Mode.SOLO else "met",true)
		g.save_failed = g.records.save(g.save_path)!=OK
		if mode==Mode.KIRILL:
			launch(g)
			return
	g.show_screen(g.Screen.STORY)


func launch(g) -> void:
	if g.Fleet.CARS[g.Fleet.active(g.records)].group!="A":
		g.show_screen(g.Screen.STORY)
		return
	g.selected = 0
	start_temp = g.temperatures.get(g.Fleet.active(g.records),85.0)
	g.start()


func finish(g) -> void:
	if mode==Mode.SOLO:
		g.records.set_value("story","trained",true)
	elif g.player.finish < g.bot.finish and not g.records.get_value("story","won",false):
		g.records.set_value("story","won",true)
		g.records.set_value("wallet","rubles",g.Tyres.balance(g.records)+REWARD)
		reward = REWARD
	g.save_failed = g.records.save(g.save_path)!=OK


func controls(g) -> void:
	g.control("Назад",Rect2(0,0,96,70),"back",g.show_screen.bind(g.Screen.GARAGE_VIEW))
	if g.Fleet.CARS[g.Fleet.active(g.records)].group!="A": return
	if mode==Mode.SOLO and line==INTRO.size():
		g.control("На тренировку",Rect2(898,564,331,87),"action",launch.bind(g))
	else:
		g.control("Пропустить",Rect2(870,607,175,65),"tab",advance.bind(g,true))
		g.control("Далее",Rect2(1058,607,175,65),"action",advance.bind(g))


func dialogue(g) -> void:
	g.draw_texture_rect(g.Garage.NIGHT,Rect2(0,0,1280,655),false)
	g.draw_rect(Rect2(0,0,1280,72),Color("101217ed"))
	g.Garage.title(g,"Первый выезд",277,48,33)
	g.caption("ГЛАВА  01    /    КЛАСС  A",1080,46,22,g.GOLD)
	g.draw_rect(Rect2(0,514,1280,206),Color("14161b"))
	g.draw_line(Vector2(0,515),Vector2(1280,515),g.GOLD,3)
	var lines := INTRO if mode==Mode.SOLO else DUEL
	var row: Array = lines[line] if line<lines.size() else ["Тренировка","¼ мили   •   Одиночный заезд\nЗадача — пересечь финишную черту."]
	if g.Fleet.CARS[g.Fleet.active(g.records)].group!="A":
		row = ["Саня","Выбери в гараже машину класса A."]
	var font := ThemeDB.fallback_font
	g.draw_string(font,Vector2(46,567),row[0],HORIZONTAL_ALIGNMENT_LEFT,600,31,g.GOLD)
	g.draw_multiline_string(font,Vector2(46,616),row[1],HORIZONTAL_ALIGNMENT_LEFT,805,26)
	if line<lines.size():
		for i in lines.size():
			g.draw_rect(Rect2(875+59*i,560,50,5),g.GOLD if i<=line else Color("505561"))


func results(g) -> void:
	var solo := mode==Mode.SOLO
	var won: bool = not solo and g.player.finish<g.bot.finish
	var title := "Тренировка завершена" if solo else ("Глава пройдена" if won else "Кирилл победил")
	if not solo and g.player.finish==g.bot.finish: title = "Ничья"
	g.caption("ПЕРВЫЙ ВЫЕЗД    /    ¼ МИЛИ",640,111,21,g.GOLD)
	g.caption(title,640,179,41)
	g.caption("Вы    %.3f с" % g.player.finish,640 if solo else 403,258,37,g.ICE)
	if not solo: g.caption("Кирилл    %.3f с" % g.bot.finish,860,258,37)
	g.caption("18,3 м   %.3f с      •      Реакция   %.3f с      •      %.1f км/ч" % [g.player.split,g.player.reaction,g.player.speed*3.6],640,313,24)
	var note := "Попробуй ещё раз или измени настройки в гараже."
	var status := "Попытки бесплатные"
	if solo:
		note = "Саня   /   Теперь есть время, с которым можно сравнить следующий заезд"
		if g.player.spin_meters>0.01: note = "Саня   /   Была пробуксовка. Попробуй стартовать с меньших оборотов."
		elif cut_time>0.2: note = "Саня   /   На отсечке %.2f с. Попробуй переключаться раньше." % cut_time
		status = "На карте открыт Кирилл"
	elif won:
		note = "Кирилл   /   Ладно, место твоё. Увидимся на кубке"
		status = "+%d ₽" % reward if reward else "Награда уже получена"
	g.caption(note,640,390,24)
	g.caption("Ошибка сохранения" if g.save_failed else status,640,456,26,g.GOLD)
