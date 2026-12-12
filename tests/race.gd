# godot --headless --script res://tests/race.gd
extends SceneTree

const DT := 1.0 / 60
var game
var path := "user://race-test-%d.cfg" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("run")


func press(title: String) -> void:
	for node in game.get_children():
		if node is Button and node.visible and node.text == title:
			node.pressed.emit()
			return
	assert(false, title)


func touch(id: int, area: Rect2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = area.get_center()
	event.pressed = down
	game._input(event)


func drive(threshold: float) -> float:
	assert(game.elapsed == -3 and game.player.gear == 1 and game.pedals.is_empty())
	for step in range(180):
		if step == 158:
			touch(0, game.GAS, true)
		game._physics_process(DT)
	assert(game.elapsed == 0 and game.player.meters == 0 and game.bot.meters == 0)
	assert(is_equal_approx(game.player.rpm, 2220.0))
	for step in range(9000):
		if game.player.road_rpm(game.player.gear) >= threshold and game.player.gear < 5:
			touch(1, game.UP, true)
			touch(1, game.UP, false)
			assert(game.pedals.has(0))
		game._physics_process(DT)
		if game.screen == game.Screen.RESULT:
			break
	assert(game.screen == game.Screen.RESULT)
	for racer in [game.player, game.bot]:
		assert(racer.meters == game.distance and racer.finish > 0)
		var time: float = racer.finish
		var velocity: float = racer.speed
		racer.advance(DT, game.elapsed, game.distance, true)
		assert(racer.finish == time and racer.speed == velocity)
	print("%.3fm shift %d player %.4f bot %.4f speed %.1f" % [
		game.distance, threshold, game.player.finish, game.bot.finish, game.player.speed * 3.6])
	return game.player.finish


func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	press("На трассу  ›")
	assert(game.selected == 0)
	press("Назад")
	press("На трассу  ›")
	var times := []
	for i in range(3):
		press(game.label_for(i))
		press("К соперникам")
		press("Заезд")
		assert(game.distance == [402.336, 804.672, 1609.344][i])
		var finish_text := "%d / %d м" % [roundi(game.distance), roundi(game.distance)]
		assert(game.View.progress(0, game.distance) == "0 / %d м" % roundi(game.distance))
		assert(game.View.progress(game.distance - 0.001, game.distance) != finish_text)
		assert(game.View.progress(game.distance, game.distance) == finish_text)
		await process_frame
		await process_frame
		var good := drive(game.player.engine.shift_hint)
		times.append(good)
		await process_frame
		await process_frame
		press("Реванш")
		assert(game.selected == i and game.player.finish < 0 and game.bot.finish < 0)
		assert(drive(3500) > good)
		assert(game.best() == good)
		press("К соперникам")
		press("Назад")
		await process_frame
	game.records.clear()
	assert(game.records.load(path) == OK)
	for i in range(3):
		game.choose(i)
		assert(is_equal_approx(game.best(), times[i]))
	press("К соперникам")
	press("Заезд")
	touch(0, game.GAS, true)
	for step in range(900):
		game._physics_process(DT)
	assert(game.player.rpm >= game.player.engine.limit - 150 and game.player.speed < 15)
	touch(1, game.UP, true)
	assert(game.player.gear == 2 and game.pedals.has(0))
	touch(1, game.UP, false)
	touch(0, game.GAS, false)
	assert(game.pedals.is_empty())
	for step in range(120):
		game._physics_process(DT)
	touch(1, game.DOWN, true)
	assert(game.player.gear == 1)
	press("В гараж")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS")
	quit()
