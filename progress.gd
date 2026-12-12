extends RefCounted

const Wallet = preload("res://cars/tyres.gd")
const Fleet = Wallet.Fleet
const PRIZES := [50,75,100,125,150,200,300]
const DAILY := {
	"finish":{"name":"На ходу", "goal":"Финишируйте в двух обычных заездах", "target":2, "pay":120},
	"vinyl":{"name":"Свой стиль", "goal":"Сохраните ливрею с винилом", "target":1, "pay":60},
	"route":{"name":"Дистанция дня", "goal":"Финишируйте на дистанции %s", "target":1, "pay":100}
}
const CAREER := {
	"win":{"name":"Первая победа", "goal":"Победите соперника с парковки", "target":1, "pay":250},
	"seven":{"name":"Классика", "goal":"Купите ВАЗ-2107 в автосалоне", "target":1, "pay":300},
	"routes":{"name":"Вся прямая", "goal":"Финишируйте на всех трёх дистанциях", "target":3, "pay":500}
}

var clock := func(): return Time.get_date_string_from_system(false)
var tab := 0
var shown_day := ""
var poll := 0.0


func today() -> String:
	return clock.call()


static func day(cfg: ConfigFile) -> String:
	return cfg.get_value("daily","date","")


static func route(date: String) -> int:
	# Use calendar components, not elapsed local seconds (DST).
	return posmod(floori(Time.get_unix_time_from_datetime_string(date+"T00:00:00")/86400.0),3)


static func advance(cfg: ConfigFile, date: String) -> void:
	# The newest observed local ISO date is also the rollback watermark.
	if date <= day(cfg): return
	if cfg.has_section("daily"): cfg.erase_section("daily")
	cfg.set_value("daily","date",date)


static func available(cfg: ConfigFile, date: String) -> bool:
	return date >= day(cfg) and date > cfg.get_value("login","last","")


static func position(cfg: ConfigFile) -> int:
	return cfg.get_value("login","count",0) % PRIZES.size()


# Event handlers participate in the save of the action that generated the event.
func finish(cfg: ConfigFile, distance: int, won: bool) -> void:
	var date := today()
	advance(cfg,date)
	if date == day(cfg):
		cfg.set_value("daily","finish",mini(DAILY.finish.target,count(cfg,"daily","finish")+1))
		if distance == route(date): cfg.set_value("daily","route",1)
	if won: cfg.set_value("career","win",1)
	var routes: Array = cfg.get_value("career","distances",[])
	if not routes.has(distance):
		routes.append(distance)
		cfg.set_value("career","distances",routes)


func livery(cfg: ConfigFile) -> void:
	var date := today()
	advance(cfg,date)
	if date == day(cfg): cfg.set_value("daily","vinyl",1)


static func count(cfg: ConfigFile, section: String, id: String) -> int:
	# Ownership is the purchase receipt, including saves made before missions.
	if id == "seven": return int(Fleet.owned(cfg,Fleet.SEVEN))
	if id == "routes": return cfg.get_value("career","distances",[]).size()
	return cfg.get_value(section,id,0)


static func payable(cfg: ConfigFile, section: String, id: String, date: String) -> int:
	if section == "login":
		return PRIZES[position(cfg)] if available(cfg,date) else 0
	if section == "daily" and date != day(cfg): return 0
	var task: Dictionary = (DAILY if section=="daily" else CAREER)[id]
	if cfg.get_value(section,id+"_paid",false) or count(cfg,section,id)<task.target: return 0
	return task.pay


static func copy(cfg: ConfigFile) -> ConfigFile:
	var staged := ConfigFile.new()
	staged.parse(cfg.encode_to_text())
	return staged


# Replace the whole save only after the new wallet and receipt are on disk.
static func commit(g, cfg: ConfigFile) -> void:
	var path := ProjectSettings.globalize_path(g.save_path)
	var tmp := path+".new"
	g.save_failed = cfg.save(tmp)!=OK or DirAccess.rename_absolute(tmp,path)!=OK
	if not g.save_failed: g.records = cfg


func refresh(g) -> void:
	shown_day = today()
	if shown_day > day(g.records):
		var cfg := copy(g.records)
		advance(cfg,shown_day)
		commit(g,cfg)


func claim(g, section: String, id: String, date: String) -> void:
	if date == today():
		var cfg := copy(g.records)
		advance(cfg,date)
		var rubles := payable(cfg,section,id,date)
		if rubles > 0:
			if section == "login":
				cfg.set_value("login","last",date)
				cfg.set_value("login","count",cfg.get_value("login","count",0)+1)
			else:
				cfg.set_value(section,id+"_paid",true)
			Wallet.credit(cfg,rubles)
			commit(g,cfg)
	g.show_screen(g.screen)
