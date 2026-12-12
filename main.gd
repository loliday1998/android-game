extends Node2D

const Fleet = preload("res://cars/fleet.gd")
var city := preload("res://city.gd").new()

const Garage = preload("res://garage_view.gd")
const GarageButton = preload("res://garage_button.gd")
const Tyres = preload("res://cars/tyres.gd")
# Only registered categories appear in the technical shop.
const Workshop = preload("res://workshop.gd")
var categories := {
	"Двигатель": Workshop.new("intake"),
	"Система питания и ЭБУ": Workshop.new("feed"),
	"Наддув": Workshop.new("turbo"),
	"КПП и сцепление": Workshop.new("box"),
	"Дифференциал": Workshop.new("diff"),
	"Шины": preload("res://tyre_shop.gd").new(),
	"Подготовка старта": Workshop.new("weight"),
	"Дино-стенд": preload("res://dyno_view.gd").new()}
var presets := preload("res://presets.gd").new()
var temperatures := {}
var garage_ps := 78
var garage_mass := 970
var category := "Шины"
var kit_slot := "front"
const View = preload("res://race_view.gd")
const Vaz = preload("res://cars/vaz_21099.tscn")
const Catalog = preload("res://cars/bumpers.gd")
const ICE = Color("#84efff")
const GOLD = Color("#ffb644")
const INK = Color("#091322")

const Racer = preload("res://racer.gd")
const LENGTHS := [402.336, 804.672, 1609.344]
const NAMES := ["¼ мили", "½ мили", "1 миля"]
const GAS := View.GAS
const UP := View.UP
const DOWN := View.DOWN
enum Screen { GARAGE_VIEW, SELECT, RACE, RESULT, TUNING, PAINT, SUSPENSION, SETTINGS, EXTERIOR, TECH, CITY, DEALER, RIMS, TINT, LOG, CAL, HUB, PRESETS, STORY, VINYL, PARKING, MISSIONS, REVIEW, PROBE, REWARDS }
var probe
var review := preload("res://run_review.gd").new()
var parking := preload("res://parking.gd").new()
var ai := {}
const Story = preload("res://story.gd")
var story := Story.new()

var sound := preload("res://audio/sound.gd").new()
var last_up := false
var rival := Vaz.instantiate()
var vehicle := Vaz.instantiate()
var screen := Screen.GARAGE_VIEW
var selected := 0
var distance := 402.336
var player := Racer.new()
var bot := Racer.new()
var elapsed := -3.0
var pedals := {}
var logbook := preload("res://telemetry.gd").new()
var calibration := preload("res://calibration.gd").new()
var progress := preload("res://progress.gd").new()
var records := ConfigFile.new()
var save_path := "user://times.cfg"
var save_failed := false


func _ready() -> void:
	records.load(save_path)
	add_child(sound)
	sound.apply_volume(records)
	add_child(rival)
	var rival_config := ConfigFile.new()
	rival_config.set_value("vaz_21099", "paint", 1)
	rival.configure(rival_config)
	rival.get_node("Body").modulate = Color(0.47, 0.63, 0.78)
	rival.scale = Vector2.ONE * 0.18
	add_child(vehicle)
	vehicle.configure(records)
	show_screen(Screen.GARAGE_VIEW)


func button(title: String, area: Rect2, action: Callable, highlight := false, font_size := 29) -> void:
	var node := Button.new()
	node.text = title
	node.position = area.position
	node.size = area.size
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", font_size)
	for state in ["normal", "hover", "pressed"]:
		var color := GOLD if highlight else Color("#28415e")
		node.add_theme_stylebox_override(state, panel(ICE if state == "pressed" else color))
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		node.add_theme_color_override(key, INK if highlight or state == "pressed" else Color.WHITE)
	node.pressed.connect(sound.play.bind("click"))
	node.pressed.connect(action)
	add_child(node)


func label_for(index: int) -> String:
	return NAMES[index] + "   ·   " + ("%.3f м" % LENGTHS[index]).replace(".", ",")


func choose(index: int) -> void:
	if index!=selected: parking.rank = 0
	selected = index
	show_screen(Screen.SELECT)


