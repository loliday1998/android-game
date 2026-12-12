extends "res://tests/tuning.gd"


func verify(front: String, rear: String, skirt: String) -> void:
	var car = game.vehicle
	var expected := {"front": front, "rear": rear, "skirt": skirt}
	for slot in expected:
		var part = car.equipped[slot]
		var sprite = car.mounts[slot]
		assert(part.id == expected[slot])
		assert(sprite.visible == (part.id != "none"))
		assert(sprite.transform.is_equal_approx(car.get_node("Body").transform.translated_local(part.offset)))
		if part.id.ends_with("_sport"):
			assert(sprite.material.get_shader_parameter("panels").resource_path == part.mask)
			assert(sprite.material.get_shader_parameter("paint") == car.paint)
		else:
			assert(sprite.material == null)


func run() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("times", "0", 17.5)
	legacy.set_value("vaz_21099", "rear", "none")
	legacy.save(path)
	reopen()
	verify("front_stock", "none", "none")
	press("Внешний тюнинг")
	press("Обвес")
	press("Спортивный", "front")
	press("Назад")
	press("Покраска")
	press("Белый")
	press("Назад")
	press("Обвес")
	verify("front_sport", "none", "none")
	await capture("single")
	press("Порог")
	press("Спортивная")
	press("Спортивный", "rear")
	verify("front_sport", "rear_sport", "skirt_sport")
	await capture("white")
	press("Назад")
	press("Покраска")
	press("Красный")
	press("Назад")
	press("Обвес")
	await capture("full")
	game.set_height(-50, "front")
	game.set_height(25, "rear")
	verify("front_sport", "rear_sport", "skirt_sport")
	await capture("angled")
	press("Штатный", "rear")
	reopen()
	verify("front_sport", "rear_stock", "skirt_sport")
	press("На трассу  ›")
	press("К соперникам")
	press("Заезд")
	verify("front_sport", "rear_stock", "skirt_sport")
	await capture("mixed")
	press("В гараж")
	press("Внешний тюнинг")
	press("Обвес")
	press("Порог")
	press("Без накладки")
	verify("front_sport", "rear_stock", "none")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("KIT PASS")
	game.free()
	await create_timer(0.35).timeout
	quit()
