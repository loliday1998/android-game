extends "res://run_review.gd"

# Read-only simulation. No wallet, race settlement, records or garage writes.
const Racer = preload("res://racer.gd")
const Dyno = preload("res://cars/dyno.gd")
const Log = preload("res://telemetry.gd")
const DT := 1.0/60
var jobs := []
var index := 0
var frame := 0
var runner
var logbook := Log.new()
var done := false
var failure := ""
var trials := []


static func config(s: Dictionary) -> ConfigFile:
	var cfg := Fleet.stock(s.car)
	cfg.set_value(s.car,"engine_id",s.engine)
	for slot in s.ids:
		cfg.set_value(s.car,slot,s.ids[slot])
		cfg.set_value(Fleet.section(cfg,"parts"),s.ids[slot],true)
	cfg.set_value(s.car,"tyres",s.tyres)
	cfg.set_value(Fleet.section(cfg,"tyres"),s.tyres,true)
	for k in s.settings: cfg.set_value(Fleet.section(cfg,"setup"),k,s.settings[k])
	return cfg


func plan(run: Dictionary) -> void:
	current = run.duplicate(true)
	var s: Dictionary = current.setup
	var stock := Fleet.stock(s.car)
	var base := P.snapshot(stock)
	basis = {"setup":base}
	jobs = [["Сток",stock],["Моя настройка",config(s)]]
	for slot in P.SLOTS:
		if s.ids[slot]==base.ids[slot]: continue
		var copy := config(s)
		copy.set_value(s.car,slot,base.ids[slot])
		var candidate := P.snapshot(copy)
		if P.conflict(candidate.ids): continue
		# Do not silently restore all six ratios in a single-factor test.
		if slot=="box" and candidate.ratios!=s.ratios: continue
		jobs.append([P.SLOTS[slot],copy])
	if s.tyres!=base.tyres:
		var copy := config(s)
		copy.set_value(s.car,"tyres",base.tyres)
		jobs.append(["Шины",copy])
	var section := Fleet.section(stock,"setup")
	for i in 6:
		if is_equal_approx(s.ratios[i],base.ratios[i]): continue
		var ratios: Array = s.ratios.duplicate()
		ratios[i] = base.ratios[i]
		if not P.valid(ratios): continue
		var copy := config(s)
		copy.set_value(section,"ratios",ratios)
		jobs.append(["Главная пара" if i==5 else "Передача %d" % (i+1),copy])
	for k in s.settings:
		if k in ["patch","ratios"]: continue
		var copy := config(s)
		copy.erase_section_key(section,k)
		var candidate := P.snapshot(copy)
		if values(s)!=values(candidate):
			var changed := differences(s,candidate)
			jobs.append([changed[0].split("    ")[0],copy])


func step() -> void:
	if done: return
	if frame==0:
		runner = Racer.new()
		runner.configure(jobs[index][1])
		runner.motor.coolant = current.temp
		runner.road_grip = current.surface
		logbook.clear()
		for i in 180: runner.rev(DT,i>=158)
	# Bound work per rendered frame, keeping physics time independent of FPS.
	for i in 120:
		if runner.should_shift(): runner.shift(1)
		runner.advance(DT,frame*DT,current.distance,true)
		frame += 1
		logbook.record(runner,frame*DT)
		if runner.finish>=0 or frame==10800: break
	if runner.finish<0 and frame<10800: return
	if runner.finish<0:
		if index<2:
			failure = jobs[index][0]+" — нет финиша за 180 с"
			done = true
			return
		trials.append(jobs[index][0]+"    •    нет финиша за 180 с")
	else:
		var stats := result(runner,logbook)
		if index<2:
			var run: Dictionary = basis if index==0 else current
			run.result = stats
			run.ps = Dyno.pull(runner.motor.setup,4).peaks[0].y
		else:
			var delta: float = stats.net-current.result.net
			trials.append("%s    %s%.3f с" % [jobs[index][0],"+" if delta>0 else "",delta])
	frame = 0
	index += 1
	if index==jobs.size():
		summarize()
		details.push_front("На колёсах, IV передача    %.1f → %.1f л.с." % [basis.ps,current.ps])
		for i in trials.size():
			details.insert(i+1,"Возврат к штатному   •   "+trials[i])
		done = true


func controls(g) -> void:
	g.control("К результатам",Rect2(26,16,243,58),"tab",g.show_screen.bind(g.Screen.RESULT))
	for d in [-1,1]:
		g.control("‹" if d<0 else "›",Rect2(1020 if d<0 else 1150,531,80,86),"arrow",turn.bind(g,d))


func draw(g) -> void:
	if done and not failure:
		table(g,true)
		return
	g.draw_rect(Rect2(0,0,1280,720),g.INK)
	g.caption(failure if failure else "Расчёт на копии сборки    %d / %d" % [index+1,jobs.size()],640,355,32,g.GOLD)
