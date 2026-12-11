extends RefCounted

# SI units, except engine speed (rpm) and gear numbers (1-based).
const RATIOS := [3.64, 1.95, 1.36, 0.94, 0.78]
const FINAL_DRIVE := 3.9
const MASS := 1030.0
const RADIUS := 0.29
const LIMIT := 6600.0
const IDLE := 900.0

var engine_id := preload("res://cars/engines.gd").STOCK
var engine_load := 0.0
var limiting := false
var gear := 1
var rpm := IDLE
var speed := 0.0
var meters := 0.0
var finish := -1.0
var shift_delay := 0.0


func shift(direction: int) -> void:
	var next := gear + direction
	if finish < 0 and shift_delay <= 0 and next >= 1 and next <= RATIOS.size():
		if shaft_rpm(next) <= LIMIT:
			gear = next
			shift_delay = 0.18


func shaft_rpm(number: int) -> float:
	return speed * RATIOS[number - 1] * FINAL_DRIVE * 60.0 / (TAU * RADIUS)


func rev(dt: float, gas: bool) -> void:
	rpm = move_toward(rpm, LIMIT if gas else IDLE, dt * 3600.0)
	limiting = gas and rpm >= LIMIT
	engine_load = 0.55 if gas else 0.0


func advance(dt: float, elapsed: float, distance: float, gas: bool) -> void:
	if finish >= 0:
		return
	var coupled := shaft_rpm(gear)
	# Clutch slip lets a standing start use the revs built during countdown.
	var target := maxf(coupled, 2400.0 if gas else IDLE)
	rpm = minf(LIMIT, move_toward(rpm, target, dt * 6200.0))
	var torque := 138.0 * clampf(1.0 - pow((rpm - 4400.0) / 4800.0, 2), 0.32, 1.0)
	var force: float = torque * RATIOS[gear - 1] * FINAL_DRIVE * 0.89 / RADIUS
	if not gas or shift_delay > 0 or coupled >= LIMIT:
		force = 0
	shift_delay = maxf(0, shift_delay - dt)
	limiting = gas and coupled >= LIMIT
	engine_load = torque / 138.0 if force > 0 else 0.0
	var grip := MASS * 9.81 * 0.48
	var drag := 135.0 + 0.41 * speed * speed
	var acceleration := (minf(force, grip) - drag) / MASS
	var next_speed := maxf(0, speed + acceleration * dt)
	var travel := (speed + next_speed) * 0.5 * dt
	if meters + travel >= distance:
		var fraction := (distance - meters) / travel
		finish = elapsed + dt * fraction
		speed = lerpf(speed, next_speed, fraction)
		meters = distance
	else:
		meters += travel
		speed = next_speed
