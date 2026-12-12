extends "res://tests/race.gd"


func snap(label: String) -> void:
	if OS.get_environment("CAPTURE_DIR").is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var filename := OS.get_environment("CAPTURE_DIR").path_join(label + ".png")
	assert(root.get_texture().get_image().save_png(filename) == OK)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	press("На трассу  ›")
	press("К соперникам")
	press("Заезд")
	await snap("start")
	touch(0, game.GAS, true)
	var captured := false
	for i in range(1600):
		if game.elapsed >= 0 and game.player.road_rpm(game.player.gear) >= 4600 and game.player.gear < 3:
			var gear: int = game.player.gear
			touch(1, game.UP, true)
			touch(1, game.UP, false)
			assert(game.player.gear == gear + 1 and game.pedals.has(0))
		game._physics_process(DT)
		if i == 210: # Half a second after a full-throttle launch.
			assert(game.player.slip_speed > 0 and game.sound.tires.pitch_scale > 1)
			assert(game.vehicle.get_node("FrontWheel").rotation != game.vehicle.get_node("RearWheel").rotation)
			assert(not game.player.should_shift())
		if game.player.gear == 3 and game.player.meters >= 168 and not captured:
			print(game.player.meters, " m, ", game.player.speed * 3.6, " km/h, delta ", game.bot.meters - game.player.meters)
			assert(game.rival.position.x >= 0 and game.rival.position.x + 2048 * game.rival.scale.x < 1280)
			assert(game.vehicle.position.x >= 0 and game.vehicle.position.x + 2048 * game.vehicle.scale.x < 1280)
			await snap("third")
			captured = true
			break
	assert(captured)
	press("В гараж")
	game.free()
	await create_timer(0.35).timeout
	quit()