func refresh_power() -> void:
	var setup := Workshop.P.snapshot(records)
	var run := Workshop.D.pull(setup,4)
	garage_ps = roundi(run.peaks[0].y / Racer.Car.EFFICIENCY)
	garage_mass = roundi(setup.chassis.kg)


func start(reference := {}) -> void:
	logbook.clear()
	last_up = false
	story.reward = 0
	story.cut_time = 0
	distance = LENGTHS[selected]
	player = Racer.new()
	player.configure(records)
	player.motor.coolant = temperatures.get(Fleet.active(records),85.0)
	bot = Racer.new()
	var duel := story.mode==Story.Mode.KIRILL
	if story.mode!=Story.Mode.FREE: player.motor.coolant = story.start_temp
	parking.begin(self)
	var opponent := ConfigFile.new()
	if story.mode!=Story.Mode.SOLO:
		opponent = Fleet.stock(Fleet.SEVEN) if duel else parking.config(selected)
		if duel: opponent.set_value(Fleet.SEVEN,"paint",2)
		ai = {"reaction":0.22,"rev":0.8,"shift":5550} if duel else parking.driver(selected)
		if not reference.is_empty():
			opponent = ConfigFile.new()
			opponent.parse(reference.opponent)
			ai = reference.ai
		bot.configure(opponent)
		rival.configure(opponent)
		rival.scale = Vector2.ONE*0.18
		rival.get_node("Body").modulate = Color.WHITE
		rival.modulate = Color.WHITE if duel else Color("e2e8fa")
	review.start(self,opponent,reference)
	elapsed = -3.0
	save_failed = false
	show_screen(Screen.RACE)
	sound.begin(player, null if story.mode==Story.Mode.SOLO else bot)


func equip(slot: String, id: String) -> void:
	if Catalog.lookup(slot,id,vehicle.classic).id != id:
		return
	if vehicle.equipped[slot].id != id:
		sound.play("part")
	records.set_value(Fleet.active(records), slot, id)
	save_failed = records.save(save_path) != OK
	vehicle.configure(records)
	show_screen(Screen.TUNING)


const COLORS := ["Синий", "Красный", "Белый", "Графит", "Серебристый", "Зелёный"]


func control(title: String, rect: Rect2, kind: String, action: Callable, active := false, tint := Color.WHITE) -> GarageButton:
	var btn := GarageButton.new()
	btn.text = title
	btn.kind = kind
	btn.active = active
	btn.tint = tint
	btn.position = rect.position
	btn.size = rect.size
	btn.pressed.connect(sound.play.bind("click"))
	btn.pressed.connect(action)
	add_child(btn)
	return btn


func open_category(key: String) -> void:
	category = key
	calibration.page = "Старт" if key in ["Дифференциал","Подготовка старта"] else "Мотор"
	categories[key].message = ""
	show_screen(Screen.TECH)


func select_slot(slot: String) -> void:
	kit_slot = slot
	show_screen(Screen.TUNING)


func kit_controls() -> void:
	var slots := ["front","rear","skirt","front_arch","rear_arch"]
	var titles := ["Передний бампер","Задний бампер","Порог","Передняя арка","Задняя арка"]
	var count := slots.size()
	for i in count:
		control(titles[i],Rect2(25+248*i,540,238,60),"tab",select_slot.bind(slots[i]),kit_slot==slots[i])
	var choices := Catalog.options(kit_slot,vehicle.classic)
	var pitch := 1230.0/choices.size()
	for i in range(choices.size()):
		var part: Dictionary = choices[i]
		control(part.name,Rect2(30+pitch*i,626,pitch-10,70),"choice",
			equip.bind(kit_slot,part.id),vehicle.equipped[kit_slot].id==part.id)


func set_paint(index: int) -> void:
	records.set_value(Fleet.active(records), "paint", index)
	save_failed = records.save(save_path) != OK
	vehicle.configure(records)
	show_screen(Screen.PAINT)


func set_height(value: float, slot: String) -> void:
	vehicle.heights[slot] = int(value)
	vehicle.stance()
	records.set_value(Fleet.active(records), slot + "_mm", int(value))
	save_failed = records.save(save_path) != OK
	queue_redraw()


func reset_height() -> void:
	for slot in ["front", "rear"]:
		set_height(0, slot)
	show_screen(Screen.SUSPENSION)


