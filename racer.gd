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
var cut_streak := 0.0
var longest_cut := 0.0
var gas_open := false
var gear := 1
var rpm: float = engine.idle
var speed := 0.0
var meters := 0.0
var finish := -1.0
var reaction := -1.0
var split := -1.0
# Contact force (N) after tyre saturation. Integrate on physics substeps,
# not the decimated telemetry samples or the display refresh.
var contact_n := 0.0
var launch_impulse := 0.0
var launch_spin := 0.0
var cut_seconds := 0.0
var peak_boost := 0.0
var peak_clutch := 0.0
var peak_temperature := -INF
var protected_seconds := 0.0
var zones := []
var clutch_slip := 0.0
var shift_delay := 0.0
# Driven tyre surface speed above road speed (m/s) and accumulated extra travel.
var slip_speed := 0.0
var road_grip := Vector2.ONE
var side_slip := Vector2.ZERO
var overload_rpm := 0.0
var visible_spin := 0.0
var spin_meters := 0.0


func configure(cfg: ConfigFile) -> void:
	var setup := Powertrain.Parts.snapshot(cfg)
	profile = Fleet.CARS[setup.car].duplicate()
	profile.front_share = setup.chassis.front
	mass = setup.chassis.kg + Car.DRIVER_KG
	road_mass = mass + AXLE_MASS
	motor = Powertrain.new(setup)
	engine_id = setup.engine
	engine = engine.duplicate()
	engine.limit = setup.limit
	engine.inertia = setup.chassis.inertia
	engine.rev_rate *= 0.14/engine.inertia
	var weak: float = setup.settings.get("patch",100)/100.0
	road_grip = Vector2(weak,1)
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
	var launch: float = motor.setup.settings.get("launch",0)
	var target: float = launch if launch>0 else engine.limit
	rpm = move_toward(rpm, minf(target,engine.limit) if gas else engine.idle, dt * engine.rev_rate)
	limiting = gas and rpm >= engine.limit
	engine_load = 0.55 if gas else 0.0
	motor.free_rev(dt,rpm)


func _drive_limit(resistance: float, factor := 1.0) -> float:
	# Solve F = mu * (static driven load ± M * acceleration * h / wheelbase)
	# with acceleration = (F - resistance) / road_mass.
	var mu := factor * tyre_grip * lerpf(Car.GRIP, Car.SLIDING_GRIP, smoothstep(0, 2.0, slip_speed))
	var share: float = 1.0 - profile.front_share if profile.rear else profile.front_share
	var transfer: float = mass / road_mass * profile.cg / profile.base
	if profile.rear:
		transfer = -transfer
	return mu * (mass * GRAVITY * share + transfer * resistance) / (1.0 + mu * transfer)


# A split surface needs separate wheel speeds. Limit the usable torque on the
# high-grip side by the differential, then solve the axle load with transfer.
func split_contact(dt: float, drive: float, wheel_mass: float, resistance: float) -> float:
	var grip := road_grip
	for i in 2:
		grip[i] *= tyre_grip*lerpf(Car.GRIP,Car.SLIDING_GRIP,smoothstep(0,2,side_slip[i]))
	var weak := 0 if grip.x<grip.y else 1
	var strong := 1-weak
	var share: float = 1.0-profile.front_share if profile.rear else profile.front_share
	var transfer: float = profile.cg/profile.base * (1 if profile.rear else -1)
	var half := wheel_mass*0.5
	var diff: Dictionary = motor.hardware.diff
	var acceleration := 0.0
	var force := Vector2.ZERO
	var input := Vector2.ONE*drive*0.5
	# Iterate over the feedback of tractive effort on axle load.
	for step in 5:
		var normal := mass*(GRAVITY*share+acceleration*transfer)*0.5
		var capacity := grip*normal
		var bias: float = diff.get("bias",1.0)
		var extra := 0.0
		if motor.setup.ids.diff=="plate":
			extra = diff.preload/RADIUS + drive*diff.lock*0.5
		var transferable := minf(capacity[strong],capacity[weak]*bias+extra)
		var spare := maxf(0,0.5*drive-capacity[weak]-half*acceleration)
		var moved := minf(spare,maxf(0,(transferable-capacity[weak])*0.5))
		input[weak] = drive*0.5-moved
		input[strong] = drive*0.5+moved
		for i in 2:
			force[i] = minf(capacity[i],input[i]+half*(side_slip[i]/dt-acceleration))
		force[strong] = minf(force[strong],transferable)
		acceleration = (force.x+force.y-resistance)/road_mass
	# Excess carrier energy goes to the spinning side while the other rolls.
	var residual := (drive-force.x-force.y)/half-2*acceleration
	var total := maxf(0,side_slip.x+side_slip.y+dt*residual)
	var free := side_slip[strong]+dt*((input[strong]-force[strong])/half-acceleration)
	side_slip[strong] = clampf(free,0,total*0.5) if force[strong]>=grip[strong]*mass*(GRAVITY*share+acceleration*transfer)*0.49 else 0
	side_slip[weak] = total-side_slip[strong]
	return force.x+force.y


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
	if gas and reaction < 0:
		reaction = elapsed
	var axle := _driveline(dt, gas, ratio, elapsed)
	var drive := axle.x
	var wheel_mass := axle.y
	var resistance := mass * GRAVITY * Car.ROLLING_COEFF
	resistance += 0.5 * Car.AIR_DENSITY * Car.DRAG_COEFF * Car.AREA * speed * speed
	# Contact force needed to match wheel and road speeds at the end of this step.
	# Excess drive torque accelerates the driven wheels independently of the car.
	var free_accel := slip_speed / dt + resistance / road_mass
	var required := (drive + wheel_mass * free_accel) / (1.0 + wheel_mass / road_mass)
	var separate: bool = road_grip.x!=road_grip.y and motor.setup.ids.diff!="spool"
	var contact := split_contact(dt,drive,wheel_mass,resistance) if separate else minf(required,_drive_limit(resistance,(road_grip.x+road_grip.y)*0.5))
	contact_n = contact
	var acceleration := (contact - resistance) / road_mass
	var next_speed := maxf(0, speed + acceleration * dt)
	var next_slip := 0.0
	if separate:
		next_slip = (side_slip.x+side_slip.y)*0.5
	elif contact < required:
		next_slip = maxf(0, slip_speed + ((drive - contact) / wheel_mass - acceleration) * dt)
	var travel := (speed + next_speed) * 0.5 * dt
	if split < 0 and reaction >= 0:
		var portion := minf(1.0,(18.3-meters)/travel) if travel>0 else 1.0
		launch_impulse += contact*dt*portion
		launch_spin += lerpf(slip_speed,next_slip,portion*0.5)*dt*portion
	if split < 0 and meters+travel >= 18.3:
		split = elapsed + dt*(18.3-meters)/travel
	var fraction := 1.0
	if meters + travel >= distance:
		fraction = (distance - meters) / travel
		finish = elapsed + dt * fraction
		meters = distance
	else:
		meters += travel
	# Only powered limiter contact while racing, clipped to the finish crossing.
	cut_streak = cut_streak + dt * fraction if limiting else 0.0
	if limiting: cut_seconds += dt*fraction
	if motor.heat_limited: protected_seconds += dt*fraction
	peak_boost = maxf(peak_boost,motor.boost)
	peak_temperature = maxf(peak_temperature,motor.coolant)
	longest_cut = maxf(longest_cut, cut_streak)
	speed = lerpf(speed, next_speed, fraction)
	var old_slip := slip_speed
	slip_speed = lerpf(old_slip, next_slip, fraction)
	if not separate: side_slip = Vector2.ONE*slip_speed
	visible_spin += side_slip.x*dt*fraction
	spin_meters += (old_slip + slip_speed) * 0.5 * dt * fraction
	rpm = minf(rpm, engine.limit)
	clutch_slip = maxf(0,rpm-shaft_rpm(gear)) if gas and shift_delay==0 else 0.0
	peak_clutch = maxf(peak_clutch,clutch_slip)


