extends RefCounted

const SKY = preload("res://assets/race/sky.png")
const WALL = preload("res://assets/race/barrier.png")
const ROAD = preload("res://assets/race/asphalt.png")
const SIGNAL = preload("res://assets/lights.png")
const PANEL = preload("res://assets/race/panel.png")
const TACH = preload("res://assets/race/tach.png")
const SPEED = preload("res://assets/race/speed.png")
const BUTTON = preload("res://assets/race/shift.png")
const PEDAL = preload("res://assets/race/pedal.png")
const UP := Rect2(48, 466, 180, 110)
const DOWN := Rect2(48, 578, 180, 110)
const GAS := Rect2(1022, 454, 210, 234)
const AMBER := Color("#ffb045")
const UNIT := 76.0


static func nose(gap: float) -> float:
	return 765.0 - clampf(gap * UNIT / 2.0, -422, 202)


static func progress(meters: float, length: float) -> String:
	var total := roundi(length)
	var current := total if meters >= length else mini(floori(meters), total - 1)
	return "%d / %d м" % [current, total]


# Mirror alternate tiles so the edges coincide during scrolling.
static func strip(canvas: CanvasItem, tex: Texture2D, y: int, width: int, height: int, scroll: float) -> void:
	var x := -fposmod(scroll, width * 2)
	while x < 1280:
		canvas.draw_texture_rect(tex, Rect2(x, y, width, height), false)
		canvas.draw_texture_rect(tex, Rect2(x + width, y, -width, height), false)
		x += 2 * width


static func track(g) -> void:
	var solo: bool = g.story.mode==g.Story.Mode.SOLO
	var gap: float = 0.0 if solo else g.bot.meters - g.player.meters
	var camera: float = g.player.meters * UNIT + 765 - nose(gap)
	strip(g, SKY, 0, 1280, 167, camera * 0.035)
	strip(g, ROAD, 190, 1280, 267, camera)
	var wall_x := -fposmod(camera * 0.48, 600)
	for i in range(4):
		g.draw_texture(WALL, Vector2(wall_x + i * 600, 150))
	for y in [265, 270, 411]:
		g.draw_rect(Rect2(0, y, 1280, 3), Color(0.92, 0.91, 0.88, 0.65))
	var start := 765.0 - camera
	var end: float = start + g.distance * UNIT
	g.draw_rect(Rect2(start, 198, 9, 215), Color("#e0dcd2"))
	if end < 1280:
		for i in range(18):
			for j in range(2):
				g.draw_rect(Rect2(end + j*12, 198 + i*12, 12, 12), Color.WHITE if (i+j)%2 else Color.BLACK)
		g.caption("ФИНИШ", end + 12, 139, 23, AMBER)
	if start > -244:
		var pole := Vector2(start + 117, 84)
		g.draw_texture_rect(SIGNAL, Rect2(pole, Vector2(70, 188)), false)
		for i in range(3):
			var active := 0 if g.elapsed < -1 else (1 if g.elapsed < 0 else 2)
			var color: Color = [Color.RED, AMBER, Color.GREEN][i] if i == active else Color("#211e21")
			var lamp := pole + Vector2(35, 29 + 47*i)
			g.draw_circle(lamp, 18, color, true, -1, true)
			if i == active:
				g.draw_circle(lamp, 26, Color(color, 0.19), true, -1, true)
				g.draw_circle(lamp + Vector2(-4,-5), 6, Color(1,1,1,0.5))
	if g.screen == g.Screen.RESULT: return
	g.draw_colored_polygon(PackedVector2Array([Vector2(490,0), Vector2(790,0),
		Vector2(758,80), Vector2(522,80)]), Color("#0d1421ed"))
	for side in [-1,1]:
		g.draw_polyline(PackedVector2Array([Vector2(640+side*125,61),
			Vector2(640+side*142,21), Vector2(640+side*218,21)]), AMBER, 2, true)
	g.caption(g.NAMES[g.selected].to_upper(), 640, 32, 27)
	g.caption(progress(g.player.meters, g.distance), 640, 66, 26, AMBER)
	var info := "Тренировка" if solo else "Отрыв  %+.1f м" % -gap
	if g.elapsed < 0:
		info = "До старта  %d" % ceili(-g.elapsed)
	elif g.elapsed < 0.6:
		info = "СТАРТ"
	elif g.player.finish >= 0:
		info = "Ждём соперника"
	elif g.bot.finish >= 0:
		info = "Соперник финишировал"
	g.draw_style_box(g.panel(Color("#121721e5")), Rect2(960, 18, 296, 52))
	if g.player.motor.setup.target > 0:
		g.draw_style_box(g.panel(Color("12161dec")),Rect2(216,18,181,54))
		g.caption("%.2f бар" % g.player.motor.boost,306,54,24,AMBER)
	if g.player.motor.warning:
		g.draw_style_box(g.panel(Color("15171fee")),Rect2(450,88,380,42))
		g.caption(g.player.motor.warning,640,117,21,Color.CORAL)
	g.caption(info, 1108, 52, 21, AMBER)


