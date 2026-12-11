extends Node2D

const GARAGE = preload("res://assets/garage.png")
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
enum Screen { GARAGE_VIEW, SELECT, RACE, RESULT, TUNING, PAINT, SUSPENSION, SETTINGS }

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
	selected = index
	show_screen(Screen.SELECT)


func start() -> void:
	distance = LENGTHS[selected]
	player = Racer.new()
	player.engine_id = records.get_value("vaz_21099", "engine_id", player.engine_id)
	bot = Racer.new()
	elapsed = -3.0
	save_failed = false
	show_screen(Screen.RACE)
	sound.begin(player, bot)


func equip(slot: String, id: String) -> void:
	if vehicle.equipped[slot].id != id:
		sound.play("part")
	records.set_value("vaz_21099", slot, id)
	save_failed = records.save(save_path) != OK
	vehicle.configure(records)
	show_screen(Screen.TUNING)


func tuning_row(slot: String, x: int, width: int) -> void:
	var choices := Catalog.options(slot)
	var pitch := float(width) / choices.size()
	for i in range(choices.size()):
		var part: Dictionary = choices[i]
		button(part.name, Rect2(x + pitch * i, 598, pitch - 6, 78), equip.bind(slot, part.id),
			vehicle.equipped[slot].id == part.id, 20)


const COLORS := ["Родной голубой", "Красный", "Белый"]


func set_paint(index: int) -> void:
	records.set_value("vaz_21099", "paint", index)
	save_failed = records.save(save_path) != OK
	vehicle.configure(records)
	show_screen(Screen.PAINT)


func set_height(value: float, slot: String) -> void:
	vehicle.heights[slot] = int(value)
	vehicle.stance()
	records.set_value("vaz_21099", slot + "_mm", int(value))
	save_failed = records.save(save_path) != OK
	queue_redraw()


func reset_height() -> void:
	for slot in ["front", "rear"]:
		set_height(0, slot)
	show_screen(Screen.SUSPENSION)


func height_slider(slot: String, x: int) -> void:
	var slider := HSlider.new()
	slider.name = slot + "_slider"
	slider.min_value = -50
	slider.max_value = 25
	slider.step = 5
	slider.value = vehicle.heights[slot]
	slider.position = Vector2(x, 596)
	slider.size = Vector2(225, 42)
	slider.scale = Vector2(2, 2)
	slider.add_theme_stylebox_override("grabber_area", panel(GOLD))
	slider.add_theme_stylebox_override("grabber_area_highlight", panel(ICE))
	slider.value_changed.connect(set_height.bind(slot))
	add_child(slider)


func tuning_tabs(back: Callable) -> void:
	button("Назад", Rect2(30, 78, 185, 74), back)
	button("Обвес", Rect2(280, 78, 300, 74), show_screen.bind(Screen.TUNING), screen == Screen.TUNING)
	button("Покраска", Rect2(600, 78, 300, 74), show_screen.bind(Screen.PAINT), screen == Screen.PAINT)
	button("Подвеска", Rect2(920, 78, 300, 74), show_screen.bind(Screen.SUSPENSION), screen == Screen.SUSPENSION)


func tuning_labels() -> void:
	draw_rect(Rect2(0, 526, 1280, 194), INK)
	match screen:
		Screen.TUNING:
			caption("Задний бампер", 230, 574, 27)
			caption("Накладка на порог", 640, 574, 27)
			caption("Передний бампер", 1050, 574, 27)
		Screen.SUSPENSION:
			caption("Высота сзади   %+d мм" % vehicle.heights.rear, 263, 582, 29)
			caption("Высота спереди   %+d мм" % vehicle.heights.front, 1017, 582, 29)
	if save_failed:
		caption("Не удалось сохранить выбор", 640, 709, 22, Color.CORAL)


