extends RefCounted

const Fleet = preload("res://cars/fleet.gd")

const Car = preload("res://cars/stock_21099.gd")
const Engines = preload("res://cars/engines.gd")
const Tyres = preload("res://cars/tyres.gd")
const SLOTS := {"intake":"Впуск", "exhaust":"Выпуск", "muffler":"Глушитель", "turbo":"Турбина", "box":"КПП","ecu":"ЭБУ",
	"feed":"Питание","spark":"Зажигание","injectors":"Форсунки","pump":"Насос",
	"piston":"Поршни","rod":"Шатуны","bearing":"Вкладыши","cam":"Распредвал","head":"ГБЦ",
	"spring":"Пружины","cooler":"Интеркулер","radiator":"Радиатор","clutch":"Сцепление",
	"flywheel":"Маховик","diff":"Дифференциал","weight":"Салон","battery":"АКБ"}
# First free, compatible entry is stock. IDs are permanent per-car save keys.
# kg: set mass; nm: crank torque; limit: rpm; inertia: kg m²; flow: kg/h.
# loss: dimensionless; cr: compression ratio; duration: crank degrees;
# cool: 1/s; position: fraction of wheelbase measured from the front axle.
const ITEMS := {
	"piston":{
		"cast":{"title":"Литые","price":0,"kg":1.40,"nm":160,"cr":9.5,"limit":6900},
		"forged":{"title":"Кованые","price":320,"kg":1.24,"nm":250,"cr":8.8,"limit":7500}},
	"rod":{
		"rods_std":{"title":"Штатные","price":0,"kg":2.4,"nm":175,"limit":6700},
		"rods_h":{"title":"H-профиль","price":270,"kg":2.20,"nm":270,"limit":7400}},
	"bearing":{
		"plain":{"title":"Штатные","price":0,"kg":0.24,"nm":180,"limit":6900},
		"tri":{"title":"Триметалл","price":140,"kg":0.22,"nm":280,"limit":7500}},
	"cam":{
		"cam_std":{"title":"Дорожный","price":0,"phase":0,"duration":240},
		"cam_top":{"title":"Верховой","price":270,"phase":0.12,"duration":280}},
	"head":{
		"head_std":{"title":"Штатная","price":0,"loss":0.10},
		"ported":{"title":"Доработка каналов","price":350,"loss":0.045}},
	"spring":{
		"spring_std":{"title":"Штатные","price":0,"limit":6300},
		"spring_r":{"title":"Усиленные","price":140,"limit":7300}},
	"cooler":{
		"bypass":{"title":"Без охладителя","price":0,"eff":0.0},
		"aircool":{"title":"Воздушный","price":210,"eff":0.65}},
	"radiator":{
		"rad_std":{"title":"Штатный","price":0,"kw_per_k":0.50},
		"rad_big":{"title":"Двухрядный","price":200,"kw_per_k":0.78}},
	"clutch":{
		"organic":{"title":"Органика","price":0,"nm":155},
		"ceramic":{"title":"Керамика","price":240,"nm":260}},
	"flywheel":{
		"wheel_std":{"title":"Штатный","price":0,"inertia":0.085,"kg":6.5},
		"light":{"title":"Облегчённый","price":180,"inertia":0.050,"kg":4.1}},
	"diff":{
		"open":{"title":"Открытый","price":0,"bias":1.0},
		"helical":{"title":"Винтовой","price":250,"bias":2.5},
		"plate":{"title":"Дисковый","price":300,"preload":45,"lock":0.60},
		"spool":{"title":"Жёсткий","price":170,"lock":1.0}},
	"weight":{
		"full":{"title":"Полный салон","price":0,"kg":0,"position":0.0},
		"strip":{"title":"Без заднего ряда","price":100,"kg":-32,"position":0.84}},
	"battery":{
		"underhood":{"title":"Под капотом","price":0,"kg":15,"position":0.05},
		"trunk":{"title":"В багажнике","price":90,"kg":15,"position":1.05}},
	"feed":{
		"carb":{"title":"Карбюратор","price":0,"cars":[Fleet.SEVEN],"flow":24},
		"mpi":{"title":"Впрыск MPI","price":550,"cars":[Fleet.SEVEN],"flow":32},
		"injection":{"title":"Штатный впрыск","price":0,"cars":[Fleet.FIRST],"flow":32}},
	"spark":{
		"distributor":{"title":"Трамблёр","price":0,"trim":0},
		"electronic":{"title":"Контроллер","price":120,"trim":8}},
	"injectors":{
		"jets_std":{"title":"Штатные","price":0,"flow":26},
		"jets_big":{"title":"Увеличенные","price":190,"flow":48}},
	"pump":{
		"pump_std":{"title":"Штатный","price":0,"flow":30},
		"pump_big":{"title":"Спортивный","price":170,"flow":55}},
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
			"ar":0.42,"inertia":0.000018,"drag":0.000018,"drive_nm":0.50,"rated_rpm":150000.0,
			"onset":1300.0,"full":3600.0,"fill":0.14,"vent":0.055,"efficiency":0.86,"dump":true},
		"t25":{"title":"Турбина T25","price":1250,"max_bar":1.1,"default_bar":0.75,
			"ar":0.64,"inertia":0.000032,"drag":0.000016,"drive_nm":0.56,"rated_rpm":145000.0,
			"onset":2200.0,"full":4700.0,"fill":0.18,"vent":0.05,"efficiency":0.85,"dump":true}},
	"box": {
		"five":{"title":"Штатная","price":0,"nm":185,"adjustable":false},
		"close":{"title":"Регулируемая","price":500,"nm":260,"adjustable":true}}
}
const FIT := {"vaz_21099":[Engines.STOCK,"vaz_21083"],"vaz_2107":["vaz_2103"]}
const LOW := [2.50,1.50,1.00,0.75,0.55,3.00]
const HIGH := [4.50,3.00,2.30,1.80,1.50,5.00]


