extends "res://tests/garage.gd"


func verify_hubs() -> void:
	var v = game.vehicle
	v.roll(0.35)
	for axle in ["Front","Rear"]:
		var wheel = v.get_node(axle+"Wheel")
		var brake = v.get_node(axle+"Brake")
		assert(brake.position==wheel.position and wheel.position.y==586)
		assert(brake.rotation==0 and wheel.rotation!=0)
		assert(brake.get_index()<wheel.get_index())
		assert(brake.region_rect.get_center()==brake.material.get_shader_parameter("center"))
	v.roll(0)
	for slot in v.mounts:
		var part = v.equipped[slot]
		var sprite = v.mounts[slot]
		var pose = v.get_node("Body").transform.translated_local(part.offset).scaled_local(part.get("scale",Vector2.ONE))
		assert(sprite.transform.is_equal_approx(pose))
		if part.has("sheet_mask"):
			assert(sprite.material.get_shader_parameter("sheet_mask")==part.sheet_mask)
		if part.has("sheet_mask") or part.has("mask"):
			assert(sprite.material.get_shader_parameter("paint")==v.paint)


func run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("times","0",17.5)
	cfg.save(path)
	reopen()
	for car in ["vaz_21099","vaz_2107"]:
		var classic: bool = car=="vaz_2107"
		cfg.set_value("garage",car,true)
		cfg.set_value("garage","active",car)
		cfg.set_value(car,"rim",1)
		game.records = cfg
		game.show_screen(game.Screen.PAINT)
		for index in 5:
			for slot in game.vehicle.mounts:
				var all = game.vehicle.Catalog.options(slot,classic)
				var choice: int = (int(index>=2) if slot.ends_with("_arch") else index)
				cfg.set_value(car,slot,all[choice].id)
			for color in [2,1,3]:
				cfg.set_value(car,"paint",color)
				game.vehicle.configure(cfg)
				verify_hubs()
				await snapshot("%s-%d-%d" % [car,index,color])
		cfg.set_value(car,"front",car+"_front_bumper_rally")
		cfg.set_value(car,"rear",car+"_rear_bumper_oem_plus")
		cfg.set_value(car,"paint",1)
		for pair in [[0,0],[-50,0],[0,-50],[-50,-50]]:
			cfg.set_value(car,"front_mm",pair[0])
			cfg.set_value(car,"rear_mm",pair[1])
			game.vehicle.configure(cfg)
			game.show_screen(game.Screen.GARAGE_VIEW)
			var key := "%s_%d_%d" % [car,pair[0],pair[1]]
			verify_hubs()
			await snapshot(key+"-garage")
			var equipment: Dictionary = game.vehicle.equipped.duplicate(true)
			press("На трассу  ›")
			press("К соперникам")
			press("Заезд")
			assert(game.vehicle.equipped==equipment and game.vehicle.rim==1 and game.vehicle.paint==1)
			assert(game.vehicle.heights.front==pair[0] and game.vehicle.heights.rear==pair[1])
			verify_hubs()
			await snapshot(key+"-track")
			if classic and pair==[-50,-50]:
				touch_gas_and_shift()
				print("HUD sample ",game.player.motor.coolant)
				await snapshot("coolant-dash")
			press("В гараж")
	print("FIT PASS")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(.4).timeout
	quit()


func touch_gas_and_shift() -> void:
	for frame in 1100:
		if frame==158: game.pointer(1,game.GAS.get_center(),true)
		if game.player.should_shift(): game.pointer(2,game.UP.get_center(),true)
		game._physics_process(1.0/60)
