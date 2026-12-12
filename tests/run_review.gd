extends "res://tests/strip.gd"

const P = preload("res://cars/parts.gd")


func boot() -> void:
	if game: game.free()
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)


func race(delay := 0) -> void:
	assert(game.screen==game.Screen.RACE)
	var setup := P.snapshot(game.records)
	var r = game.player
	assert(r.motor.setup==setup and r.motor.ratios==setup.ratios)
	assert(r.engine_id==setup.engine and r.engine.limit==setup.limit)
	assert(r.motor.target_pressure()==setup.target)
	assert(r.tyre_grip==P.Tyres.SETS[setup.tyres].grip)
	assert(game.vehicle.model==setup.car)
	for i in 5500:
		if i%240==0: await process_frame
		if i==158+delay: touch(0,game.GAS,true)
		if r.should_shift(): touch(1,game.UP,true)
		game._physics_process(DT)
		if game.screen!=game.Screen.RACE: break
	assert(r.finish>0 and game.bot.finish>0)
	print("RUN ",setup.car," ",setup.ratios," ",game.review.current.result)
	assert(is_equal_approx(game.review.current.result.net+r.reaction,r.finish))


func run() -> void:
	var phase := OS.get_environment("REVIEW_PHASE")
	if phase: path = "user://review-restart-test.cfg"
	if phase!="read":
		var cfg := ConfigFile.new()
		cfg.set_value("garage","vaz_2107",true)
		cfg.set_value("parts","close",true)
		cfg.set_value("vaz_21099","box","close")
		cfg.save(path)
		boot()
		press("На трассу  ›")
		press("К соперникам")
		press("Заезд")
		await race()
		press("Взять за основу")
		await snap("pinned")
		press("Настроить и повторить")
		press("Тюнинг")
		press("КПП и сцепление")
		game.categories["КПП и сцепление"].fields[5].text="4,10"
		press("Применить")
		press("Назад")
		await snap("shortcut")
		press("Повторить   •   Илья   •   ¼ мили")
		assert(game.player.motor.coolant==85.0 and game.review.basis.setup.ratios[5]==3.70)
		assert(is_equal_approx(game.player.motor.ratios[5],4.10))
		await race()
		assert(game.screen==game.Screen.REVIEW and game.review.current.rival_time==game.review.basis.rival_time)
		assert(game.review.details[0].begins_with("Главная пара"))
		await snap("comparison")
		press("›")
		await snap("telemetry-more")
		press("К результатам")
		var money := P.Tyres.balance(game.records)
		var original: String = game.records.encode_to_text()
		press("Сток / сборка")
		while not game.probe.done: await process_frame
		assert(game.probe.failure.is_empty() and game.probe.trials.size()==1)
		assert(game.records.encode_to_text()==original)
		print("TRIALS ",game.probe.trials)
		await snap("probe")
		press("К результатам")
		press("Было / Стало")
		press("К результатам")
		assert(P.Tyres.balance(game.records)==money)
		press("В гараж")
		press("›")
		assert(game.review.saved(game,0).is_empty())
		press("На трассу  ›")
		press("К соперникам")
		press("›")
		press("Заезд")
		await race(52)
		assert(game.player.reaction>0.49)
		press("Взять за основу")
		press("В гараж")
		press("На трассу  ›")
		press(game.label_for(1))
		press("К соперникам")
		press("Заезд")
		await race()
		press("Взять за основу")
		if phase=="write":
			game.free()
			await create_timer(.4).timeout
			print("WRITE PASS")
			quit()
			return
	boot()
	assert(game.review.saved(game,0).setup.car=="vaz_2107")
	assert(game.review.saved(game,1).distance==804.672)
	assert(game.review.saved(game,2).is_empty())
	press("На трассу  ›")
	press("К соперникам")
	press("Основа   •   Денис")
	assert(game.ai.name=="Денис" and game.bot.motor.ratios[5]==4.44)
	await race()
	press("Настроить и повторить")
	press("Повторить   •   Денис   •   ¼ мили")
	assert(game.distance==402.336 and game.ai.name=="Денис")
	press("В гараж")
	press("‹")
	assert(game.review.saved(game,0).setup.ratios[5]==3.70)
	assert(game.review.saved(game,1).is_empty())
	assert(is_equal_approx(P.snapshot(game.records).ratios[5],4.10))
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(.4).timeout
	print("REVIEW PASS")
	quit()
