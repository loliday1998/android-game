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
var harmonic := 0.0
var lambda_target := 0.90
var lambda_actual := 0.90
var heat_limited := false
var coolant := 85.0
var timing_error := 0.0
var hardware := {}
var inlet := 25.0
var warning := ""
var rotor := 0.0 # rad/s
var boost := 0.0 # bar gauge
var back_pressure := 0.0


func _init(config := Parts.snapshot(ConfigFile.new())) -> void:
	setup = config
	for slot in setup.ids:
		hardware[slot] = Parts.ITEMS[slot][setup.ids[slot]]
	ratios = config.ratios
	intake = Parts.ITEMS.intake[config.ids.intake]
	exhaust = Parts.ITEMS.exhaust[config.ids.exhaust]
	muffler = Parts.ITEMS.muffler[config.ids.muffler]
	kit = Parts.ITEMS.turbo[config.ids.turbo]
	harmonic = muffler.harmonic + (0.10 if config.ids.exhaust=="header_flow" else 0.0)


func ratio(gear: int) -> float:
	return ratios[gear-1] * ratios[5]


func transmitted(nm: float) -> float:
	return minf(nm,minf(hardware.clutch.nm,hardware.box.nm))


func wheel_torque(nm: float, number: int) -> float:
	return transmitted(nm) * ratio(number) * Car.EFFICIENCY


static func ps(nm: float, rpm: float) -> float:
	return nm * rpm * TAU / (60.0 * PS_WATTS)


static func cutoff(values: Array, gear: int, limit: float) -> float:
	return limit * TAU / 60 * Car.ROLLING_RADIUS * 3.6 / (values[gear-1]*values[5])


func shaft_fraction() -> float:
	return rotor * 60 / TAU / kit.rated_rpm if setup.target > 0 else 0.0


# Full-load reference curve already includes factory restrictions. Pressure
# losses scale with squared normalized mass flow, including compressed air.
func target_pressure() -> float:
	if setup.target==0: return 0
	if setup.ids.ecu=="pro_ecu":
		return clampf(setup.settings.get(setup.ids.turbo+"_gear"+str(gear),setup.target),0,kit.max_bar)
	return setup.target


# Bilinear maps: 1500/3750/6000 rpm and 50/100% normalized filling.
func mapped(prefix: String, rpm: float, load: float, fallback: float) -> float:
	var x := clampf((rpm-1500)/2250,0,2)
	var col := mini(1,int(x))
	var rows := []
	for i in 2:
		var key := prefix+str(i)
		rows.append(lerpf(setup.settings.get(key+str(col),fallback),
			setup.settings.get(key+str(col+1),fallback),x-col))
	return lerpf(rows[0],rows[1],clampf(load*2-1,0,1))


func combustion(engine: Dictionary, rpm: float, nm: float) -> float:
	var t: Dictionary = setup.settings
	var load := nm/float(engine.peak_nm)
	var optimum := 18.0+rpm/500.0-boost*9.0
	var advance := optimum
	var capacity := 0.0
	lambda_target = 0.90
	if setup.ids.feed=="carb":
		var fuel: float = t.get("fuel",110)
		var air: float = t.get("air",155)
		lambda_target *= pow(110/fuel,2)*lerpf(1,pow(air/155,2),clampf(rpm/6000,0,1))
		capacity = Parts.ITEMS.feed.carb.flow*pow(fuel/110,2)
		if setup.ids.spark=="electronic": advance += t.get("trim",0)
	else:
		capacity = minf(Parts.ITEMS.injectors[setup.ids.injectors].flow,Parts.ITEMS.pump[setup.ids.pump].flow)
		if setup.ids.ecu=="pro_ecu":
			lambda_target = mapped("mix",rpm,load,0.90)
			advance += mapped("angle",rpm,load,0)
	# Approximate 0.32 kg/kWh at lambda 0.90. Restrict delivered fuel.
	var demand := nm*rpm*TAU/60000*0.32*0.90
	lambda_actual = maxf(lambda_target,demand/capacity)
	timing_error = advance-optimum
	var knock := maxf(0,(hardware.piston.cr-9.5)*4+advance-optimum+boost*6+(inlet-25)*0.08+(lambda_actual-0.92)*26-5)
	if knock>0: warning = "Риск детонации"
	if lambda_actual>lambda_target+0.001: warning = "Предел подачи топлива"
	var mixture := minf(1,0.96/lambda_actual)*exp(-4*pow(lambda_actual-0.9,2))
	return nm*mixture*exp(-0.002*pow(advance-optimum,2)-0.045*knock)


