extends RefCounted

const Fleet = preload("res://cars/fleet.gd")
const Parts = preload("res://cars/parts.gd")

# Reaction in seconds after green, rev-up in seconds before green, shift in rpm.
const DRIVERS := [
	{"name":"Илья","car":Fleet.FIRST,"paint":1,"build":"Заводская комплектация",
		"parts":{},"reaction":1.05,"rev":0.8,"shift":5350,"times":[20.751,32.303,52.460]},
	{"name":"Денис","car":Fleet.SEVEN,"paint":5,"build":"Главная пара 4,44",
		"parts":{"box":"close"},"final":4.44,"reaction":0.08,"rev":0.35,"shift":5500,"times":[20.432,32.189,52.826]},
	{"name":"Алина","car":Fleet.FIRST,"paint":4,"build":"Спортивный впуск и выпуск • ГБЦ",
		"parts":{"intake":"air_flow","exhaust":"header_flow","head":"ported","flywheel":"light"},
		"reaction":0.12,"rev":0.37,"shift":5900,"times":[18.779,29.783,49.284]}
]


static func config(index: int) -> ConfigFile:
	var driver: Dictionary = DRIVERS[index]
	var cfg := Fleet.stock(driver.car)
	cfg.set_value(driver.car,"paint",driver.paint)
	for slot in driver.parts:
		var id: String = driver.parts[slot]
		cfg.set_value(Fleet.section(cfg,"parts"),id,true)
		cfg.set_value(driver.car,slot,id)
	if driver.has("final"):
		var ratios := Parts.factory(driver.car)
		ratios[5] = driver.final
		cfg.set_value(Fleet.section(cfg,"setup"),"ratios",ratios)
	return cfg


# Bench times (seconds, 60 Hz) determine display order only. No finish time
# is passed into Racer. Run tests/parking.gd after changing a car or driver.
const LEVELS := ["Легко","Средне","Сложно"]
# Rows correspond to quarter, half and full mile. Columns are difficulty ranks.
const WIN := [[150,250,400],[230,370,580],[350,550,850]]
const FINISH := [30,45,70]


static func order(distance_index: int) -> Array:
	var result := range(DRIVERS.size())
	result.sort_custom(func(a,b): return DRIVERS[a].times[distance_index]>DRIVERS[b].times[distance_index])
	return result
