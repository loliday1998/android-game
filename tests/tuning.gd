# godot --headless --script res://tests/tuning.gd
extends SceneTree

var game
var path := "user://tuning-test-%d.cfg" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("run")


func reopen() -> void:
	if game:
		game.free()
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.best() == 17.5)


func check(front: bool, rear: bool) -> void:
	var car = game.vehicle
	assert(car.visible)
	assert(car.get_node("FrontBumper").visible == front)
	assert(car.get_node("RearBumper").visible == rear)
	assert((car.get_node("FrontBumper").texture != null) == front)
	assert((car.get_node("RearBumper").texture != null) == rear)
	assert(car.get_node("FrontWheel").position == Vector2(1659, 586))
	assert(car.get_node("RearWheel").position == Vector2(465, 586))


func press(title: String, side := "") -> void:
	if side != "":
		press("Передний бампер" if side=="front" else "Задний бампер")
	for node in game.get_children():
		if node is Button and node.visible and node.text == title:
			node.pressed.emit()
			return
	assert(false, title)


func capture(label: String) -> void:
	if OS.get_environment("CAPTURE_DIR").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("CAPTURE_DIR").path_join(label + ".png"))


func run() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("times", "0", 17.5)
	legacy.save(path)
	reopen()
	check(true, true)
	await capture("garage")
	var index := 0
	for combination in [[true,true], [false,true], [true,false], [false,false], [true,true]]:
		var front: bool = combination[0]
		var rear: bool = combination[1]
		press("Внешний тюнинг")
		press("Обвес")
		press("Штатный" if front else "Снять", "front")
		press("Штатный" if rear else "Снять", "rear")
		check(front, rear)
		await capture("config%d" % index)
		reopen()
		check(front, rear)
		press("На трассу  ›")
		press("К соперникам")
		press("Заезд")
		check(front, rear)
		await capture("track%d" % index)
		game.vehicle.roll(1.0)
		assert(game.vehicle.get_node("RearWheel").rotation != 0)
		assert(game.vehicle.get_node("FrontWheel").rotation == game.vehicle.get_node("RearWheel").rotation)
		press("В гараж")
		index += 1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("TUNING PASS")
	game.free()
	await create_timer(0.35).timeout
	quit()