static func needle(g, center: Vector2, value: float) -> void:
	g.draw_texture(TACH if center.x < 640 else SPEED, center - Vector2(150,150))
	if center.x < 640:
		var r = g.player
		if r.gear < 5 and not r.zones.is_empty():
			var best: float = r.zones[r.gear-1]
			var a := deg_to_rad(145+best/32)
			g.draw_arc(center,117,a-0.16,minf(a+0.07,deg_to_rad(145+r.engine.limit/32)),24,Color("53eb98"),10,true)
		var cut := Vector2.from_angle(deg_to_rad(145+r.engine.limit/32))
		g.draw_line(center+cut*108,center+cut*131,Color("ff4141"),4,true)
	var angle := deg_to_rad(145 + clampf(value,0,1)*250)
	var tip := Vector2.from_angle(angle)*124
	for w in [13,8]:
		g.draw_line(center, center + tip, Color(1,0.44,0.06,0.09), w, true)
	var base := tip.orthogonal().normalized()*4
	g.draw_colored_polygon(PackedVector2Array([center+base,center+tip,center-base]), AMBER)
	g.draw_line(center, center + tip, Color("#ffe39c"), 1.5, true)
	g.draw_circle(center, 20, Color("#0c0b0b"), true, -1, true)
	g.draw_circle(center, 17, Color("#29282c"), true, -1, true)
	g.draw_arc(center,17,PI,TAU,32,Color("#666166"),1.5,true)


static func dashboard(g) -> void:
	g.draw_texture(PANEL, Vector2(0,417))
	g.caption("ОЖ %.0f °C" % g.player.motor.coolant,640,675,16,AMBER)
	needle(g, Vector2(451,568), g.player.rpm/8000.0)
	needle(g, Vector2(829,568), g.player.speed*3.6/200.0)
	var lit: bool = g.elapsed >= 0 and g.player.finish < 0 and g.player.should_shift()
	var lamp := Vector2(640,482)
	g.draw_circle(lamp, 15, AMBER if lit else Color("#532d12"), true, -1, true)
	if lit:
		for i in range(6):
			g.draw_circle(lamp, 18+i*5, Color(1,0.55,0.02,0.09))
		g.draw_circle(lamp, 9, Color("#ffef98"))
	# Seven-segment gear display, clockwise from the top, then the middle bar.
	var pts := [Vector2(-16,-32),Vector2(16,-32),Vector2(16,0),Vector2(16,32),
		Vector2(-16,32),Vector2(-16,0),Vector2(-16,-32),Vector2(-16,0),Vector2(16,0)]
	var digit: String = ["","12","01643","01623","5612","05623"][g.player.gear]
	g.draw_set_transform(Vector2(640,583))
	for i in range(7):
		var j := i if i < 6 else 7
		var d: Vector2 = (pts[j+1]-pts[j]).normalized()
		var on := digit.contains(str(i))
		if on:
			g.draw_line(pts[j],pts[j+1],Color(1,0.48,0.03,0.16),14,true)
		g.draw_line(pts[j]+d*2,pts[j+1]-d*2,AMBER if on else Color("#261c14"),7,true)
	g.draw_set_transform(Vector2.ZERO)
	for area in [UP, DOWN]:
		var pressed: bool = g.player.shift_delay > 0 and (area == UP) == g.last_up
		var center: Vector2 = area.get_center() + Vector2(0, 4 if pressed else 0)
		g.draw_texture(BUTTON, center - BUTTON.get_size()/2, Color("#cccccc") if pressed else Color.WHITE)
		g.draw_line(center+Vector2(-29,-4),center+Vector2(29,-4),AMBER,10,true)
		if area == UP:
			g.draw_line(center+Vector2(0,-33),center+Vector2(0,25),AMBER,10,true)
	var gas: bool = not g.pedals.is_empty()
	g.draw_texture_rect(PEDAL, GAS.grow(-6 if gas else 0), false, Color("#ffd199") if gas else Color.WHITE)
