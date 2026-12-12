extends "res://tests/strip.gd"

const Opp = preload("res://cars/opponents.gd")
const Wallet = Opp.Parts.Tyres
var expected := 0


func boot() -> void:
	if game: game.free()
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	assert(Wallet.balance(game.records)==expected)


func finish(index: int, win: bool) -> void:
	var rank: int = game.parking.rank
	var d: Dictionary = game.ai
	assert(game.distance==game.LENGTHS[index] and game.bot.motor.setup.car==d.car)
	assert(game.rival.model==d.car and game.rival.paint==d.paint)
	assert(game.bot.motor.ratios[5]==d.get("final",Opp.Fleet.CARS[d.car].final))
	for slot in d.parts: assert(game.bot.motor.setup.ids[slot]==d.parts[slot])
	for i in 6000:
		if i%150==0: await process_frame
		if i==(158 if win else 840): touch(0,game.GAS,true)
		if game.player.should_shift(): touch(1,game.UP,true)
		game._physics_process(DT)
		if game.screen==game.Screen.RESULT: break
	assert(game.screen==game.Screen.RESULT)
	print(index," ",d.name," ",game.player.finish," vs ",game.bot.finish," +",game.parking.reward," balance ",Wallet.balance(game.records))
	assert(abs(game.bot.finish-d.times[index])<0.002)
	assert((game.player.finish<game.bot.finish)==win)
	expected += Opp.WIN[index][rank] if win else Opp.FINISH[index]
	assert(Wallet.balance(game.records)==expected)
	press("Телеметрия")
	press("К результатам")
	game.parking.settle(game)
	assert(Wallet.balance(game.records)==expected)
	var disk := ConfigFile.new()
	assert(disk.load(path)==OK and Wallet.balance(disk)==expected)


func run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("wallet","rubles",0)
	cfg.save(path)
	boot()
	for index in 3:
		if index==2:
			boot()
			assert(expected>=900)
			press("Тюнинг")
			press("Наддув")
			press("Купить за 900 ₽")
			press("Установить")
			expected -= 900
			boot()
			assert(Opp.Parts.installed(game.records,"turbo")=="t15")
		press("На трассу  ›")
		press(game.label_for(index))
		press("К соперникам")
		press("‹")
		assert(game.parking.rank==2)
		press("›")
		press("Назад")
		assert(game.selected==index)
		press("К соперникам")
		press("Заезд")
		touch(0,game.GAS,true)
		for frame in 340: game._physics_process(DT)
		assert(game.player.meters>0)
		press("В гараж")
		assert(Wallet.balance(game.records)==expected)
		press("На трассу  ›")
		press("К соперникам")
		for rank in 3:
			assert(game.screen==game.Screen.PARKING and game.selected==index and game.parking.rank==rank)
			# Idle in the lot between drivers so accumulated heat does not change the benchmark.
			game._physics_process(180.0)
			if index==0: await snap("parking%d" % rank)
			press("Заезд")
			await finish(index,rank!=2)
			if rank==0:
				if index==0: await snap("race-reward")
				var opponent: String = game.ai.name
				press("Реванш")
				assert(game.ai.name==opponent and game.player.finish<0 and not game.parking.settled)
				await finish(index,false)
			press("К соперникам")
			assert(game.parking.rank==rank and game.selected==index)
			press("›")
		press("Назад")
		press("Назад")
	boot()
	for i in 3: assert(game.records.has_section_key("times",str(i)))
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(.4).timeout
	print("PARKING PASS")
	quit()
