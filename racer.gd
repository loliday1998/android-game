extends RefCounted

const Fleet = preload("res://cars/fleet.gd")

const Car = preload("res://cars/stock_21099.gd")
const Engines = preload("res://cars/engines.gd")
const MASS := Car.CURB_KG + Car.DRIVER_KG
const RADIUS := Car.ROLLING_RADIUS
const GRAVITY := 9.81
const AXLE_MASS := Car.AXLE_INERTIA / (RADIUS * RADIUS)
const ROAD_MASS := MASS + AXLE_MASS # Non-driven wheels always roll with the road.
const RPM_PER_RAD := 60.0 / TAU

const Powertrain = preload("res://cars/powertrain.gd")
var profile: Dictionary = Fleet.CARS[Fleet.FIRST]
var mass := MASS
var road_mass := ROAD_MASS
var motor := Powertrain.new()
var tyre_grip := 1.0
var engine := Engines.specs(Engines.STOCK)
var engine_id := Engines.STOCK:
	set(value):
		engine_id = value
		engine = Engines.specs(value)
var engine_load := 0.0
var limiting := false
var gear := 1
var rpm: float = engine.idle
var speed := 0.0
var meters := 0.0
var finish := -1.0
var reaction := -1.0
var split := -1.0
var zones := []
var clutch_slip := 0.0
var shift_delay := 0.0
# Driven tyre surface speed above road speed (m/s) and accumulated extra travel.
var slip_speed := 0.0
var spin_meters := 0.0


func configure(cfg: ConfigFile) -> void:
	var setup := Powertrain.Parts.snapshot(cfg)
	profile = Fleet.CARS[setup.car]
	mass = profile.kg + Car.DRIVER_KG
	road_mass = mass + AXLE_MASS
	motor = Powertrain.new(setup)
	engine_id = setup.engine
	engine = engine.duplicate()
	engine.limit = setup.limit
	zones = preload("res://cars/dyno.gd").recommend(setup)
	tyre_grip = Powertrain.Parts.Tyres.SETS[setup.tyres].grip


func shift(direction: int) -> void:
	var next := gear + direction
	if finish < 0 and shift_delay <= 0 and next >= 1 and next <= Car.RATIOS.size():
		if shaft_rpm(next) <= engine.limit:
			gear = next
			shift_delay = Car.SHIFT_SECONDS
			limiting = false


func should_shift() -> bool:
	if gear >= Car.RATIOS.size() or shift_delay > 0:
		return false
	var hint: float = motor.setup.lamp
	if hint == 0:
		hint = zones[gear-1] if not zones.is_empty() else engine.shift_hint
	return road_rpm(gear) >= hint


func road_rpm(number: int) -> float:
	# Use road speed for shift prompts so spinning tyres cannot trigger an upshift.
	return speed * motor.ratio(number) * RPM_PER_RAD / RADIUS


func shaft_rpm(number: int) -> float:
	return (speed + slip_speed) * motor.ratio(number) * RPM_PER_RAD / RADIUS


func rev(dt: float, gas: bool) -> void:
	rpm = move_toward(rpm, engine.limit if gas else engine.idle, dt * engine.rev_rate)
	limiting = gas and rpm >= engine.limit
	engine_load = 0.55 if gas else 0.0


func _drive_limit(resistance: float) -> float:
	# Solve F = mu * (static driven load ± M * acceleration * h / wheelbase)
	# with acceleration = (F - resistance) / road_mass.
	var mu := tyre_grip * lerpf(Car.GRIP, Car.SLIDING_GRIP, smoothstep(0, 2.0, slip_speed))
	var share: float = 1.0 - profile.front_share if profile.rear else profile.front_share
	var transfer: float = mass / road_mass * profile.cg / profile.base
	if profile.rear:
		transfer = -transfer
	return mu * (mass * GRAVITY * share + transfer * resistance) / (1.0 + mu * transfer)


