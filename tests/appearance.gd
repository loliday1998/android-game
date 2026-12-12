extends "res://tests/tuning.gd"


func adjust(slot: String, mm: int) -> void:
	for child in game.get_children():
		if child is HSlider and child.visible and child.name == slot + "_slider":
			child.value = mm
			assert(game.vehicle.heights[slot] == mm)
			return
	assert(false)


func run() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("times", "0", 17.5)
	legacy.save(path)
	reopen()
	assert(game.vehicle.heights == {"front": 0, "rear": 0})
	for stock in [true, false]:
		press("Внешний тюнинг")
		press("Обвес")
		if not stock:
			press("Снять", "front")
			press("Снять", "rear")
		press("Назад")
		press("Покраска")
		for i in [1, 0, 2]:
			press(game.COLORS[i])
			assert(game.vehicle.paint == i)
			await capture("color%d_%d" % [int(stock), i])
		press("Назад")
		press("Посадка")
		for pair in [[0,0], [-50,-50], [-50,0], [0,-50], [25,-50], [-50,25]]:
			adjust("front", pair[0])
			adjust("rear", pair[1])
			check(stock, stock)
			var key := "%d_%d_%d" % [int(stock), pair[0], pair[1]]
			await capture("height" + key)
			reopen()
			press("На трассу  ›")
			press("К соперникам")
			press("Заезд")
			check(stock, stock)
			assert(game.vehicle.paint == 2)
			assert(game.vehicle.heights == {"front": pair[0], "rear": pair[1]})
			await capture("road" + key)
			press("В гараж")
			press("Внешний тюнинг")
			press("Посадка")
		press("Сбросить")
		reopen()
		assert(game.vehicle.heights == {"front": 0, "rear": 0})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("APPEARANCE PASS")
	game.free()
	await create_timer(0.35).timeout
	quit()
