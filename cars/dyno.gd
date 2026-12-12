extends RefCounted

const Motor = preload("res://cars/powertrain.gd")
const FIRST := 1500
const STEP := 100
const DT := 1.0/240.0
const RAMP := 600.0 # rpm/s, eddy-current brake, no road loads or tyre slip


static func pull(setup: Dictionary, gear: int) -> Dictionary:
	var motor := Motor.new(setup)
	var engine := Motor.Engines.specs(setup.engine).duplicate()
	engine.limit = setup.limit
	motor.gear = gear
	var samples := []
	var warnings := []
	var peaks := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
	var next := FIRST
	for tick in range(roundi((engine.limit-FIRST)/(RAMP*DT))+1):
		var rpm := FIRST + tick*RAMP*DT
		var nm := motor.step(engine,rpm,true,DT)
		if rpm < next:
			continue
		var wheel_nm := motor.wheel_torque(nm,gear)
		var wheel_ps := Motor.ps(wheel_nm,rpm/motor.ratio(gear))
		var row := [wheel_ps,wheel_nm/(motor.ratio(gear)*Motor.Car.EFFICIENCY),motor.boost,motor.lambda_target,motor.lambda_actual,motor.inlet,motor.coolant]
		for i in 3:
			if row[i] > peaks[i].y:
				peaks[i] = Vector2(rpm,row[i])
		if motor.warning and not warnings.has(motor.warning): warnings.append(motor.warning)
		samples.append(row)
		next += STEP
	return {"warnings":warnings,"setup":setup.duplicate(true),"gear":gear,"samples":samples,"peaks":peaks}


# Full-load sweep followed by a coast with open clutch and a short recovery
# window. Compare wheel force per effective kg, including reflected inertia.
static func recommend(setup: Dictionary) -> Array:
	var result := []
	var engine := Motor.Engines.specs(setup.engine)
	engine = engine.duplicate()
	engine.inertia = setup.chassis.inertia
	var mass: float = setup.chassis.kg + Motor.Car.DRIVER_KG
	var radius := Motor.Car.ROLLING_RADIUS
	for gear in range(1,5):
		var m := Motor.new(setup)
		m.gear = gear
		var point: int = setup.limit-100
		for rpm in range(1500,setup.limit,50):
			var torque := m.transmitted(m.step(engine,rpm,true,1.0/12))
			if rpm < engine.power_rpm-600: continue
			var a := m.ratio(gear)/radius
			var b := m.ratio(gear+1)/radius
			var speed := rpm*TAU/(60*a)
			var drag := mass*9.81*Motor.Car.ROLLING_COEFF + 0.5*Motor.Car.AIR_DENSITY*Motor.Car.DRAG_COEFF*Motor.Car.AREA*speed*speed
			var after := maxf(900,(speed-drag/mass*Motor.Car.SHIFT_SECONDS)*b*60/TAU)
			var next := Motor.new(setup)
			next.coolant = m.coolant
			next.gear = gear+1
			next.rotor = m.rotor
			next.boost = m.boost
			for i in 7: next.step(engine,after,false,Motor.Car.SHIFT_SECONDS/7)
			var recovered := 0.0
			for i in 10: recovered += next.transmitted(next.step(engine,after,true,0.05))/10
			var now: float = (torque*a*Motor.Car.EFFICIENCY-drag)/(mass+engine.inertia*a*a)
			var later: float = (recovered*b*Motor.Car.EFFICIENCY-drag)/(mass+engine.inertia*b*b)
			if later>=now:
				point = mini(point,rpm)
				break
		result.append(point)
	return result
