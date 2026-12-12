extends SceneTree

const R = preload("res://racer.gd")
const D = preload("res://cars/dyno.gd")
const P = D.Motor.Parts
const DT := 1.0/60


func install(cfg: ConfigFile, slot: String, id: String) -> void:
	var result := P.change(cfg,slot,id,true)
	assert(result=="",result)
	result = P.change(cfg,slot,id,false)
	assert(result=="",result)


func road(cfg: ConfigFile, temp := 85.0, distance := 402.336) -> Dictionary:
	var r := R.new()
	r.configure(cfg)
	r.motor.coolant = temp
	var clutch := 0.0
	var spin := Vector2.ZERO
	for i in 22: r.rev(DT,true)
	for i in 6000:
		if r.should_shift(): r.shift(1)
		r.advance(DT,i*DT,distance,true)
		spin = spin.max(r.side_slip)
		if r.gear>=2 and r.shift_delay<=0: clutch = maxf(clutch,r.overload_rpm)
		if r.finish>=0: break
	assert(r.finish>0)
	print("18m %.3f ET %.3f @ %.2f km/h, spin %s clutch %.0f rpm, coolant %.2f" % [r.split,r.finish,r.speed*3.6,spin,clutch,r.motor.coolant])
	return {"clutch":clutch,"temp":r.motor.coolant,"split":r.split,"finish":r.finish,"spin":spin}


func _initialize() -> void:
	var c := ConfigFile.new()
	c.set_value("wallet","rubles",30000)
	install(c,"box","close")
	var first := {}
	for ratio in [1.95,2.25]:
		var values := P.factory()
		values[1] = ratio
		c.set_value("setup","ratios",values)
		var s := P.snapshot(c)
		if first.is_empty():
			first = s
		else:
			assert(D.pull(first,4).peaks==D.pull(s,4).peaks)
			assert(D.recommend(first)!=D.recommend(s))
		print("II ",ratio," cutoff ",D.Motor.cutoff(values,2,s.limit)," recommendations ",D.recommend(s)," peaks ",D.pull(s,4).peaks)
		road(c)
	c.erase_section("setup")
	c.set_value("setup","patch",35)
	var results := []
	for id in P.ITEMS.diff:
		install(c,"diff",id)
		print(id)
		results.append(road(c))
	assert(results[0].split>results[3].split)
	assert(results[3].spin.x==results[3].spin.y)
	c.erase_section("setup")
	install(c,"diff","open")
	var hot := []
	for rad in ["rad_std","rad_big"]:
		install(c,"radiator",rad)
		var temp := 85.0
		print(rad)
		for lap in 3:
			var run := road(c,temp,804.672)
			temp = 82+(run.temp-82)*exp(-3*0.024)
		var motor := D.Motor.new(P.snapshot(c))
		motor.coolant = temp
		var torque := motor.step(P.Engines.specs(P.Engines.STOCK),4500,true,D.DT)
		motor.coolant = 112
		assert(motor.step(P.Engines.specs(P.Engines.STOCK),4500,true,D.DT)<torque)
		hot.append(temp)
		print("hot nm ",torque," coolant ",temp)
	assert(hot[1]<hot[0] and hot[0]<105)
	for slot in ["intake","exhaust","muffler","cam","head","piston","rod","bearing","cooler"]:
		install(c,slot,P.ITEMS[slot].keys()[1])
	install(c,"turbo","t25")
	c.set_value("setup","t25",1.10)
	for id in ["jets_std","jets_big"]:
		install(c,"injectors",id)
		var run := D.pull(P.snapshot(c),4)
		assert(run.samples[45][4]>run.samples[45][3])
		print(id," lambda 6000 ",run.samples[45]," ",run.warnings)
	install(c,"pump","pump_big")
	var before := road(c)
	install(c,"clutch","ceramic")
	var after := road(c)
	print(D.pull(P.snapshot(c),4).peaks)
	assert(before.clutch>after.clutch)
	print("COMPARISON PASS")
	quit()
