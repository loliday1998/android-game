extends RefCounted

const Motor = preload("res://cars/powertrain.gd")
const FIRST := 1500
const STEP := 100
const DT := 1.0/240.0
const RAMP := 600.0 # rpm/s, eddy-current brake, no road loads or tyre slip


static func pull(setup: Dictionary, gear: int) -> Dictionary:
	var motor := Motor.new(setup)
	var engine := Motor.Engines.specs(setup.engine)
	var samples := []
	var peaks := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
	var next := FIRST
	for tick in range(roundi((engine.limit-FIRST)/(RAMP*DT))+1):
		var rpm := FIRST + tick*RAMP*DT
		var nm := motor.step(engine,rpm,true,DT)
		if rpm < next:
			continue
		var wheel_nm := motor.wheel_torque(nm,gear)
		var wheel_ps := Motor.ps(wheel_nm,rpm/motor.ratio(gear))
		var row := [wheel_ps,wheel_nm/(motor.ratio(gear)*Motor.Car.EFFICIENCY),motor.boost]
		for i in 3:
			if row[i] > peaks[i].y:
				peaks[i] = Vector2(rpm,row[i])
		samples.append(row)
		next += STEP
	return {"setup":setup.duplicate(true),"gear":gear,"samples":samples,"peaks":peaks}