func height_slider(slot: String, y: int) -> void:
	var slider := HSlider.new()
	slider.name = slot + "_slider"
	slider.min_value = 0 if slot=="tint" else -50
	slider.max_value = 100 if slot=="tint" else 25
	slider.step = 1 if slot=="tint" else 5
	slider.value = vehicle.darkness if slot=="tint" else vehicle.heights[slot]
	slider.position = Vector2(308, y-31)
	slider.size = Vector2(329,31)
	slider.scale = Vector2(2,2)
	for key in ["slider","grabber_area","grabber_area_highlight"]:
		var style := panel(Color("555557") if key=="slider" else GOLD)
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		slider.add_theme_stylebox_override(key,style)
	for key in ["grabber","grabber_highlight"]:
		slider.add_theme_icon_override(key,preload("res://assets/garage/knob.svg"))
	slider.value_changed.connect(set_tint if slot=="tint" else set_height.bind(slot))
	add_child(slider)


func set_tint(value: float) -> void:
	vehicle.tint(int(value))
	records.set_value(Fleet.active(records),"tint",vehicle.darkness)
	save_failed = records.save(save_path) != OK
	queue_redraw()


func set_rim(index: int) -> void:
	records.set_value(Fleet.active(records),"rim",index)
	save_failed = records.save(save_path) != OK
	vehicle.configure(records)
	show_screen(Screen.RIMS)


func owned_cars() -> Array:
	return Fleet.CARS.keys().filter(func(id): return Fleet.owned(records,id))


func cycle(step: int) -> void:
	var ids := owned_cars()
	var index := posmod(ids.find(Fleet.active(records))+step,ids.size())
	records.set_value("garage","active",ids[index])
	save_failed = records.save(save_path) != OK
	vehicle.configure(records)
	show_screen(Screen.GARAGE_VIEW)


func update_vehicle() -> void:
	vehicle.modulate = Color.WHITE
	if screen in [Screen.GARAGE_VIEW, Screen.EXTERIOR, Screen.TECH]:
		vehicle.modulate = Color("c4bcb3")
	elif screen == Screen.TUNING:
		vehicle.modulate = Color("e1cee9")
	elif screen == Screen.SUSPENSION:
		vehicle.modulate = Color("d7e1eb")
	rival.visible = screen == Screen.PARKING or (screen == Screen.RACE and story.mode!=Story.Mode.SOLO)
	if screen == Screen.PARKING:
		vehicle.visible = false
		parking.show_car(self)
		return
	vehicle.visible = screen in [Screen.GARAGE_VIEW, Screen.EXTERIOR, Screen.TUNING, Screen.PAINT, Screen.SUSPENSION, Screen.TECH, Screen.RACE, Screen.RIMS, Screen.TINT, Screen.HUB, Screen.STORY, Screen.VINYL]
	if screen == Screen.DEALER:
		vehicle.visible = not city.selected.is_empty()
		if vehicle.visible:
			vehicle.configure(Fleet.stock(city.selected))
			vehicle.scale = Vector2.ONE * 0.39
			vehicle.position = Vector2(422,482) - Vector2(1024,723)*0.39
			vehicle.roll(0)
		return
	if screen == Screen.RACE:
		var gap := 0.0 if story.mode==Story.Mode.SOLO else bot.meters - player.meters
		var nose := View.nose(gap)
		vehicle.scale = Vector2.ONE * 0.236
		var front := 2036 if vehicle.equipped.front.id != "none" else 1970
		if vehicle.classic:
			front = 1979 if vehicle.equipped.front.id != "none" else 1954
		vehicle.position = Vector2(nose - front * vehicle.scale.x, 235)
		rival.position = Vector2(nose + gap * View.UNIT - (1979 if rival.classic else 2036) * rival.scale.x, 108)
		rival.roll(bot.meters, bot.visible_spin)
		vehicle.roll(player.meters, player.visible_spin)
	else:
		if screen == Screen.HUB:
			vehicle.scale = Vector2.ONE*0.30
			vehicle.position = Vector2(335,420)-Vector2(1024,723)*0.30
			vehicle.roll(0)
			return
		if screen == Screen.TECH:
			var layout: Vector3 = {"Шины":Vector3(462,484,0.42),"Двигатель":Vector3(403,335,0.31),
				"КПП и сцепление":Vector3(274,322,0.25),"Дино-стенд":Vector3(263,302,0.233)}.get(category,Vector3(403,335,0.31))
			if category=="КПП и сцепление" and categories[category].slot!="box": layout = Vector3(403,335,0.31)
			vehicle.scale = Vector2.ONE * layout.z
			vehicle.position = Vector2(layout.x,layout.y) - Vector2(1024,723)*layout.z
			vehicle.roll(0)
			return
		var scale_factor := 0.46
		var ground := 494
		match screen:
			Screen.SUSPENSION:
				ground = 473
			Screen.PAINT:
				scale_factor = 0.514
				ground = 535
			Screen.TUNING:
				scale_factor = 0.43
		vehicle.position = Vector2(640,ground) - Vector2(1024,723)*scale_factor
		vehicle.scale = Vector2.ONE * scale_factor
		vehicle.roll(0)