static func compatible(cfg: ConfigFile) -> bool:
	var id := Fleet.active(cfg)
	return cfg.get_value(id,"engine_id",Fleet.CARS[id].engine) in FIT.get(id,[])


static func owned(cfg: ConfigFile, slot: String, id: String) -> bool:
	return ITEMS[slot].has(id) and (ITEMS[slot][id].price == 0 or cfg.get_value(Fleet.section(cfg,"parts"),id,false))


static func fits(car: String, slot: String, id: String) -> bool:
	return ITEMS.has(slot) and ITEMS[slot].has(id) and car in ITEMS[slot][id].get("cars",FIT.keys())


static func stock_id(car: String, slot: String) -> String:
	for id in ITEMS[slot]:
		if fits(car,slot,id) and ITEMS[slot][id].price==0: return id
	return ""


static func conflict(ids: Dictionary) -> String:
	if ids.feed=="carb":
		if ids.ecu=="pro_ecu" or ids.injectors!="jets_std" or ids.pump!="pump_std":
			return "Нужен впрыск MPI"
		if ids.turbo=="t25": return "Для T25 нужен впрыск MPI"
	if ids.turbo=="t25" and ids.exhaust!="header_flow":
		return "Для T25 нужен спортивный выпуск"
	return ""


static func installed(cfg: ConfigFile, slot: String) -> String:
	var id: String = cfg.get_value(Fleet.active(cfg),slot,"")
	var car := Fleet.active(cfg)
	return id if compatible(cfg) and fits(car,slot,id) and owned(cfg,slot,id) else stock_id(car,slot)


static func change(cfg: ConfigFile, slot: String, id: String, buy: bool) -> String:
	if not compatible(cfg) or not fits(Fleet.active(cfg),slot,id):
		return "Несовместимая деталь"
	var ids: Dictionary = snapshot(cfg).ids
	ids[slot] = id
	var reason := conflict(ids)
	if reason: return reason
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
	var programmable: bool = ids.ecu=="pro_ecu" and ids.feed!="carb"
	var settings := {}
	for key in cfg.get_section_keys(tune) if cfg.has_section(tune) else []:
		settings[key] = cfg.get_value(tune,key)
	var ceiling: int = ITEMS.ecu[ids.ecu].limit
	var safe := 1000
	for key in ["rod","piston","bearing","spring"]:
		var item: Dictionary = ITEMS[key][ids[key]]
		ceiling = mini(ceiling,item.limit)
		safe = mini(safe,item.get("nm",1000))
	var limit := clampi(snappedi(cfg.get_value(tune,"limit",6300),100),4500,ceiling) if programmable else 6300
	var lamp := clampi(cfg.get_value(tune,"lamp",0),0,limit-100)
	return {"chassis":chassis(car,ids),"safe":safe,"settings":settings,"limit":limit,"ceiling":ceiling,"lamp":lamp,"ids":ids,"ratios":ratios,"target":target,"tyres":Tyres.installed(cfg),
		"car":car,"engine":cfg.get_value(car,"engine_id",Fleet.CARS[car].engine)}

# Position is measured from the front axle in wheelbases. Catalogue weights
# are assembly totals, so only differences from the factory car are added.
static func chassis(car: String, ids: Dictionary) -> Dictionary:
	var base: Dictionary = Fleet.CARS[car]
	var kg: float = base.kg
	var rear: float = kg*(1.0-base.front_share)
	var inertia := 0.14
	for key in ["piston","bearing","rod","flywheel","weight","battery"]:
		var item: Dictionary = ITEMS[key][ids[key]]
		var stock: Dictionary = ITEMS[key][stock_id(car,key)]
		var delta: float = item.kg-stock.kg
		kg += delta
		rear += item.kg*item.get("position",0.10)-stock.kg*stock.get("position",0.10)
		if key=="flywheel": inertia += item.inertia-stock.inertia
		elif key in ["piston","rod"]: inertia += delta*0.04*0.04*0.5
	return {"kg":kg,"front":1.0-rear/kg,"inertia":inertia}