# Returns tangential driving force (N) and effective driven rotating mass (kg).
func _driveline(dt: float, gas: bool, ratio: float, elapsed: float) -> Vector2:
	gas_open = gas and shift_delay<=0
	motor.gear = gear
	var coupled := shaft_rpm(gear)
	var wheel_mass := AXLE_MASS
	var torque := 0.0
	engine_load = 0.0
	if shift_delay > 0:
		overload_rpm = 0
		motor.step(engine,rpm,false,dt,speed)
		# Open clutch, synchronize to the new gear over the interruption.
		rpm = lerpf(rpm, maxf(engine.idle, coupled), minf(dt / shift_delay, 1.0))
		shift_delay = 0.0 if shift_delay <= dt + 1e-8 else shift_delay - dt
		limiting = false
	else:
		var bite: float = Car.CLUTCH_RPM if gas else engine.idle
		var slipping := coupled < bite or (overload_rpm<=0 and rpm > coupled + 100.0)
		var previous := rpm
		var rate: float = engine.rev_rate
		if gas and rpm > bite:
			# Allow gradual take-up close to the bite point, faster from high revs.
			rate = minf(rate, (rpm - bite) * 4.0)
		rpm = move_toward(rpm, maxf(coupled, bite), dt * rate) if slipping else coupled
		if overload_rpm>0: rpm = minf(engine.limit,coupled+overload_rpm)
		limiting = gas and maxf(coupled,rpm if overload_rpm>0 else coupled) >= engine.limit - (engine.cut_hysteresis if limiting else 0.0)
		torque = motor.step(engine,rpm,gas and not limiting,dt,speed)
		if limiting: motor.warning = "Отсечка  %d об/мин" % engine.limit
		engine_load = minf(1,torque / engine.peak_nm)
		var engage: float = motor.setup.settings.get("engage",0)
		var capacity: float = motor.hardware.clutch.nm * (clampf((elapsed-maxf(0,reaction))/engage,0,1) if engage>0 else 1.0)
		if gas and (torque>capacity or overload_rpm>0):
			var excess := torque-capacity
			overload_rpm = clampf(overload_rpm + (excess/engine.inertia*RPM_PER_RAD-300)*dt,0,engine.limit-minf(coupled,engine.limit))
			torque = minf(torque,capacity)
			rpm = minf(engine.limit,maxf(rpm,coupled+overload_rpm))
		elif not gas:
			overload_rpm = 0
		if slipping and gas:
			# A revved flywheel releases angular momentum as the clutch takes up.
			var inertia_torque: float = engine.inertia * (previous - rpm) / (dt * RPM_PER_RAD)
			torque = clampf(torque + inertia_torque, 0, capacity)
		elif not slipping and overload_rpm==0:
			wheel_mass += engine.inertia * ratio * ratio
	return Vector2(motor.wheel_torque(torque,gear) / RADIUS, wheel_mass)