func volume_changed(value: float, bus: String) -> void:
	records.set_value("audio", bus, int(value))
	sound.apply_volume(records)
	save_failed = records.save(save_path) != OK
	queue_redraw()


func volume_menu() -> void:
	for i in range(4):
		var bus: String = sound.BUSES[i]
		var slider := HSlider.new()
		slider.position = Vector2(570, 159 + i * 95)
		slider.size = Vector2(195, 40)
		slider.scale = Vector2(2, 2)
		slider.value = records.get_value("audio", bus, sound.DEFAULTS[i])
		slider.value_changed.connect(volume_changed.bind(bus))
		add_child(slider)


func volume_labels() -> void:
	draw_texture(Garage.NIGHT, Vector2.ZERO)
	draw_style_box(panel(INK), Rect2(140, 42, 1000, 635))
	caption("Настройки звука", 640, 121, 42)
	var labels := ["Общая громкость", "Двигатели", "Эффекты", "Интерфейс"]
	for i in range(4):
		var value: int = records.get_value("audio", sound.BUSES[i], sound.DEFAULTS[i])
		caption(labels[i], 355, 210 + i * 95, 29)
		caption("%d%%" % value, 1040, 210 + i * 95, 28, ICE)
	if save_failed:
		caption("Не удалось сохранить громкость", 640, 657, 20, Color.CORAL)


