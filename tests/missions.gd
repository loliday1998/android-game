extends "res://tests/strip.gd"

const Tasks = preload("res://missions.gd")
const Wallet = Tasks.Parts.Tyres


func boot() -> void:
	if game: game.free()
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)


func choose(row: int) -> void:
	for node in game.get_children():
		if node is Button and node.visible and node.position == Vector2(980,148+173*row):
			node.pressed.emit()
			return
	assert(false)


func lot(index: int) -> void:
	press("На трассу  ›")
	press(game.label_for(index))
	press("К соперникам")


func finish(delay: int, expected: int, hold := false) -> void:
	var before := Wallet.balance(game.records)
	for i in 6500:
		if i%240==0: await process_frame
		if i==158+delay: touch(0,game.GAS,true)
		if game.player.should_shift() and (not hold or game.player.longest_cut>=0.5):
			touch(1,game.UP,true)
			touch(1,game.UP,false)
		game._physics_process(DT)
		if game.screen==game.Screen.RESULT: break
	assert(game.screen==game.Screen.RESULT)
	print("finish ",game.player.finish," vs ",game.bot.finish," limiter ",game.player.longest_cut," bonus ",game.parking.bonus)
	assert(game.parking.bonus==expected)
	press("Телеметрия")
	press("К результатам")
	game.parking.settle(game)
	assert(Wallet.balance(game.records)==before+game.parking.reward+expected)


func run() -> void:
	var phase := OS.get_environment("MISSION_PHASE")
	if phase: path = "user://missions-restart-test.cfg"
	if phase!="read":
		var cfg := ConfigFile.new()
		cfg.set_value("garage","vaz_2107",true)
		cfg.set_value("wallet","rubles",0)
		cfg.save(path)
		boot()
		lot(0)
		press("Задания")
		choose(1)
		assert(Tasks.active(game.records)=="seven")
		choose(1)
		assert(Tasks.active(game.records)=="")
		choose(2)
		choose(0)
		await snap("missions")
		press("Назад")
		press("Заезд")
		assert(game.parking.mission=="stock")
		press("В гараж")
		boot()
		assert(Wallet.balance(game.records)==0 and Tasks.active(game.records)=="stock")
		lot(1)
		press("Заезд")
		assert(game.parking.mission=="")
		press("В гараж")
		game.records.set_value("parts","t15",true)
		game.records.set_value("vaz_21099","turbo","t15")
		lot(0)
		press("Заезд")
		assert(game.player.motor.setup.ids.turbo=="t15" and game.parking.mission=="")
		press("В гараж")
		boot()
		lot(0)
		press("Заезд")
		await finish(700,0)
		assert(Tasks.active(game.records)=="stock")
		press("Реванш")
		await finish(0,300)
		await snap("mission-win")
		if phase=="write":
			print("WRITE PASS")
			quit()
			return
	boot()
	assert(Wallet.balance(game.records)==480 and game.records.get_value("missions","stock",false))
	assert(Tasks.active(game.records)=="")
	lot(0)
	press("Заезд")
	await finish(0,0)
	press("В гараж")
	press("›")
	lot(0)
	press("Задания")
	choose(1)
	press("Назад")
	press("Заезд")
	await finish(700,250)
	assert(game.player.finish>game.bot.finish)
	press("В гараж")
	lot(1)
	press("Задания")
	choose(2)
	press("Назад")
	press("Заезд")
	await finish(0,0,true)
	assert(game.player.longest_cut>0.3)
	press("Реванш")
	await finish(0,450)
	boot()
	for id in Tasks.TASKS: assert(game.records.get_value("missions",id,false))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("MISSIONS PASS")
	quit()
