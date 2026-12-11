extends Node2D

const GARAGE = preload("res://assets/garage.png")
const TRACK = preload("res://assets/track.png")
const LIGHTS = preload("res://assets/lights.png")
const BODY = preload("res://assets/body.png")
const RIVAL = preload("res://assets/rival.png")
const WHEEL = preload("res://assets/wheel.png")
const ICE = Color("#84efff")
const GOLD = Color("#ffb644")
const INK = Color("#091322")

const Racer = preload("res://racer.gd")
const LENGTHS := [402.336, 804.672, 1609.344]
const NAMES := ["¼ мили", "½ мили", "1 миля"]
const GAS := Rect2(1030, 548, 210, 150)
const DOWN := Rect2(680, 561, 124, 124)
const UP := Rect2(823, 561, 124, 124)
enum Screen { GARAGE_VIEW, SELECT, RACE, RESULT }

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
	show_screen(Screen.GARAGE_VIEW)


func button(title: String, area: Rect2, action: Callable, highlight := false) -> void:
	var node := Button.new()
	node.text = title
	node.position = area.position
	node.size = area.size
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", 29)
	for state in ["normal", "hover", "pressed"]:
		var color := GOLD if highlight else Color("#28415e")
		node.add_theme_stylebox_override(state, panel(ICE if state == "pressed" else color))
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		node.add_theme_color_override(key, INK if highlight or state == "pressed" else Color.WHITE)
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
	bot = Racer.new()
	elapsed = -3.0
	save_failed = false
	show_screen(Screen.RACE)


func show_screen(next: Screen) -> void:
	screen = next
	pedals.clear()
	for child in get_children():
		child.hide()
		child.queue_free()
	var garage := show_screen.bind(Screen.GARAGE_VIEW)
	var select := show_screen.bind(Screen.SELECT)
	match screen:
		Screen.GARAGE_VIEW:
			button("На трассу  ›", Rect2(480, 573, 320, 90), select, true)
		Screen.SELECT:
			for i in range(3):
				button(label_for(i), Rect2(365, 188 + i * 95, 550, 76), choose.bind(i), selected == i)
			button("Назад", Rect2(365, 502, 240, 82), garage)
			button("Старт", Rect2(625, 502, 290, 82), start, true)
		Screen.RACE:
			button("В гараж", Rect2(24, 20, 185, 66), garage)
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
		if UP.has_point(point):
			player.shift(1)
		elif DOWN.has_point(point):
			player.shift(-1)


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
		return
	if bot.shaft_rpm(bot.gear) >= 5550:
		bot.shift(1)
	var unfinished := player.finish < 0
	player.advance(dt, elapsed, distance, gas)
	bot.advance(dt, elapsed, distance, elapsed >= 0.22)
	elapsed += dt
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


func car(texture: Texture2D, origin: Vector2, factor: float, meters := 0.0) -> void:
	draw_set_transform(origin + Vector2(450, 287) * factor, 0, Vector2(446, 18) * factor)
	draw_circle(Vector2.ZERO, 1, Color(0, 0, 0, 0.62))
	draw_set_transform(origin, 0, Vector2.ONE * factor)
	draw_texture_rect(texture, Rect2(0, 0, 900, 300), false)
	for axle in [177, 723]:
		draw_set_transform(origin + Vector2(axle, 226) * factor, meters / Racer.RADIUS, Vector2.ONE * factor)
		draw_texture_rect(WHEEL, Rect2(-64, -64, 128, 128), false)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if screen == Screen.GARAGE_VIEW or screen == Screen.SELECT:
		draw_texture(GARAGE, Vector2.ZERO)
		if screen == Screen.SELECT:
			draw_style_box(panel(INK), Rect2(300, 70, 680, 572))
			caption("Выберите дистанцию", 640, 146, 40)
		else:
			caption("ВАЗ-21099", 640, 156, 56)
			car(BODY, Vector2(190, 205), 1.0)
		return
	draw_texture(TRACK, Vector2.ZERO)
	if screen == Screen.RESULT:
		results()
		return
	road()
	instruments()