func advance(dt: float, elapsed: float, distance: float, gas: bool) -> void:
	# Resolve rapid changes of wheel speed at clutch engagement.
	var steps := maxi(1, ceili(dt * 240.0))
	var step := dt / steps
	for i in range(steps):
		if finish >= 0:
			return
		_step(step, elapsed + i * step, distance, gas)


func _step(dt: float, elapsed: float, distance: float, gas: bool) -> void:
	var ratio: float = motor.ratio(gear) / RADIUS
	var axle := _driveline(dt, gas, ratio)
	var drive := axle.x
	var wheel_mass := axle.y
	var resistance := mass * GRAVITY * Car.ROLLING_COEFF
	resistance += 0.5 * Car.AIR_DENSITY * Car.DRAG_COEFF * Car.AREA * speed * speed
	# Contact force needed to match wheel and road speeds at the end of this step.
	# Excess drive torque accelerates the driven wheels independently of the car.
	var free_accel := slip_speed / dt + resistance / road_mass
	var required := (drive + wheel_mass * free_accel) / (1.0 + wheel_mass / road_mass)
	var contact := minf(required, _drive_limit(resistance))
	var acceleration := (contact - resistance) / road_mass
	var next_speed := maxf(0, speed + acceleration * dt)
	var next_slip := 0.0
	if contact < required:
		next_slip = maxf(0, slip_speed + ((drive - contact) / wheel_mass - acceleration) * dt)
	var travel := (speed + next_speed) * 0.5 * dt
	if gas and reaction < 0:
		reaction = elapsed
	if split < 0 and meters+travel >= 18.3:
		split = elapsed + dt*(18.3-meters)/travel
	var fraction := 1.0
	if meters + travel >= distance:
		fraction = (distance - meters) / travel
		finish = elapsed + dt * fraction
		meters = distance
	else:
		meters += travel
	speed = lerpf(speed, next_speed, fraction)
	var old_slip := slip_speed
	slip_speed = lerpf(old_slip, next_slip, fraction)
	spin_meters += (old_slip + slip_speed) * 0.5 * dt * fraction
	rpm = minf(rpm, engine.limit)
	clutch_slip = maxf(0,rpm-shaft_rpm(gear)) if gas and shift_delay==0 else 0.0


# Returns tangential driving force (N) and effective driven rotating mass (kg).
func _driveline(dt: float, gas: bool, ratio: float) -> Vector2:
	motor.gear = gear
	var coupled := shaft_rpm(gear)
	var wheel_mass := AXLE_MASS
	var torque := 0.0
	engine_load = 0.0
	if shift_delay > 0:
		motor.step(engine,rpm,false,dt)
		# Open clutch, synchronize to the new gear over the interruption.
		rpm = lerpf(rpm, maxf(engine.idle, coupled), minf(dt / shift_delay, 1.0))
		shift_delay = 0.0 if shift_delay <= dt + 1e-8 else shift_delay - dt
		limiting = false
	else:
		var bite: float = Car.CLUTCH_RPM if gas else engine.idle
		var slipping := coupled < bite or rpm > coupled + 100.0
		var previous := rpm
		var rate: float = engine.rev_rate
		if gas and rpm > bite:
			# Allow gradual take-up close to the bite point, faster from high revs.
			rate = minf(rate, (rpm - bite) * 4.0)
		rpm = move_toward(rpm, maxf(coupled, bite), dt * rate) if slipping else coupled
		limiting = gas and coupled >= engine.limit - (engine.cut_hysteresis if limiting else 0.0)
		torque = motor.step(engine,rpm,gas and not limiting,dt)
		engine_load = minf(1,torque / engine.peak_nm)
		if slipping and gas:
			# A revved flywheel releases angular momentum as the clutch takes up.
			var inertia_torque: float = engine.inertia * (previous - rpm) / (dt * RPM_PER_RAD)
			torque = clampf(torque + inertia_torque, 0, Car.CLUTCH_NM)
		elif not slipping:
			wheel_mass += engine.inertia * ratio * ratio
	return Vector2(motor.wheel_torque(torque,gear) / RADIUS, wheel_mass)
