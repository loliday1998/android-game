extends "res://tests/appearance.gd"


func snapshot(label: String) -> void:
	await process_frame
	await capture(label)


func run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("times","0",17.5)
	cfg.save(path)
	reopen()
	var body = game.vehicle.get_node("Body")
	var image: Image = body.texture.get_image()
	for point in [Vector2i(550,180),Vector2i(820,185),Vector2i(1111,188)]:
		assert(image.get_pixelv(point).a < 0.02)
	for point in [Vector2i(955,185),Vector2i(1020,211),Vector2i(526,242)]:
		assert(image.get_pixelv(point).a > 0.98)
	press("Внешний тюнинг")
	press("Обвес")
	press("Спортивный","front")
	await snapshot("garage-kit")
	press("Назад")
	press("Посадка")
	adjust("front",-30)
	adjust("rear",-15)
	await snapshot("garage-stance")
	press("Назад")
	press("Покраска")
	await snapshot("garage-paint")
	press("Назад")
	press("Назад")
	assert(body == game.vehicle.get_node("Body"))
	await snapshot("garage-home")
	press("Внешний тюнинг")
	press("Покраска")
	for index in range(6):
		press(game.COLORS[index])
		assert(game.vehicle.paint == index)
	press("Назад")
	press("Обвес")
	press("Снять","rear")
	press("Порог")
	press("Спортивная")
	press("Назад")
	press("Назад")
	for restart in [false,true]:
		if restart:
			reopen()
		press("На трассу  ›")
		press("К соперникам")
		press("Заезд")
		check(true,false)
		assert(game.vehicle.equipped.skirt.id == "skirt_sport")
		assert(game.vehicle.equipped.front.id == "front_sport")
		assert(game.vehicle.heights == {"front":-30,"rear":-15})
		assert(game.vehicle.paint == 5)
		press("В гараж")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(0.35).timeout
	print("GARAGE PASS")
	quit()
