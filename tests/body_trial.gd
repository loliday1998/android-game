# Optional visual test. Set CAPTURE_DIR to an existing directory and run
# godot --audio-driver Dummy --script res://tests/body_trial.gd
extends "res://tests/kit.gd"

const BODY := preload("res://tests/fixtures/vaz_21099/body.png")
const MASK := preload("res://tests/fixtures/vaz_21099/paint_mask.png")
const BLUE := preload("res://tests/fixtures/vaz_21099/blue.gdshader")


func inspect_car(label: String, front: String, rear: String, skirt: String) -> void:
	check(front != "none", rear != "none")
	verify(front, rear, skirt)
	var car = game.vehicle
	for layer in ["Body", "Fenders"]:
		var sprite = car.get_node(layer)
		assert(sprite.texture == BODY)
		assert(sprite.material.get_shader_parameter("panels") == MASK)
		assert(sprite.material.get_shader_parameter("paint") == car.paint)
		assert(sprite.transform.is_equal_approx(car.get_node("Body").transform))
	assert(game.rival.get_node("Body").texture != BODY)
	if car.paint == 0:
		match_blue()
	await process_frame
	await capture("trial-" + label)


# Apply only to the trial car in native blue. Reconfiguring the kit or paint
# rebuilds its regular materials in the production scene.
func match_blue() -> void:
	assert(game.vehicle.paint == 0)
	for slot in game.vehicle.mounts:
		var part = game.vehicle.equipped[slot]
		if part.has("mask"):
			var material := ShaderMaterial.new()
			material.shader = BLUE
			material.set_shader_parameter("panels", load(part.mask))
			material.set_shader_parameter("base_luma", {"front": 0.27, "rear": 0.37, "skirt": 0.40}[slot])
			game.vehicle.mounts[slot].material = material


func run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("times", "0", 17.5)
	cfg.save(path)
	reopen()
	# Only the player in this instance gets the experimental artwork.
	assert(BODY.get_size() == Vector2(2048, 690) and MASK.get_size() == BODY.get_size())
	for layer in ["Body", "Fenders"]:
		var sprite = game.vehicle.get_node(layer)
		game.vehicle.get_node("Body/Reflections").hide()
		sprite.texture = BODY
		sprite.material.set_shader_parameter("panels", MASK)

	await inspect_car("stock", "front_stock", "rear_stock", "none")
	press("Внешний тюнинг")
	press("Обвес")
	press("Спортивный", "front")
	press("Назад")
	press("Назад")
	await inspect_car("garage", "front_sport", "rear_stock", "none")
	press("Внешний тюнинг")
	press("Покраска")
	press("Белый")
	press("Назад")
	press("Назад")
	assert(game.vehicle.paint == 2)
	await inspect_car("white", "front_sport", "rear_stock", "none")
	press("На трассу  ›")
	press("К соперникам")
	press("Заезд")
	game.pointer(0, game.GAS.get_center(), true)
	for i in range(1600):
		if game.elapsed >= 0 and game.player.gear < 3 and game.player.road_rpm(game.player.gear) >= 4600:
			game.pointer(1, game.UP.get_center(), true)
			game.pointer(1, game.UP.get_center(), false)
		game._physics_process(1.0 / 60)
		if game.player.meters >= 168:
			break
	assert(game.player.meters >= 168 and game.player.gear == 3 and game.vehicle.paint == 2)
	await inspect_car("track", "front_sport", "rear_stock", "none")
	press("В гараж")
	press("Внешний тюнинг")
	press("Обвес")
	press("Снять", "front")
	press("Снять", "rear")
	await inspect_car("bare", "none", "none", "none")
	press("Спортивный", "front")
	press("Спортивный", "rear")
	press("Порог")
	press("Спортивная")
	press("Назад")
	press("Покраска")
	press("Синий")
	await inspect_car("kit-blue", "front_sport", "rear_sport", "skirt_sport")
	press("Красный")
	press("Назад")
	press("Посадка")
	for pair in [[0, 0], [-50, -50], [-50, 25], [25, -50], [25, 25]]:
		game.set_height(pair[0], "front")
		game.set_height(pair[1], "rear")
		assert(game.vehicle.get_node("Fenders").visible == (pair.min() < 0))
		await inspect_car("kit-%d-%d" % pair, "front_sport", "rear_sport", "skirt_sport")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.free()
	await create_timer(0.35).timeout
	print("BODY TRIAL PASS")
	quit()