func show_screen(next: Screen) -> void:
	if screen==Screen.RACE:
		temperatures[player.motor.setup.car] = player.motor.coolant
	if screen == Screen.RACE or screen == Screen.RESULT:
		sound.stop(next == Screen.RESULT)
	if screen == Screen.DEALER and next != Screen.DEALER:
		vehicle.configure(records)
	if next in [Screen.GARAGE_VIEW,Screen.CITY,Screen.SELECT] and story.mode!=Story.Mode.FREE:
		selected = story.old_distance
		story.mode = Story.Mode.FREE
	if next==Screen.MISSIONS and screen!=next: progress.tab = 0
	if next in [Screen.REWARDS,Screen.MISSIONS,Screen.GARAGE_VIEW]: progress.refresh(self)
	screen = next
	pedals.clear()
	update_vehicle()
	for child in get_children():
		if child in [vehicle, rival, sound]:
			continue
		child.hide()
		child.queue_free()
	var garage := show_screen.bind(Screen.GARAGE_VIEW)
	var select := show_screen.bind(Screen.SELECT)
	match screen:
		Screen.VINYL:
			var editor = preload("res://vinyl/editor.gd").new()
			add_child(editor)
			editor.open(self)
		Screen.STORY:
			story.controls(self)
		Screen.PROBE:
			probe = preload("res://setup_probe.gd").new()
			probe.plan(review.current)
			probe.controls(self)
		Screen.REVIEW:
			review.controls(self)
		Screen.LOG:
			control("К результатам",Rect2(20,12,240,60),"tab",show_screen.bind(Screen.RESULT))
		Screen.CAL:
			calibration.controls(self)
		Screen.CITY, Screen.DEALER:
			city.controls(self)
		Screen.SETTINGS:
			volume_menu()
			button("Назад", Rect2(490, 547, 300, 78), garage)
		Screen.GARAGE_VIEW:
			refresh_power()
			review.garage(self)
			control("Ежедневная награда", Rect2(24,82,335,63),"choice",
				show_screen.bind(Screen.REWARDS),progress.available(records,progress.shown_day))
			control("Сюжет",Rect2(292,4,210,53),"tab",story.enter.bind(self))
			control("Город",Rect2(535,4,210,53),"reset",show_screen.bind(Screen.CITY))
			for step in [-1,1]:
				control("‹" if step<0 else "›",Rect2(18 if step<0 else 1174,278,88,94),
					"choice",cycle.bind(step)).disabled = owned_cars().size()<2
			control("Настройки",Rect2(1090,0,180,61),"settings",show_screen.bind(Screen.SETTINGS))
			control("Внешний тюнинг",Rect2(24,618,420,82),"nav",show_screen.bind(Screen.EXTERIOR))
			control("Тюнинг",Rect2(465,618,340,82),"nav",show_screen.bind(Screen.HUB))
			control("На трассу  ›",Rect2(827,618,425,82),"go",select)
		Screen.PRESETS:
			presets.controls(self)
		Screen.HUB:
			refresh_power()
			control("Пресеты",Rect2(340,6,223,56),"reset",show_screen.bind(Screen.PRESETS))
			control("Назад",Rect2(0,0,96,70),"back",garage)
			var i := 0
			for key in categories:
				control(key,Rect2(695,90+76*i,555,65),"tab",open_category.bind(key))
				i += 1
		Screen.TECH:
			control("Назад",Rect2(0,0,96,70),"back",garage)
			control("Разделы",Rect2(330,7,171,56),"tab",show_screen.bind(Screen.HUB))
			if category not in ["Шины","Дино-стенд"]:
				control("Калибровка",Rect2(520,7,210,56),"reset",show_screen.bind(Screen.CAL))
			categories[category].controls(self)
		Screen.EXTERIOR:
			control("Назад",Rect2(0,0,94,62),"back",garage)
			var tabs := {"Обвес":Screen.TUNING,"Посадка":Screen.SUSPENSION,"Покраска":Screen.PAINT,
				"Тонировка":Screen.TINT,"Диски":Screen.RIMS}
			var x := 16
			kit_slot = "front"
			for title in tabs:
				control(title,Rect2(x,618,240,82),"tab",show_screen.bind(tabs[title]))
				x += 252
		Screen.TUNING, Screen.PAINT, Screen.SUSPENSION, Screen.RIMS, Screen.TINT:
			control("Назад",Rect2(0,0,94,62),"back",show_screen.bind(Screen.EXTERIOR))
			if screen == Screen.TUNING:
				kit_controls()
			elif screen == Screen.RIMS:
				for i in vehicle.RIMS.size():
					var btn := control(vehicle.RIMS[i],Rect2(17+i*209,590,199,116),"rim",set_rim.bind(i),vehicle.rim==i)
					btn.preview = vehicle.wheel_texture(i)
			elif screen == Screen.TINT:
				height_slider("tint",658)
				control("Сбросить",Rect2(1014,620,242,80),"reset",func(): set_tint(0); show_screen(Screen.TINT))
			elif screen == Screen.PAINT:
				control("Винил",Rect2(1045,5,210,52),"reset",show_screen.bind(Screen.VINYL))
				var order := [0,3,1,2,4,5]
				for i in range(order.size()):
					var id: int = order[i]
					control(COLORS[id],Rect2(21+i*207,601,200,105),"swatch",
						set_paint.bind(id),vehicle.paint==id,vehicle.FINISHES[id])
			else:
				height_slider("front",609)
				height_slider("rear",676)
				control("Сбросить",Rect2(1022,604,230,83),"reset",reset_height)

		Screen.SELECT:
			for i in range(3):
				button(label_for(i), Rect2(365, 188 + i * 95, 550, 76), choose.bind(i), selected == i)
			button("Назад", Rect2(365, 502, 240, 82), garage)
			button("К соперникам", Rect2(625, 502, 290, 82), show_screen.bind(Screen.PARKING), true, 26)
		Screen.PARKING:
			parking.controls(self)
		Screen.REWARDS:
			parking.Missions.reward_controls(self)
		Screen.MISSIONS:
			parking.Missions.controls(self)
		Screen.RACE:
			button("В гараж", Rect2(32, 18, 168, 55), garage, false, 23)
		Screen.RESULT:
			if story.mode!=Story.Mode.FREE:
				control("Телеметрия",Rect2(495,604,290,56),"reset",show_screen.bind(Screen.LOG))
				if story.mode==Story.Mode.SOLO:
					control("В город",Rect2(196,507,431,78),"action",show_screen.bind(Screen.CITY))
				else:
					control("Повторить заезд",Rect2(196,507,431,78),"action",start)
				control("В гараж",Rect2(650,507,431,78),"tab",garage)
				queue_redraw()
				return
			review.result_buttons(self)
			control("Реванш",Rect2(170,506,272,81),"go",start)
			control("К соперникам",Rect2(460,506,360,81),"tab",show_screen.bind(Screen.PARKING))
			control("В гараж",Rect2(838,506,272,81),"tab",garage)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		pedals.clear()


