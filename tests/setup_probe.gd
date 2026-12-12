extends SceneTree

const Probe = preload("res://setup_probe.gd")
const R = Probe.Racer
const P = Probe.P
const DT := 1.0/60


func delayed(engage: float, wait: float) -> float:
	var cfg := ConfigFile.new()
	cfg.set_value("setup","engage",engage)
	var r := R.new()
	r.configure(cfg)
	for f in 180: r.rev(DT,false)
	for i in 2000:
		if r.should_shift(): r.shift(1)
		r.advance(DT,i*DT,402.336,i*DT>=wait)
		if r.finish>=0: break
	assert(r.finish>0)
	print("engage ",engage," delay ",wait," split ",r.split-wait," net ",r.finish-wait," speed ",r.speed*3.6)
	return r.finish-r.reaction


func diagnose(cfg: ConfigFile) -> void:
	var probe := Probe.new()
	var original := cfg.encode_to_text()
	var setup := P.snapshot(cfg)
	probe.plan({"setup":setup,"distance":402.336,"temp":85.0,"surface":Vector2.ONE})
	while not probe.done: probe.step()
	assert(cfg.encode_to_text()==original and probe.failure.is_empty())
	print("PS ",probe.basis.ps," -> ",probe.current.ps," results ",probe.current.result," isolate ",probe.trials)
	assert(probe.current.ps>probe.basis.ps)
	assert(probe.current.result.hot==0)
	if setup.target==0:
		assert(probe.current.result.net>probe.basis.result.net and probe.trials.size()==2)
	else:
		assert(probe.current.result.boost>0)


func _initialize() -> void:
	for engage in [0.0,1.5]:
		assert(is_equal_approx(delayed(engage,0),delayed(engage,2)))
	var cfg := ConfigFile.new()
	for id in ["close","cam_top","t15","pro_ecu"]: cfg.set_value("parts",id,true)
	var ratios := P.factory()
	ratios[5] = 4.70
	cfg.set_value("setup","ratios",ratios)
	cfg.set_value(P.Fleet.FIRST,"box","close")
	cfg.set_value(P.Fleet.FIRST,"cam","cam_top")
	diagnose(cfg)
	cfg.set_value(P.Fleet.FIRST,"turbo","t15")
	cfg.set_value(P.Fleet.FIRST,"ecu","pro_ecu")
	cfg.set_value(P.Fleet.FIRST,"tyres","sport")
	cfg.set_value("tyres","sport",true)
	cfg.set_value("setup","limit",5800)
	cfg.set_value("setup","t15_gear1",0.15)
	cfg.set_value("setup","t15",0.55)
	diagnose(cfg)
	print("PROBE PASS")
	quit()
