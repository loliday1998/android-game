extends "res://tests/garage.gd"


func kit() -> void:
	press("Внешний тюнинг")
	press("Обвес")


func ids() -> Array:
	var result := []
	for slot in game.vehicle.mounts:
		result.append(game.vehicle.equipped[slot].id)
	return result


func run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("times","0",17.5)
	cfg.set_value("garage","vaz_2107",true)
	cfg.save(path)
	reopen()
	var saved := {}
	for car in ["vaz_21099","vaz_2107"]:
		assert(game.vehicle.model==car)
		kit()
		assert(ids().slice(2)==["none","none","none"])
		for tab in ["Передняя арка","Задняя арка"]:
			press(tab)
			press("Расширитель")
		for i in 3:
			for side in ["front","rear"]:
				press(["OEM+","Раллийный","Уличный"][i],side)
				assert(game.vehicle.mounts[side].flip_h==game.vehicle.classic)
			press("Порог")
			press(["OEM+","Раллийная","Уличная"][i])
			await snapshot(car+str(i))
			if i==1:
				game.set_height(-50,"front")
				game.set_height(-50,"rear")
				await snapshot(car+"-rally-low")
				game.set_height(0,"front")
				game.set_height(0,"rear")
		press("Раллийный","front")
		for side in ["front","rear"]:
			var flare = game.vehicle.mounts[side+"_arch"]
			var hub = game.vehicle.get_node("FrontWheel" if side=="front" else "RearWheel")
			var center = flare.transform * Vector2(flare.region_rect.size.x/2,flare.region_rect.size.y)
			assert(abs(center.x-hub.position.x)<1 and abs(center.y-hub.position.y)<1)
		press("OEM+","rear")
		if game.vehicle.classic:
			press("Задняя арка")
			press("Снять")
		saved[car] = ids()
		assert(saved[car][0]==car+"_front_bumper_rally" and saved[car][2]==car+"_side_skirt_street")
		assert(saved[car][4]==("none" if game.vehicle.classic else car+"_rear_arch_flare"))
		game.set_height(-50,"front")
		game.set_height(-50,"rear")
		await snapshot(car+"-low")
		reopen()
		assert(ids()==saved[car])
		press("На трассу  ›")
		press("К соперникам")
		press("Заезд")
		assert(ids()==saved[car])
		press("В гараж")
		press("›")
	reopen()
	assert(ids()==saved["vaz_21099"])
	press("›")
	assert(ids()==saved["vaz_2107"])
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(.3).timeout
	print("BODYKITS PASS")
	quit()
