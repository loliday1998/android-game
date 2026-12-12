extends RefCounted

const Parts = preload("res://cars/parts.gd")
const Car = Parts.Car
const Engines = Parts.Engines
const PS_WATTS := 735.499
var setup: Dictionary
var ratios: Array
var intake: Dictionary
var exhaust: Dictionary
var muffler: Dictionary
var kit: Dictionary
var gear := 1
var rotor := 0.0 # rad/s
var boost := 0.0 # bar gauge
var back_pressure := 0.0


func _init(config := Parts.snapshot(ConfigFile.new())) -> void:
	setup = config
	ratios = config.ratios
	intake = Parts.ITEMS.intake[config.ids.intake]
	exhaust = Parts.ITEMS.exhaust[config.ids.exhaust]
	muffler = Parts.ITEMS.muffler[config.ids.muffler]
	kit = Parts.ITEMS.turbo[config.ids.turbo]


func ratio(gear: int) -> float:
	return ratios[gear-1] * ratios[5]


func wheel_torque(nm: float, gear: int) -> float:
	return nm * ratio(gear) * Car.EFFICIENCY


static func ps(nm: float, rpm: float) -> float:
	return nm * rpm * TAU / (60.0 * PS_WATTS)


static func cutoff(values: Array, gear: int, limit: float) -> float:
	return limit * TAU / 60 * Car.ROLLING_RADIUS * 3.6 / (values[gear-1]*values[5])


func shaft_fraction() -> float:
	return rotor * 60 / TAU / kit.rated_rpm if setup.target > 0 else 0.0


# Full-load reference curve already includes factory restrictions. Pressure
# losses scale with squared normalized mass flow, including compressed air.
func step(engine: Dictionary, rpm: float, loaded: bool, dt: float) -> float:
	var stock := Engines.torque(engine,rpm)
	var flow: float = rpm / engine.power_rpm * stock / engine.peak_nm
	var charged: bool = setup.target > 0.0
	var q2 := pow(flow * (1.0 + boost),2) if loaded else 0.0
	# Turbo kit supplies the matching collector for either front pipe.
	back_pressure = q2 * ((exhaust.turbo_loss if charged else exhaust.loss) + muffler.loss)
	if charged:
		var exhaust_flow := sqrt(q2) * smoothstep(kit.onset,kit.full,rpm)
		var wastegate := smoothstep(setup.target*0.88,setup.target*1.03,boost)
		var drive: float = kit.drive_nm * exhaust_flow * (1.0-wastegate) / (1.0+back_pressure)
		var drag: float = kit.drag * rotor * (1.0+0.60*shaft_fraction())
		rotor = clampf(rotor + dt*(drive-drag)/kit.inertia,0,kit.rated_rpm*TAU/60)
		var pressure: float = kit.max_bar * pow(shaft_fraction(),2) if loaded else 0.0
		var lag: float = kit.fill if loaded else kit.vent
		boost = lerpf(boost,pressure,1.0-exp(-dt/lag))
	if not loaded:
		return 0
	var reference: float = Parts.ITEMS.intake.air_std.loss + Parts.ITEMS.exhaust.header_std.loss + Parts.ITEMS.muffler.quiet.loss
	var density: float = 1.0 + boost * kit.get("efficiency",0.0)
	return stock * density * (1.0 + reference*flow*flow) / (1.0 + intake.loss*q2 + back_pressure)
