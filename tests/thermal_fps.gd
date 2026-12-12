# godot --headless --fixed-fps 30 -s tests/thermal_fps.gd (repeat with 60 and 120)
extends "res://tests/race.gd"

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	press("На трассу  ›")
	press("К соперникам")
	press("Заезд")
	assert(game.player.motor != game.bot.motor)
	var frames := Engine.get_process_frames()
	var ticks := 0
	var peak := 85.0
	while game.player.finish<0:
		await physics_frame
		if ticks==158: touch(0,game.GAS,true)
		if game.player.should_shift():
			touch(1,game.UP,true)
			touch(1,game.UP,false)
		peak = maxf(peak,game.player.motor.coolant)
		ticks += 1
		assert(ticks<2000)
	print("frames ",Engine.get_process_frames()-frames," ticks ",ticks," ET ",game.player.finish," coolant ",game.player.motor.coolant," peak ",peak," rival ",game.bot.motor.coolant)
	assert(absf(game.player.motor.coolant-89.46)<0.02)
	assert(game.bot.motor.coolant!=game.player.motor.coolant)
	press("В гараж")
	var start: float = game.temperatures.vaz_21099
	for i in 3600: await physics_frame
	print("60s garage ",game.temperatures.vaz_21099)
	assert(game.temperatures.vaz_21099<start)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
