extends RefCounted

const Fleet = preload("res://cars/fleet.gd")

const INITIAL_BALANCE := 5000
const SETS := {
	"stock": {"title": "Штатные", "price": 0, "grip": 1.0, "image": preload("res://assets/garage/tyre-0.webp")},
	"sport": {"title": "Спортивные", "price": 3000, "grip": 1.10, "image": preload("res://assets/garage/tyre-1.webp")},
}


static func balance(cfg: ConfigFile) -> int:
	return cfg.get_value("wallet", "rubles", INITIAL_BALANCE)


static func owned(cfg: ConfigFile, id: String) -> bool:
	return id == "stock" or cfg.get_value(Fleet.section(cfg,"tyres"), id, false)


static func installed(cfg: ConfigFile) -> String:
	var id: String = cfg.get_value(Fleet.active(cfg), "tyres", "stock")
	return id if SETS.has(id) and owned(cfg, id) else "stock"


static func purchase(cfg: ConfigFile, id: String) -> String:
	if owned(cfg, id):
		return ""
	return pay(cfg,Fleet.section(cfg,"tyres"),id,SETS[id].price)


static func pay(cfg: ConfigFile, section: String, id: String, price: int) -> String:
	if cfg.get_value(section,id,false):
		return ""
	if balance(cfg) < price:
		return "Не хватает денег"
	cfg.set_value("wallet", "rubles", balance(cfg) - price)
	cfg.set_value(section, id, true)
	return ""


static func credit(cfg: ConfigFile, rubles: int) -> void:
	cfg.set_value("wallet","rubles",balance(cfg)+rubles)
