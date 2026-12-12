extends "res://tests/garage.gd"


func frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func sample(image: Image, point: Vector2) -> Color:
	return image.get_pixelv(Vector2i(game.vehicle.get_node("Body").to_global(point)))


func compare(clear: Image, dark: Image, classic: bool) -> void:
	var seat := Vector2(933,197) if classic else Vector2(1020,211)
	var pillar := Vector2(996,175) if classic else Vector2(955,185)
	for point in [seat,Vector2(812,168)]:
		var before := sample(clear,point).get_luminance()
		var after := sample(dark,point).get_luminance()
		print(point," ",before," -> ",after)
		assert(after < before)
	for point in [pillar,Vector2(800,393),Vector2(150,185),Vector2(1400,275)]:
		assert(sample(clear,point)==sample(dark,point))


func run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("times","0",17.5)
	cfg.set_value("garage","vaz_2107",true)
	cfg.save(path)
	reopen()
	for classic in [false,true]:
		if classic: press("›")
		assert(game.vehicle.classic==classic and game.vehicle.darkness==0)
		var clear := {}
		for value in [0,70]:
			press("Внешний тюнинг")
			press("Тонировка")
			for node in game.get_children():
				if node is HSlider and node.visible: node.value=value
			press("Назад")
			press("Покраска")
			for location in ["booth","garage"]:
				var image := await frame()
				if not value: clear[location]=image
				else: compare(clear[location],image,classic)
				var dir := OS.get_environment("CAPTURE_DIR")
				if dir: image.save_png(dir.path_join("%s-%s-%d.png" % [game.vehicle.model,location,value]))
				if location=="booth":
					press("Назад")
					press("Назад")
		press("Внешний тюнинг")
		press("Посадка")
		adjust("front",-50)
		adjust("rear",25)
		press("Назад")
		press("Назад")
		reopen()
		press("На трассу  ›")
		press("К соперникам")
		press("Заезд")
		var glass = game.vehicle.get_node("Body/Glass")
		assert(glass.global_transform==game.vehicle.get_node("Body").global_transform)
		assert(is_equal_approx(glass.modulate.a,0.70))
		assert(glass.texture.resource_path.contains("/"+game.vehicle.model+"/"))
		press("В гараж")
		game.set_tint(35 if classic else 55)
	reopen()
	assert(game.vehicle.darkness==35)
	press("‹")
	assert(game.vehicle.darkness==55)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("GLAZING PASS")
	quit()
