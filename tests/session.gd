extends "res://tests/garage.gd"
const P = preload("res://cars/parts.gd")


func run() -> void:
	var cfg := P.Fleet.stock(P.Fleet.SEVEN)
	cfg.set_value("times","0",17.5)
	cfg.set_value("wallet","rubles",5000)
	cfg.set_value("vaz_2107","rim",3)
	cfg.save(path)
	reopen()
	await snapshot("aligned")
	press("На трассу  ›")
	press("Старт")
	var snapped := false
	for i in 2000:
		if i%100==0: await process_frame
		if i==191: game.pointer(1,game.GAS.get_center(),true)
		if game.player.should_shift():
			game.pointer(2,game.UP.get_center(),true)
		if game.player.gear==2 and game.player.rpm>5000 and not snapped:
			await snapshot("zone")
			snapped = true
		game._physics_process(1.0/60)
		if game.screen==game.Screen.RESULT: break
	assert(game.player.finish>0 and game.player.split>0 and game.player.reaction>0)
	print("Session ",game.player.finish," split ",game.player.split," zones ",game.player.zones)
	press("Телеметрия")
	await snapshot("log")
	assert(game.logbook.shifts.size()>=2)
	press("К результатам")
	press("В гараж")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(0.35).timeout
	print("SESSION PASS")
	quit()
