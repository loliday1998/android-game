extends "res://tests/strip.gd"

const P = preload("res://progress.gd")
var date := "2026-01-01"


func boot() -> void:
	if game: game.free()
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	game.progress.clock = func(): return date
	root.add_child(game)
	game.set_physics_process(false)


func balance() -> int:
	return P.Wallet.balance(game.records)


func lot(index: int) -> void:
	press("На трассу  ›")
	press(game.label_for(index))
	press("К соперникам")


func check_cycle() -> void:
	var start := balance()
	press("Ежедневная награда")
	var bad_path: String = game.save_path
	game.save_path = "user://missing-directory/cannot-write.cfg"
	press("Забрать")
	assert(game.save_failed and balance()==start and P.available(game.records,date))
	game.save_path = bad_path
	press("Забрать")
	game.progress.claim(game,"login","",date)
	assert(balance()==start+50)
	boot()
	assert(not P.available(game.records,date) and balance()==start+50)
	date = "2026-01-04"
	press("Ежедневная награда")
	assert(P.position(game.records)==1)
	press("Забрать")
	date = "2026-01-02"
	boot()
	press("Ежедневная награда")
	game.progress.claim(game,"login","",date)
	assert(balance()==start+125)
	for d in range(5,11):
		date = "2026-01-%02d" % d
		game._process(2)
		if d==6: await snap("daily-reward")
		if d==10: assert(P.position(game.records)==0)
		press("Забрать")
	assert(balance()==start+1050)
	print("Login cycle PASS ",balance()-start)


func events() -> void:
	press("Внешний тюнинг")
	press("Покраска")
	press("Винил")
	var editor = game.get_child(-1)
	editor.add_art(editor.Catalog.code(0,0))
	editor.apply(false)
	assert(P.count(game.records,"daily","vinyl")==0)
	press("Винил")
	editor = game.get_child(-1)
	editor.add_art(editor.Catalog.code(0,0))
	editor.apply(true)
	assert(P.count(game.records,"daily","vinyl")==1)
	press("Назад")
	press("Назад")
	lot(0)
	press("Заезд")
	press("В гараж")
	assert(P.count(game.records,"daily","finish")==0)
	lot(0)
	press("Заезд")
	drive(5900)
	game.parking.settle(game)
	assert(P.count(game.records,"daily","finish")==1)
	press("К соперникам")
	press("Задания")
	press("Ежедневные")
	await snap("daily-goals")
	press("Миссии")
	await snap("daily-career")
	press("Назад")
	press("Заезд")
	drive(5900)
	assert(P.count(game.records,"career","routes")==1)
	assert(P.count(game.records,"daily","finish")==2)
	press("К соперникам")
	press("Задания")
	press("Ежедневные")
	var before := balance()
	press("Забрать")
	game.progress.claim(game,"daily","finish",date)
	assert(balance()==before+120)
	press("Миссии")
	press("Забрать")
	assert(balance()==before+370)
	game.records.set_value("test","balance",balance())
	game.records.save(path)


func restart() -> void:
	boot()
	assert(balance()==game.records.get_value("test","balance"))
	var before := balance()
	lot(0)
	press("Задания")
	press("Ежедневные")
	game.progress.claim(game,"daily","finish",date)
	game.progress.claim(game,"career","win",date)
	assert(balance()==before)
	date = "2026-01-02"
	game._process(2)
	assert(P.day(game.records)==date and P.route(date)==1)
	for id in P.DAILY: assert(P.count(game.records,"daily",id)==0)
	game.progress.claim(game,"daily","vinyl","2026-01-01")
	assert(balance()==before and game.records.get_value("career","win_paid"))
	press("Назад")
	press("Назад")
	press("Назад")
	for i in [1,2]:
		lot(i)
		press("Заезд")
		drive(5900)
		press("В гараж")
	assert(P.payable(game.records,"career","routes",date)==500)
	assert(P.payable(game.records,"daily","route",date)==100)
	press("Город")
	press("Автосалон")
	before = balance()
	press("Купить за 1 500 ₽")
	boot()
	assert(balance()==before-1500 and P.payable(game.records,"career","seven",date)==300)
	print("Event rewards and rollover PASS")


func run() -> void:
	var phase := OS.get_environment("DAILY_PHASE")
	if phase: path = "user://daily-restart-test.cfg"
	if phase!="read":
		var old := ConfigFile.new()
		old.set_value("garage","vaz_2107",true)
		old.set_value("vaz_2107","paint",2)
		old.set_value("wallet","rubles",2400)
		old.set_value("times","0",17.25)
		old.set_value("missions","active","stock")
		old.save(path)
		boot()
		await snap("daily-garage")
		await check_cycle()
		boot()
		assert(P.count(game.records,"career","seven")==1 and balance()==3450)
		assert(game.records.get_value("vaz_2107","paint")==2 and game.best()==17.25)
		assert(game.records.get_value("missions","active")=="stock")
		date = "2026-01-01"
		ConfigFile.new().save(path)
		boot()
		await events()
		if phase=="write":
			print("DAILY WRITE PASS")
			quit()
			return
	restart()
	print("DAILY PASS")
	game.free()
	quit()
