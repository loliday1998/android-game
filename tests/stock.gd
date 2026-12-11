# godot --headless --script res://tests/stock.gd
extends SceneTree

const Racer = preload("res://racer.gd")
const Engines = preload("res://cars/engines.gd")
const Game = preload("res://main.gd")
const DT := 1.0 / 60.0
const HUNDRED := 100.0 / 3.6


func check_engine() -> void:
	var engine := Engines.specs(Engines.STOCK)
	assert(Engines.specs("vaz_21083") == engine)
	assert(Engines.torque(engine, 3000) == 116)
	var peak := 0.0
	var peak_rpm := 0
	for rpm in range(int(engine.idle), int(engine.limit) + 1):
		var torque := Engines.torque(engine, rpm)
		assert(torque <= engine.peak_nm)
		var hp := torque * rpm * TAU / (60.0 * 735.499)
		if hp > peak:
			peak = hp
			peak_rpm = rpm
	assert(absf(peak - 78.0) < 0.05 and peak_rpm == 5400)
	print("Peak %.3f PS @ %d rpm, mass %.0f kg" % [peak, peak_rpm, Racer.MASS])


func check_limiter() -> void:
	var car := Racer.new()
	var cut := false
	for i in range(600):
		car.advance(DT, i * DT, 402.336, true)
		if car.limiting:
			assert(car.engine_load == 0.0)
			cut = true
		assert(car.rpm <= car.engine.limit)
	assert(cut and car.road_rpm(1) < car.engine.limit + 20)
	var previous := car.rpm
	var speed := car.speed
	car.shift(1)
	for i in range(roundi(Racer.Car.SHIFT_SECONDS / DT)):
		car.advance(DT, 10.0 + i * DT, 402.336, true)
		assert(car.engine_load == 0.0)
	assert(car.rpm < previous and car.speed < speed)
	car.advance(DT, 10.0 + Racer.Car.SHIFT_SECONDS, 402.336, true)
	assert(car.engine_load > 0)


func drive(length: float, prelaunch_frames: int, shift_at: float) -> Dictionary:
	var car := Racer.new()
	for i in range(180):
		car.rev(DT, i >= 180 - prelaunch_frames)
	var launch := car.rpm
	var short_time := 0.0
	var to_hundred := 0.0
	var max_slip := 0.0
	for i in range(6000):
		if car.road_rpm(car.gear) >= shift_at and car.gear < Racer.Car.RATIOS.size():
			car.shift(1)
		var prev_speed := car.speed
		var prev_meters := car.meters
		car.advance(DT, i * DT, length, true)
		max_slip = maxf(max_slip, car.slip_speed)
		if short_time == 0 and car.meters >= 18.3:
			short_time = (i + inverse_lerp(prev_meters, car.meters, 18.3)) * DT
		if to_hundred == 0 and car.speed >= HUNDRED:
			to_hundred = (i + inverse_lerp(prev_speed, car.speed, HUNDRED)) * DT
		if car.finish >= 0:
			break
	assert(car.meters == length and car.finish > to_hundred and to_hundred > short_time)
	assert(short_time > 0 and car.slip_speed == 0)
	print("%.3f m | %.0f -> %.0f rpm | 18.3 m %.3f s | 0-100 %.3f s | %.3f s @ %.2f km/h | max slip %.2f m/s" %
		[length, launch, shift_at, short_time, to_hundred, car.finish, car.speed * 3.6, max_slip])
	return {"short": short_time, "hundred": to_hundred, "finish": car.finish, "spin": car.spin_meters}


func _initialize() -> void:
	check_engine()
	check_limiter()
	var upshift: float = Engines.specs(Engines.STOCK).shift_hint
	var stock := drive(Game.LENGTHS[0], 22, upshift)
	var spin := drive(Game.LENGTHS[0], 180, upshift)
	var early := drive(Game.LENGTHS[0], 22, 3500)
	assert(stock.spin == 0 and spin.spin > 0)
	assert(stock.short < spin.short and stock.finish < spin.finish)
	assert(stock.hundred < early.hundred and stock.finish < early.finish)
	for distance in Game.LENGTHS.slice(1):
		assert(drive(distance, 22, upshift).finish > stock.finish)
	print("STOCK PASS")
	quit()
