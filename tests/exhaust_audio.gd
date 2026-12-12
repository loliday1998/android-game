extends "res://tests/audio.gd"

const P = preload("res://cars/parts.gd")


func run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("times","0",17.5)
	cfg.save(path)
	reopen()
	capture_bus.buffer_length = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Engines"),capture_bus)
	var levels := []
	for id in ["quiet","straight","quiet"]:
		P.change(game.records,"muffler",id,true)
		P.change(game.records,"muffler",id,false)
		game.start()
		game.bot.finish = 0.0
		game.player.rpm = 3000.0
		game.player.engine_load = 1.0
		for i in 60:
			game.sound.update(1.0/60,1.0)
		await create_timer(0.25).timeout
		capture_bus.clear_buffer()
		await create_timer(0.5).timeout
		var samples := capture_bus.get_buffer(capture_bus.get_frames_available())
		assert(samples.size()>0)
		var total := 0.0
		var peak := 0.0
		for sample in samples:
			total += sample.x*sample.x
			peak = maxf(peak,absf(sample.x))
		var rms := sqrt(total/samples.size())
		print(id, " RMS ", rms," peak ",peak)
		assert(peak < 1 and rms > 0)
		levels.append(rms)
		press("В гараж")
	assert(levels[1] > levels[0])
	AudioServer.remove_bus_effect(AudioServer.get_bus_index("Engines"),0)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(0.35).timeout
	print("EXHAUST PASS")
	quit()
