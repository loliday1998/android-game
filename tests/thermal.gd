extends SceneTree

const Racer = preload("res://racer.gd")
const Fleet = Racer.Fleet
const DT := 1.0/60

func simulate(cfg: ConfigFile, distance: float, start: float, idle := false) -> float:
	var r := Racer.new()
	r.configure(cfg)
	r.motor.coolant = start
	for frame in 180:
		r.rev(DT,not idle and frame>=158)
	var green := r.motor.coolant
	var peak := maxf(start,green)
	var air := r.motor.inlet
	var bar := 0.0
	for frame in 5400:
		if r.should_shift(): r.shift(1)
		r.advance(DT,frame*DT,distance,not idle)
		peak = maxf(peak,r.motor.coolant)
		air = maxf(air,r.motor.inlet)
		bar = maxf(bar,r.motor.boost)
		if r.finish>=0 or (idle and frame==3599): break
	assert(idle or r.finish>0)
	print("%s %s %.0f m | %.2f green %.2f end %.2f peak %.2f air %.2f bar %.3f ET %.3f" % [r.motor.setup.car,r.motor.setup.ids.turbo,distance,start,green,r.motor.coolant,peak,air,bar,r.finish])
	return r.motor.coolant


func _initialize() -> void:
	for car in [Fleet.FIRST,Fleet.SEVEN]:
		var cfg := Fleet.stock(car)
		var idle := simulate(cfg,402.336,85,true)
		assert(absf(idle-85)<1)
		var mile := simulate(cfg,1609.344,85)
		assert(mile>85 and mile<105)
		var t := 85.0
		for i in 5:
			var last := t
			t = simulate(cfg,402.336,t)
			assert(t>last and t<105)
		var cooled := simulate(cfg,402.336,t,true)
		assert(cooled<t)
		cfg.set_value(Fleet.section(cfg,"parts"),"t15",true)
		cfg.set_value(car,"turbo","t15")
		simulate(cfg,402.336,85)
	print("THERMAL PASS")
	quit()