# Estimated lumped block + coolant capacity (kJ/K), heat rates in kW.
# speed is road speed in m/s, independent of driven-wheel slip.
const CAPACITY := 90.0
const AMBIENT := 25.0


func thermal_step(dt: float, speed: float, heat_kw: float) -> void:
	var thermostat := smoothstep(82.0,96.0,coolant)
	var fan := 0.46*smoothstep(91.0,98.0,coolant)
	var ram := 1.0-exp(-absf(speed)/16.0)
	var airflow := 0.065+0.935*(ram+fan*(1.0-ram))
	var conductance: float = 0.023 + hardware.radiator.kw_per_k*thermostat*airflow
	coolant += (heat_kw - conductance*(coolant-AMBIENT))*dt/CAPACITY


func free_rev(dt: float, rpm: float, speed := 0.0) -> void:
	# Friction and idle combustion without tractive load.
	thermal_step(dt,speed,1.8+0.0009*maxf(0,rpm-900))


func step(engine: Dictionary, rpm: float, loaded: bool, dt: float, speed := 0.0) -> float:
	heat_limited = false
	warning = ""
	var stock := Engines.torque(engine,rpm)
	var cam: float = hardware.cam.phase*(smoothstep(2300,6000,rpm)*2-1)
	var head := pow(rpm/6000,2)
	stock *= (1.0+cam)*(1.0+0.10*head)/(1.0+hardware.head.loss*head)
	# Relative ideal-cycle efficiency. Lower compression trades efficiency for knock margin.
	stock *= (1-pow(hardware.piston.cr,-0.32))/(1-pow(9.5,-0.32))
	var flow: float = rpm / engine.power_rpm * stock / engine.peak_nm
	var target := target_pressure()
	var charged: bool = setup.target > 0.0
	var q2 := pow(flow * (1.0 + boost),2) if loaded else 0.0
	# Turbo kit supplies the matching collector for either front pipe.
	back_pressure = q2 * ((exhaust.turbo_loss*0.42/kit.ar if charged else exhaust.loss) + muffler.loss)
	if charged:
		var exhaust_flow := sqrt(q2) * smoothstep(kit.onset,kit.full,rpm)
		var wastegate := smoothstep(target*0.88,target*1.03,boost) if target>0 else 1.0
		var drive: float = kit.drive_nm * exhaust_flow * (1.0-wastegate) / (1.0+back_pressure)
		var drag: float = kit.drag * rotor * (1.0+0.60*shaft_fraction())
		rotor = clampf(rotor + dt*(drive-drag)/kit.inertia,0,kit.rated_rpm*TAU/60)
		var pressure: float = kit.max_bar * pow(shaft_fraction(),2) if loaded else 0.0
		var lag: float = kit.fill if loaded else kit.vent
		boost = lerpf(boost,pressure,1.0-exp(-dt/lag))
	if not loaded:
		free_rev(dt,rpm,speed)
		inlet = lerpf(inlet,25,1-exp(-dt))
		return 0
	var reference: float = Parts.ITEMS.intake.air_std.loss + Parts.ITEMS.exhaust.header_std.loss + Parts.ITEMS.muffler.quiet.loss
	inlet = 25.0 + 60.0*boost*(1-hardware.cooler.eff)+0.4*maxf(0,coolant-100)
	var density: float = (1.0 + boost * kit.get("efficiency",0.0))*298/(273+inlet)
	var nm := combustion(engine,rpm,stock*density*(1.0+reference*flow*flow)/(1.0+intake.loss*q2+back_pressure))
	var heat := 1.0 + absf(timing_error)*0.018 + absf(lambda_actual-0.90)*1.5 + (0.25 if warning else 0.0)
	# Base heat on fuel burned before the timing-related loss in shaft work.
	var kw := nm*exp(0.002*pow(timing_error,2))*rpm*TAU/60000
	thermal_step(dt,speed,1.8+0.58*kw*heat)
	if nm>setup.safe:
		warning = "Предел нагрузки двигателя"
		nm = setup.safe
	if rpm>setup.ceiling:
		warning = "Превышение оборотов"
		nm *= clampf(1-(rpm-setup.ceiling)/300,0,1)
	if coolant>105:
		heat_limited = true
		warning = "Перегрев  %.0f °C" % coolant
		nm *= clampf(1-(coolant-105)*0.012,0.55,1)
	if nm>hardware.box.nm: warning = "Предел момента КПП"
	elif nm>hardware.clutch.nm: warning = "Сцепление буксует"
	return nm
