extends SceneTree

const R = preload("res://racer.gd")
const D = preload("res://cars/dyno.gd")
const P = D.Motor.Parts
const DT := 1.0/60
const DISTANCES := [402.336,804.672,1609.344]


func change(cfg: ConfigFile, slot: String, id: String) -> void:
	var error := P.change(cfg,slot,id,true)
	assert(error.is_empty())
	error = P.change(cfg,slot,id,false)
	assert(error.is_empty())


func road(cfg: ConfigFile, distance: float, pre := 22) -> void:
	var car := R.new()
	car.configure(cfg)
	for i in 180:
		car.rev(DT,i >= 180-pre)
	var split := 0.0
	var peak := 0.0
	for frame in 7200:
		if car.should_shift():
			car.shift(1)
		var prev := car.meters
		car.advance(DT,frame*DT,distance,true)
		if prev < 18.3 and car.meters >= 18.3:
			split = (frame+inverse_lerp(prev,car.meters,18.3))*DT
		peak = maxf(peak,car.slip_speed)
		if car.finish >= 0:
			break
	assert(car.meters == distance and car.finish > split and split>0)
	print("road %.3f m: split %.4f s, finish %.4f s, %.2f km/h, max slip %.2f m/s" %
		[distance,split,car.finish,car.speed*3.6,peak])


func bench(cfg: ConfigFile) -> Dictionary:
	var setup := P.snapshot(cfg)
	var run := D.pull(setup,4)
	assert(run == D.pull(setup,4))
	var limit: float = P.Engines.specs(setup.engine).limit
	var speeds := []
	var drops := []
	for i in 5:
		speeds.append("%.2f" % D.Motor.cutoff(setup.ratios,i+1,limit))
		if i<4: drops.append(roundi(limit*setup.ratios[i+1]/setup.ratios[i]))
	print("peaks ",run.peaks," speeds ",speeds," rpm ",drops)
	return run


func recovery(cfg: ConfigFile, pause: float) -> float:
	var car := R.new()
	car.configure(cfg)
	car.gear = 2
	car.speed = 5900*R.RADIUS/(car.motor.ratio(2)*R.RPM_PER_RAD)
	car.rpm = car.road_rpm(2)
	for i in 720:
		car.motor.step(car.engine,car.rpm,true,D.DT)
	car.shift(1)
	for i in roundi(pause/D.DT):
		car.advance(D.DT,i*D.DT,402.336,false)
	assert(car.gear==3 and car.shift_delay == 0)
	print("lift ",pause," s rotor ",roundi(car.motor.rotor*R.RPM_PER_RAD)," rpm, boost ",car.motor.boost," bar")
	for i in 1200:
		car.advance(D.DT,pause+i*D.DT,402.336,true)
		if car.motor.boost >= 0.36:
			print("recovery to 0.36 bar ",(i+1)*D.DT)
			return (i+1)*D.DT
	return INF


func _initialize() -> void:
	var cfg := ConfigFile.new()
	var stock := bench(cfg)
	road(cfg,DISTANCES[0])
	change(cfg,"box","close")
	var values := P.factory()
	values[5] = 4.10
	cfg.set_value("setup","ratios",values)
	var short := bench(cfg)
	assert(short.peaks == stock.peaks)
	road(cfg,DISTANCES[0])
	change(cfg,"box","five")
	change(cfg,"muffler","straight")
	var sport := bench(cfg)
	assert(sport.peaks[0].y > stock.peaks[0].y)
	change(cfg,"muffler","quiet")
	change(cfg,"turbo","t15")
	var idle := D.Motor.new(P.snapshot(cfg))
	for tick in 960:
		idle.step(P.Engines.specs(P.Engines.STOCK),6000,false,D.DT)
	assert(idle.boost == 0 and idle.rotor == 0)
	var turbo := bench(cfg)
	assert(turbo.peaks[2].y > 0 and turbo.peaks[0].y > stock.peaks[0].y)
	for length in DISTANCES: road(cfg,length)
	road(cfg,DISTANCES[0],180)
	var quick := recovery(cfg,0.35)
	var slow := recovery(cfg,2.0)
	assert(quick < slow and is_finite(slow))
	change(cfg,"turbo","na")
	assert(D.pull(P.snapshot(cfg),4).samples == stock.samples)
	print("PERFORMANCE PASS")
	quit()
