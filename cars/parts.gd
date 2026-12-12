extends RefCounted

const Fleet = preload("res://cars/fleet.gd")

const Car = preload("res://cars/stock_21099.gd")
const Engines = preload("res://cars/engines.gd")
const Tyres = preload("res://cars/tyres.gd")
const SLOTS := {"intake":"Впуск", "exhaust":"Выпуск", "muffler":"Глушитель", "turbo":"Турбина", "box":"КПП","ecu":"ЭБУ"}
# Each slot's first entry is factory equipment. IDs are permanent save keys.
const ITEMS := {
	"ecu":{
		"base_ecu":{"title":"Заводской","price":0,"limit":6300},
		"pro_ecu":{"title":"Программируемый","price":300,"limit":7200}},
	"intake": {
		"air_std":{"title":"Штатный впуск","price":0,"loss":0.040},
		"air_flow":{"title":"Спортивный впуск","price":200,"loss":0.015}},
	"exhaust": {
		"header_std":{"title":"Штатный выпуск","price":0,"loss":0.055,"turbo_loss":0.075},
		"header_flow":{"title":"Спортивный выпуск","price":250,"loss":0.023,"turbo_loss":0.044}},
	"muffler": {
		"quiet":{"title":"Штатный глушитель","price":0,"loss":0.025,"gain":1.0,"harmonic":0.0},
		"straight":{"title":"Спортивный глушитель","price":150,"loss":0.009,"gain":1.12,"harmonic":0.26}},
	"turbo": {
		"na":{"title":"Атмосферный","price":0,"max_bar":0.0},
		"t15":{"title":"Турбокомплект T15","price":900,"max_bar":0.65,"default_bar":0.45,
			"inertia":0.000018,"drag":0.000018,"drive_nm":0.50,"rated_rpm":150000.0,
			"onset":1300.0,"full":3600.0,"fill":0.14,"vent":0.055,"efficiency":0.86,"dump":true}},
	"box": {
		"five":{"title":"Штатная","price":0,"adjustable":false},
		"close":{"title":"Регулируемая","price":500,"adjustable":true}}
}
const FIT := {"vaz_21099":[Engines.STOCK,"vaz_21083"],"vaz_2107":["vaz_2103"]}
const LOW := [2.50,1.50,1.00,0.75,0.55,3.00]
const HIGH := [4.50,3.00,2.30,1.80,1.50,5.00]


static func compatible(cfg: ConfigFile) -> bool:
	var id := Fleet.active(cfg)
	return cfg.get_value(id,"engine_id",Fleet.CARS[id].engine) in FIT.get(id,[])


static func owned(cfg: ConfigFile, slot: String, id: String) -> bool:
	return ITEMS[slot].has(id) and (ITEMS[slot][id].price == 0 or cfg.get_value(Fleet.section(cfg,"parts"),id,false))


static func installed(cfg: ConfigFile, slot: String) -> String:
	var id: String = cfg.get_value(Fleet.active(cfg),slot,"")
	return id if compatible(cfg) and owned(cfg,slot,id) else ITEMS[slot].keys()[0]


static func change(cfg: ConfigFile, slot: String, id: String, buy: bool) -> String:
	if not compatible(cfg) or not ITEMS[slot].has(id):
		return "Несовместимая деталь"
	if buy:
		if owned(cfg,slot,id):
			return ""
		return Tyres.pay(cfg,Fleet.section(cfg,"parts"),id,ITEMS[slot][id].price)
	if not owned(cfg,slot,id):
		return "Сначала купите деталь"
	cfg.set_value(Fleet.active(cfg),slot,id)
	return ""


static func factory(id := Fleet.FIRST) -> Array:
	var car: Dictionary = Fleet.CARS[id]
	return car.gears + [car.final]


static func valid(values: Array) -> bool:
	if values.size() != 6:
		return false
	for i in 6:
		var v = values[i]
		if not (v is float or v is int) or not is_finite(v) or v < LOW[i] or v > HIGH[i]:
			return false
		if i > 0 and i < 5 and v >= values[i-1]:
			return false
	return true


static func snapshot(cfg: ConfigFile) -> Dictionary:
	var ids := {}
	for slot in SLOTS:
		ids[slot] = installed(cfg,slot)
	var car := Fleet.active(cfg)
	var ratios := factory(car)
	if ITEMS.box[ids.box].adjustable:
		var saved = cfg.get_value(Fleet.section(cfg,"setup"),"ratios",[])
		if saved is Array and valid(saved):
			ratios = saved.duplicate()
	var kit: Dictionary = ITEMS.turbo[ids.turbo]
	var target := 0.0
	if kit.max_bar > 0:
		target = clampf(snappedf(cfg.get_value(Fleet.section(cfg,"setup"),ids.turbo,kit.default_bar),0.05),0.05,kit.max_bar)
	var tune := Fleet.section(cfg,"setup")
	var programmable: bool = ids.ecu=="pro_ecu"
	var ceiling := 6300
	var limit := clampi(snappedi(cfg.get_value(tune,"limit",6300),100),4500,ceiling) if programmable else 6300
	var lamp := clampi(cfg.get_value(tune,"lamp",0),0,limit-100)
	return {"limit":limit,"ceiling":ceiling,"lamp":lamp,"ids":ids,"ratios":ratios,"target":target,"tyres":Tyres.installed(cfg),
		"car":car,"engine":cfg.get_value(car,"engine_id",Fleet.CARS[car].engine)}
