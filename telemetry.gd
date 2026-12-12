extends RefCounted

var rows := []
var shifts := []
var changes := []
var waiting := false
var previous_rpm := 0.0
var previous_meters := 0.0
const SERIES := ["Обороты · об/мин","Передача","Наддув · бар","Л / П · м/с","Сцепление · об/мин"]
const COLORS := [Color("ffb446"),Color("eaefff"),Color("ce9dff"),Color("54daec"),Color("ff836d")]


func clear() -> void:
	rows.clear()
	shifts.clear()
	changes.clear()
	waiting = false


func record(r, time: float) -> void:
	var changed: bool = not rows.is_empty() and rows.back()[2]!=r.gear
	if changed:
		shifts.append(time)
		changes.append([rows.back()[2],r.gear,previous_rpm,0.0,previous_meters])
		waiting = true
	if waiting and r.shift_delay<=0:
		changes.back()[3] = r.rpm
		waiting = false
	previous_rpm = r.rpm
	previous_meters = r.meters
	if not changed and not rows.is_empty() and time-rows.back()[0]<0.048 and r.finish<0: return
	rows.append([time,r.rpm,r.gear,r.motor.boost,r.side_slip.x,r.clutch_slip,r.side_slip.y,r.contact_n])


func draw(g) -> void:
	g.draw_rect(Rect2(0,0,1280,720),Color("101218"))
	g.caption("Телеметрия   /   "+g.NAMES[g.selected],635,54,30,g.GOLD)
	g.caption("%.3f с   ·   %.1f км/ч" % [g.player.finish,g.player.speed*3.6],1087,54,24)
	if rows.is_empty(): return
	var total: float = rows.back()[0]
	for i in SERIES.size():
		var y := 96+i*112
		var peak := 0.0
		for row in rows: peak = maxf(peak,row[i+1])
		g.draw_style_box(g.panel(Color("1d212a")),Rect2(22,y,1236,105))
		g.caption(SERIES[i],161,y+40,20,COLORS[i])
		if i==3:
			var right := 0.0
			for row in rows: right = maxf(right,row[6])
			g.caption("%.2f  /  %.2f" % [peak,right],161,y+76,21)
			peak = maxf(peak,right)
			var other := PackedVector2Array()
			for row in rows:
				other.append(Vector2(312+920*row[0]/total,y+92-78*row[6]/maxf(0.01,peak)))
			if other.size()>1: g.draw_polyline(other,Color.WHITE,4,true)
		else: g.caption(("Пик  %.2f" if i in [2,3] else "Пик  %d") % peak,161,y+76,21)
		var line := PackedVector2Array()
		for row in rows:
			line.append(Vector2(312+920*row[0]/total,y+92-78*row[i+1]/maxf(0.01,peak)))
		for t in shifts:
			var x: float = 312+920*t/total
			g.draw_line(Vector2(x,y),Vector2(x,y+105),Color("967045"),2)
		if line.size()>1: g.draw_polyline(line,COLORS[i],2.5,true)
	g.caption("Линии — переключения",160,696,18,g.GOLD)
	for i in 9: g.caption("%.1f с" % (total*i/8),312+115*i,696,18)