func update_vehicle() -> void:
	rival.visible = screen == Screen.RACE
	vehicle.visible = screen in [Screen.GARAGE_VIEW, Screen.TUNING, Screen.PAINT, Screen.SUSPENSION, Screen.RACE]
	if screen == Screen.RACE:
		var gap := bot.meters - player.meters
		var nose := View.nose(gap)
		vehicle.scale = Vector2.ONE * 0.236
		var front := 2036 if vehicle.equipped.front.id != "none" else 1970
		vehicle.position = Vector2(nose - front * vehicle.scale.x, 235)
		rival.position = Vector2(nose + gap * View.UNIT - 2036 * rival.scale.x, 108)
		rival.roll(bot.meters, bot.spin_meters)
		vehicle.roll(player.meters, player.spin_meters)
	else:
		vehicle.position = Vector2(179, 176)
		vehicle.scale = Vector2.ONE * 0.45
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
	draw_texture(GARAGE, Vector2.ZERO)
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
	if screen == Screen.RACE or screen == Screen.RESULT:
		sound.stop(next == Screen.RESULT)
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
		Screen.SETTINGS:
			volume_menu()
			button("Назад", Rect2(490, 547, 300, 78), garage)
		Screen.GARAGE_VIEW:
			button("Настройки", Rect2(35, 40, 230, 72), show_screen.bind(Screen.SETTINGS))
			button("Тюнинг", Rect2(300, 573, 320, 90), show_screen.bind(Screen.TUNING))
			button("На трассу  ›", Rect2(660, 573, 320, 90), select, true)
		Screen.TUNING:
			tuning_tabs(garage)
			tuning_row("front", 840, 426)
			tuning_row("skirt", 469, 348)
			tuning_row("rear", 20, 426)
		Screen.PAINT:
			tuning_tabs(garage)
			for i in range(COLORS.size()):
				button(COLORS[i], Rect2(80 + 380 * i, 575, 360, 88), set_paint.bind(i), vehicle.paint == i)
		Screen.SUSPENSION:
			tuning_tabs(garage)
			height_slider("rear", 38)
			height_slider("front", 792)
			button("Сбросить", Rect2(530, 578, 220, 84), reset_height)
		Screen.SELECT:
			for i in range(3):
				button(label_for(i), Rect2(365, 188 + i * 95, 550, 76), choose.bind(i), selected == i)
			button("Назад", Rect2(365, 502, 240, 82), garage)
			button("Старт", Rect2(625, 502, 290, 82), start, true)
		Screen.RACE:
			button("В гараж", Rect2(32, 18, 168, 55), garage, false, 23)
		Screen.RESULT:
			button("Повторить", Rect2(170, 506, 272, 86), start, true)
			button("Сменить дистанцию", Rect2(460, 506, 360, 86), select)
			button("В гараж", Rect2(838, 506, 272, 86), garage)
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
	if screen != Screen.RACE:
		return
	queue_redraw()
	var gas := not pedals.is_empty()
	if elapsed < 0:
		player.rev(dt, gas)
		bot.rev(dt, elapsed > -0.8)
		elapsed = minf(0, elapsed + dt)
		if elapsed > -0.000001:
			elapsed = 0
		sound.update(dt, elapsed)
		return
	if bot.road_rpm(bot.gear) >= 5550:
		bot.shift(1)
	var unfinished := player.finish < 0
	player.advance(dt, elapsed, distance, gas)
	bot.advance(dt, elapsed, distance, elapsed >= 0.22)
	elapsed += dt
	sound.update(dt, elapsed)
	if unfinished and player.finish >= 0:
		sound.play("finish")
	update_vehicle()
	if unfinished and player.finish >= 0 and player.finish < best():
		records.set_value("times", str(selected), player.finish)
		save_failed = records.save(save_path) != OK
	if player.finish >= 0 and bot.finish >= 0:
		show_screen(Screen.RESULT)


func panel(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	return style


func caption(value: String, x: float, y: float, size: int, color := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(x - width / 2, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw() -> void:
	if screen == Screen.SETTINGS:
		volume_labels()
		return
	if screen in [Screen.GARAGE_VIEW, Screen.TUNING, Screen.PAINT, Screen.SUSPENSION, Screen.SELECT]:
		draw_texture(GARAGE, Vector2.ZERO)
		if screen == Screen.SELECT:
			draw_style_box(panel(INK), Rect2(300, 70, 680, 572))
			caption("Выберите дистанцию", 640, 146, 40)
		elif screen != Screen.GARAGE_VIEW:
			tuning_labels()
		else:
			caption("ВАЗ-21099", 640, 156, 56)
		return
	View.track(self)
	if screen == Screen.RESULT:
		results()
	else:
		View.dashboard(self)


func results() -> void:
	draw_style_box(panel(INK), Rect2(120, 55, 1040, 600))
	var title := "Вы победили" if player.finish < bot.finish else "Победил соперник"
	caption("Ничья" if player.finish == bot.finish else title, 640, 142, 50, GOLD)
	caption(label_for(selected), 640, 201, 31)
	caption("Вы", 415, 271, 28, ICE)
	caption("Соперник", 865, 271, 28, Color.CORAL)
	caption("%.3f с" % player.finish, 415, 333, 46)
	caption("%.3f с" % bot.finish, 865, 333, 46)
	caption("Ваша скорость на финише   %.1f км/ч" % (player.speed * 3.6), 640, 399, 28)
	caption("Личный рекорд   %.3f с" % best(), 640, 455, 30, ICE)
	if save_failed:
		caption("Не удалось сохранить рекорд", 640, 634, 22, Color.CORAL)
