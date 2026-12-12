extends "res://tests/tuning.gd"

var cues := []
var capture_bus := AudioEffectCapture.new()


func measure(label: String, seconds: float, silent := false) -> float:
	capture_bus.clear_buffer()
	await create_timer(seconds).timeout
	var samples := capture_bus.get_buffer(capture_bus.get_frames_available())
	assert(samples.size() > 0)
	var peak := 0.0
	for sample in samples:
		peak = maxf(peak, absf(sample.x))
	print(label, " peak ", peak)
	assert(peak < 1 and (peak < 0.0001 if silent else peak > 0.001))
	return peak


func run() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("times", "0", 17.5)
	legacy.save(path)
	reopen()
	press("Настройки")
	for i in range(4):
		game.volume_changed(65 + i, game.sound.BUSES[i])
	reopen()
	for i in range(4):
		var bus = game.sound.BUSES[i]
		assert(game.records.get_value("audio", bus) == 65 + i)
		game.volume_changed(100, bus)
	capture_bus.buffer_length = 4
	AudioServer.add_bus_effect(0, capture_bus)
	await create_timer(0.35).timeout
	game.sound.played.connect(func(cue): cues.append(cue))
	press("Внешний тюнинг")
	press("Обвес")
	await measure("click", 0.5)
	press("Снять", "front")
	await measure("part", 0.4)
	press("Назад")
	press("Назад")
	press("На трассу  ›")
	press("К соперникам")
	press("Заезд")
	game.set_physics_process(true)
	assert(game.sound.motors.size() == 2)
	for layer in game.sound.motors[0].voices:
		assert(layer.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	await measure("count", 0.35)
	var idle := await measure("idle", 0.35)
	game.pointer(0, game.GAS.get_center(), true)
	await measure("rev", 1.8)
	assert(game.player.limiting)
	await measure("cut + green", 0.8)
	assert(cues.count("count") == 3 and cues.count("green") == 1)
	assert(game.sound.motors[0].gain > idle)
	game.pointer(0, Vector2.ZERO, false)
	await measure("release", 0.5)
	assert(game.sound.motors[0].gain < 0.13)
	game.pointer(1, game.DOWN.get_center(), true)
	assert(not cues.has("shift"))
	game.pointer(0, game.GAS.get_center(), true)
	game.player.speed = 13
	await measure("road", 0.9)
	assert(game.sound.tires.volume_linear > 0)
	var before = game.player.rpm
	game.pointer(1, game.UP.get_center(), true)
	game.pointer(1, game.UP.get_center(), true)
	await measure("shift", 0.55)
	assert(cues.count("shift") == 1 and game.player.rpm < before)
	game.player.meters = game.distance - 0.01
	game.bot.meters = game.distance - 0.01
	await measure("finish", 0.65)
	assert(cues.count("finish") == 1 and game.sound.motors.is_empty())
	press("Реванш")
	await measure("restart", 0.35)
	assert(cues.count("count") == 4 and game.sound.motors.size() == 2)
	press("В гараж")
	await create_timer(0.25).timeout
	await measure("garage", 0.3, true)
	AudioServer.remove_bus_effect(0, 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("AUDIO PASS")
	quit()
