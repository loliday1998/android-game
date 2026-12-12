extends RefCounted

const Base = preload("res://cars/stock_21099.gd")
const Engines = preload("res://cars/engines.gd")
const FIRST := "vaz_21099"
const SEVEN := "vaz_2107"
const CLASSES := {"A":"Бюджетные","C":"Средний класс","S":"Премиум","D":"Спортивные машины",
	"X":"Спорткары","M":"Маслкары","G":"Внедорожники"}
const CARS := {
	FIRST: {"title":"ВАЗ-21099","group":"A","price":0,"engine":Engines.STOCK,
		"kg":Base.CURB_KG,"rear":false,"front_share":Base.FRONT_WEIGHT,"cg":Base.CG_HEIGHT,
		"base":Base.WHEELBASE,"gears":Base.RATIOS,"final":Base.FINAL_DRIVE},
	# Estimated static load, CG and transmission for a five-speed Classic.
	SEVEN: {"title":"ВАЗ-2107","group":"A","price":1500,"engine":"vaz_2103",
		"kg":1030.0,"rear":true,"front_share":0.53,"cg":0.54,"base":2.424,
		"gears":[3.67,2.10,1.36,1.00,0.82],"final":3.90}
}


static func owned(cfg: ConfigFile, id: String) -> bool:
	return id == FIRST or (CARS.has(id) and cfg.get_value("garage",id,false))


static func active(cfg: ConfigFile) -> String:
	var id: String = cfg.get_value("garage","active",FIRST)
	return id if owned(cfg,id) else FIRST


# Keep the starter car's legacy sections in place, including existing purchases.
static func section(cfg: ConfigFile, key: String) -> String:
	var id := active(cfg)
	return key if id == FIRST else id + "_" + key


static func stock(id: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.set_value("garage",id,true)
	cfg.set_value("garage","active",id)
	return cfg