func road() -> void:
	# Follow the player, repeating the strip of asphalt before the painted grid.
	var nose := 640.0 - minf(player.meters * 4, 150)
	var start_x := nose - player.meters * 12
	var end_x := start_x + distance * 12
	var offset := fposmod(start_x - 640, 600)
	for i in range(-1, 3):
		draw_texture_rect_region(TRACK, Rect2(offset + 600 * i, 226, 600, 296), Rect2(0, 226, 600, 296))
	for x in [start_x, end_x]:
		draw_texture_rect_region(TRACK, Rect2(x, 226, 32, 296), Rect2(656, 226, 32, 296))
	if end_x < 1280:
		draw_style_box(panel(INK), Rect2(end_x - 72, 152, 144, 48))
		caption("ФИНИШ", end_x, 186, 26, GOLD)
	if start_x > -220:
		var pole := Vector2(start_x + 112, 80)
		draw_texture(LIGHTS, pole)
		draw_circle(pole + Vector2(50, 42), 26, Color.RED if elapsed < -1 else Color("#452332"))
		if elapsed >= -1:
			draw_circle(pole + Vector2(50, 109 if elapsed < 0 else 176), 25, GOLD if elapsed < 0 else Color.GREEN)
	car(RIVAL, Vector2(start_x + bot.meters * 12 - 412, 222), 0.46, bot.meters)
	car(BODY, Vector2(nose - 412, 370), 0.46, player.meters)
	draw_style_box(panel(INK), Rect2(238, 20, 485, 66))
	var progress := "%.3f / %.3f м" % [player.meters, distance]
	caption(progress.replace(".", ","), 480, 64, 29)
	draw_style_box(panel(INK), Rect2(889, 20, 366, 66))
	var message := "%.3f с" % elapsed
	if elapsed < 0:
		message = "До старта   %d" % ceili(-elapsed)
	elif elapsed < 0.7:
		message = "СТАРТ"
	elif player.finish >= 0:
		message = "Ждём соперника"
	elif bot.finish >= 0:
		message = "Соперник на финише"
	caption(message, 1072, 64, 28, GOLD)
	for i in range(2):
		var racer: Racer = [bot, player][i]
		draw_rect(Rect2(24, 106 + i * 14, 1228, 8), INK)
		draw_rect(Rect2(24, 106 + i * 14, 1228 * racer.meters / distance, 8), Color.CORAL if i == 0 else ICE)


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


func instruments() -> void:
	var center := Vector2(160, 673)
	draw_arc(center, 114, PI, TAU, 64, ICE, 8, true)
	draw_arc(center, 114, 1.75 * PI, TAU, 24, Color.CORAL, 8, true)
	for i in range(33):
		var direction := Vector2.from_angle(PI + PI * i / 32.0)
		draw_line(center + direction * 105, center + direction * (92 if i % 4 == 0 else 100), Color.WHITE, 2)
		if i % 4 == 0:
			var point := center + direction * 76
			caption(str(i >> 2), point.x, point.y + 6, 18)
	draw_line(center, center + Vector2.from_angle(PI + PI * player.rpm / 8000) * 90, GOLD, 5, true)
	draw_circle(center, 9, GOLD)
	caption("×1000 об/мин", 160, 706, 18, ICE)
	caption(str(roundi(player.speed * 3.6)), 389, 646, 82)
	caption("км/ч", 389, 683, 25, ICE)
	caption(str(player.gear), 567, 646, 82)
	caption("передача", 567, 683, 25, ICE)
	var shift_now := player.gear < 5 and player.shaft_rpm(player.gear) >= 5900
	for i in range(2):
		var lit := shift_now and i == 1
		draw_style_box(panel(Color("#147d56") if lit else Color("#283c53")), DOWN if i == 0 else UP)
		caption(["−", "+"][i], 742 + i * 143, 645, 66)
	draw_style_box(panel(GOLD if pedals.is_empty() else ICE), GAS)
	for y in [570, 582, 594]:
		draw_rect(Rect2(1060, y, 150, 5), INK)
	caption("ГАЗ", 1135, 666, 42, INK)