func _input(event: InputEvent) -> void:
	if screen != Screen.RACE:
		return
	if event is InputEventScreenTouch:
		pointer(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			pointer(-1, event.position, event.pressed)
	elif event is InputEventScreenDrag and not GAS.has_point(event.position):
		pedals.erase(event.index)


func pointer(id: int, point: Vector2, pressed: bool) -> void:
	pedals.erase(id)
	if not pressed:
		return
	if GAS.has_point(point):
		pedals[id] = true
	elif elapsed >= 0:
		var previous := player.gear
		if UP.has_point(point):
			player.shift(1)
		elif DOWN.has_point(point):
			player.shift(-1)
		if player.gear != previous:
			last_up = player.gear > previous
			sound.play("shift")


func best() -> float:
	return records.get_value("times", str(selected), INF)


func _physics_process(dt: float) -> void:
	for id in temperatures:
		if screen!=Screen.RACE or id!=player.motor.setup.car:
			temperatures[id] = 82+(temperatures[id]-82)*exp(-dt*0.024)
	if screen != Screen.RACE:
		if screen==Screen.HUB and Engine.get_physics_frames()%30==0: queue_redraw()
		return
	queue_redraw()
	var gas := not pedals.is_empty()
	if elapsed < 0:
		player.rev(dt, gas)
		if story.mode!=Story.Mode.SOLO: bot.rev(dt, elapsed > -ai.rev)
		elapsed = minf(0, elapsed + dt)
		if elapsed > -0.000001:
			elapsed = 0
		sound.update(dt, elapsed)
		return
	if story.mode!=Story.Mode.SOLO and bot.road_rpm(bot.gear) >= ai.shift:
		bot.shift(1)
	var unfinished := player.finish < 0
	player.advance(dt, elapsed, distance, gas)
	if player.limiting and unfinished: story.cut_time += dt
	if story.mode!=Story.Mode.SOLO: bot.advance(dt, elapsed, distance, elapsed >= ai.reaction)
	elapsed += dt
	if unfinished: logbook.record(player,elapsed)
	sound.update(dt, elapsed)
	if unfinished and player.finish >= 0:
		sound.play("finish")
	update_vehicle()
	if unfinished and player.finish >= 0 and player.finish < best():
		records.set_value("times", str(selected), player.finish)
	if unfinished and player.finish >= 0 and story.mode==Story.Mode.FREE:
		parking.settle(self)
	if player.finish >= 0 and (story.mode==Story.Mode.SOLO or bot.finish >= 0):
		if story.mode!=Story.Mode.FREE:
			story.finish(self)
		else:
			review.finish(self)
		show_screen(Screen.RESULT if review.basis.is_empty() else Screen.REVIEW)


func panel(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	return style


func caption(value: String, x: float, y: float, size: int, color := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(x - width / 2, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _process(dt: float) -> void:
	if screen in [Screen.REWARDS,Screen.MISSIONS,Screen.GARAGE_VIEW]:
		progress.poll -= dt
		if progress.poll <= 0:
			progress.poll = 1.0
			if progress.today()!=progress.shown_day: show_screen(screen)
	if screen==Screen.PROBE and not probe.done:
		probe.step()
		queue_redraw()


func _draw() -> void:
	if screen==Screen.PROBE:
		probe.draw(self)
		return
	if screen==Screen.REVIEW:
		review.draw(self)
		return
	if screen==Screen.REWARDS:
		parking.Missions.draw_rewards(self)
		return
	if screen==Screen.MISSIONS:
		parking.Missions.draw(self)
		return
	if screen==Screen.PARKING:
		parking.draw(self)
		return
	if screen==Screen.VINYL:
		draw_texture_rect(Garage.BOOTH,Rect2(0,0,1280,517),false)
		return
	if screen==Screen.STORY:
		story.dialogue(self)
		return
	if screen==Screen.PRESETS:
		presets.draw(self)
		return
	if screen==Screen.HUB:
		Workshop.frame(self,671,421)
		var s := Workshop.P.snapshot(records)
		Garage.title(self,Fleet.CARS[s.car].title,166,135,32,GOLD)
		caption(Workshop.P.Engines.specs(s.engine).name,502,132,22)
		caption("На моторе   %d л.с.     •     %d об/мин" % [garage_ps,s.limit],332,547,24,GOLD)
		caption("Установлено    /    "+Workshop.P.ITEMS.turbo[s.ids.turbo].title,332,592,22)
		caption("Шины    /    "+Tyres.SETS[s.tyres].title,332,632,22)
		caption("%d кг  •  перед %.1f%%  •  до %d Н·м  •  ОЖ %.0f °C" % [garage_mass,s.chassis.front*100,s.safe,temperatures.get(s.car,85)],332,682,20,ICE)
		return
	if screen == Screen.LOG:
		logbook.draw(self)
		return
	if screen == Screen.CAL:
		calibration.draw(self)
		return
	if screen in [Screen.CITY,Screen.DEALER]:
		city.draw(self)
		return
	if screen == Screen.TECH:
		categories[category].draw(self)
		return
	if screen == Screen.SETTINGS:
		volume_labels()
		return
	if screen in [Screen.GARAGE_VIEW, Screen.EXTERIOR, Screen.TUNING, Screen.PAINT, Screen.SUSPENSION, Screen.SELECT, Screen.TINT, Screen.RIMS]:
		if screen == Screen.SELECT:
			draw_texture(Garage.NIGHT, Vector2.ZERO)
			draw_style_box(panel(INK), Rect2(300, 70, 680, 572))
			caption("Выберите дистанцию", 640, 146, 40)
		else:
			Garage.draw(self)
		return

	View.track(self)
	if screen == Screen.RESULT:
		results()
	else:
		View.dashboard(self)


func results() -> void:
	draw_rect(Rect2(0,412,1280,308),INK.darkened(0.35))
	draw_style_box(panel(INK), Rect2(120, 55, 1040, 627))
	if story.mode!=Story.Mode.FREE:
		story.results(self)
		return
	var title := "Вы победили" if player.finish < bot.finish else "Победа соперника"
	caption("Ничья" if player.finish == bot.finish else title,640,119,43,GOLD)
	caption(label_for(selected),640,163,26)
	caption("Вы",415,218,25,ICE)
	caption(ai.name+"   ·   "+Fleet.CARS[ai.car].title,865,218,25,Color.CORAL)
	caption("%.3f с" % player.finish,415,270,42)
	caption("%.3f с" % bot.finish,865,270,42)
	caption("Реакция  %.3f с     •     18,3 м  %.3f с     •     %.1f км/ч" % [player.reaction,player.split,player.speed*3.6],640,323,24)
	var task: Dictionary = parking.Missions.TASKS.get(parking.mission,{})
	if task.has("max_cut"):
		caption("Личный рекорд   %.3f с     •     На отсечке   %.3f с  /  %.2f с" % [best(),player.longest_cut,task.max_cut],640,369,24,ICE)
	else:
		caption("Личный рекорд   %.3f с" % best(),640,369,25,ICE)
	draw_style_box(panel(Color("18283b")),Rect2(170,399,940,83))
	if save_failed:
		caption("Не удалось сохранить результат и выплату",640,451,25,Color.CORAL)
	else:
		if parking.bonus > 0:
			caption("За заезд   +%d ₽" % parking.reward,420,432,23)
			caption("Премия за задание   +%d ₽" % parking.bonus,420,466,24,GOLD)
		else:
			caption("Награда   +%d ₽" % parking.reward,408,453,31,GOLD)
		caption("Баланс   %d ₽" % Tyres.balance(records),870,453,29)
