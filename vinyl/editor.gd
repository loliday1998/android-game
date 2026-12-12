extends Control

const Catalog = preload("res://vinyl/catalog.gd")
const GOLD := Color("ffae32")
const DARK := Color("101318")
const PANEL := Color("1b2029")
const MUTED := Color("a6b0bd")
const VECTORS := [Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.RIGHT]
const ICONS := ["←","↑","↓","→"]
const PER_PAGE := 4
var game
var layers := []
var selected := -1
var category := 0
var page := 0
var list_page := 0
var collapsed := false
var undo := []
var redo := []
var before := {}
var drag_id := -2
var last_point := Vector2.ZERO
var direction := Vector2.ZERO
var delay := 0.0
var message := ""
var palette := false
var hue := 0.0
var hex_field: LineEdit
var alpha_slider: HSlider
var angle_slider: HSlider
var size_slider: HSlider
var preview_width := 900
var grab_area := Rect2()


func open(owner_game) -> void:
	game = owner_game
	size = Vector2(1280,720)
	z_index = 5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layers = Catalog.read(game.records,game.vehicle.model)
	select(layers.size()-1)


func current() -> Dictionary:
	return layers[selected] if selected>=0 else {}


func snapshot() -> Dictionary:
	return {"layers":layers.duplicate(true),"selected":selected}


func begin() -> void:
	if before.is_empty():
		before = snapshot()


func commit() -> void:
	if not before.is_empty() and before.layers != layers:
		undo.append(before)
		if undo.size()>150: undo.pop_front()
		redo.clear()
	before = {}
	queue_redraw()


func restore(state: Dictionary) -> void:
	layers = state.layers
	select(state.selected)


func history(back: bool) -> void:
	if not before.is_empty(): return
	var src := undo if back else redo
	if src.is_empty(): return
	var dest := redo if back else undo
	dest.append(snapshot())
	restore(src.pop_back())


func select(index: int) -> void:
	selected = index
	list_page = (layers.size()-1-selected)/PER_PAGE if selected>=0 else 0
	message = ""
	refresh()


func add_art(id: String, copy := false) -> void:
	if layers.size()>=Catalog.LIMIT:
		message = "Лимит 100. Удалите слой, чтобы добавить новый."
		queue_redraw()
		return
	begin()
	var item := current().duplicate() if copy else Catalog.layer(id)
	if copy:
		item.pos.x += 24 if item.pos.x < Catalog.CANVAS.x-24 else -24
		item.visible = true
	layers.append(item)
	commit()
	select(layers.size()-1)


func remove(index: int) -> void:
	begin()
	layers.remove_at(index)
	commit()
	select(maxi(-1,selected-int(index<selected or selected==layers.size())))


func shift(step: int) -> void:
	var target := selected+step
	if target<0 or target>=layers.size(): return
	begin()
	layers.insert(target,layers.pop_at(selected))
	commit()
	select(target)


func toggle(key: String) -> void:
	begin()
	current()[key] = not current()[key]
	commit()
	refresh()


func apply(save: bool) -> void:
	if save:
		var cfg := ConfigFile.new()
		cfg.parse(game.records.encode_to_text())
		cfg.set_value(game.vehicle.model,"vinyl",layers.duplicate(true))
		if cfg.save(game.save_path)!=OK:
			message = "Не удалось сохранить винил"
			queue_redraw()
			return
		game.records = cfg
	game.vehicle.configure(game.records)
	game.show_screen(game.Screen.PAINT)


func preview() -> void:
	game.vehicle.set_vinyl(layers)
	queue_redraw()


func move_by(delta: Vector2) -> void:
	current().pos = (current().pos+delta).clamp(Vector2.ZERO,Vector2(Catalog.CANVAS))
	preview()


func start_hold(vec: Vector2) -> void:
	begin()
	direction = vec
	delay = 0.34
	move_by(vec)


func _process(dt: float) -> void:
	if direction == Vector2.ZERO: return
	delay -= dt
	while delay<=0:
		move_by(direction)
		delay += 0.042


func release() -> void:
	direction = Vector2.ZERO
	drag_id = -2
	commit()


func body_point(p: Vector2) -> Vector2:
	return game.vehicle.get_node("Body").to_local(p)


func _input(event: InputEvent) -> void:
	if not visible or palette or selected<0: return
	if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION: return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not event is InputEventMouse: return
	var id: int = event.index if touch else -1
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed and grab_area.has_point(event.position) and drag_id==-2 and before.is_empty():
			drag_id = id
			last_point = body_point(event.position)
			begin()
		elif not event.pressed and id==drag_id:
			release()
		else: return
	elif id==drag_id:
		var point := body_point(event.position)
		move_by(point-last_point)
		last_point = point
	else: return
	get_viewport().set_input_as_handled()


func change(key: String, value: float) -> void:
	begin()
	current()[key] = int(value)
	preview()


func nudge(key: String, step: int) -> void:
	var slider := angle_slider if key=="angle" else size_slider
	slider.value += step
	commit()


func open_color() -> void:
	begin()
	palette = true
	hue = current().color.h
	refresh()


func finish_color(accept: bool) -> void:
	if accept and not parse_hex(hex_field.text):
		message = "Введите цвет в формате #RRGGBB"
		queue_redraw()
		return
	palette = false
	if not accept:
		layers = before.layers
		before = {}
	else:
		commit()
	refresh()


func set_color(color: Color) -> void:
	message = ""
	current().color = color
	if color.s>0: hue = color.h
	hex_field.text = "#"+color.to_html(false).to_upper()
	preview()


func parse_hex(text: String) -> bool:
	if text.length()!=7 or not text.begins_with("#") or not Color.html_is_valid(text):
		return false
	set_color(Color.html(text))
	return true


func button(label: String, r: Rect2, action: Callable, active := false, font := 20) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.position = r.position
	btn.size = r.size
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size",font)
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.set_border_width_all(1)
		style.border_color = GOLD if active or state!="normal" else Color("404752")
		style.bg_color = GOLD if active else (Color("3b414d") if state=="pressed" else Color("252a33"))
		btn.add_theme_stylebox_override(state,style)
		btn.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",DARK if active else Color.WHITE)
	if action.is_valid(): btn.pressed.connect(action)
	add_child(btn)
	return btn


func thumb(btn: Button, id: String, color: Color, rect: Rect2) -> void:
	var icon := TextureRect.new()
	icon.texture = Catalog.texture(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = rect.position
	icon.size = rect.size
	icon.modulate = color
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(icon)


func slider(key: String, x: int, y: int, w: int, lo: int, hi: int) -> HSlider:
	var bar := HSlider.new()
	bar.position = Vector2(x,y)
	bar.size = Vector2(w,50)
	bar.min_value = lo
	bar.max_value = hi
	bar.step = 1
	bar.value = current()[key]
	bar.scrollable = false
	bar.focus_mode = Control.FOCUS_NONE
	bar.add_theme_icon_override("grabber",preload("res://vinyl/knob.svg"))
	bar.add_theme_icon_override("grabber_highlight",preload("res://vinyl/knob.svg"))
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("grabber_area",fill)
	bar.add_theme_stylebox_override("grabber_area_highlight",fill)
	bar.value_changed.connect(func(value): change(key,value))
	if key!="opacity":
		bar.drag_ended.connect(func(_changed): commit())
	add_child(bar)
	return bar


func refresh() -> void:
	for child in get_children():
		child.hide()
		child.queue_free()
	preview_width = 1280 if collapsed else 900
	grab_area = Rect2(0,66,preview_width,368)
	var scale_factor := 0.48 if collapsed else 0.418
	game.vehicle.scale = Vector2.ONE*scale_factor
	game.vehicle.position = Vector2(preview_width*0.5,422)-Vector2(1024,723)*scale_factor
	if palette:
		color_controls()
	else:
		button("Отменить",Rect2(355,9,142,48),history.bind(true))
		button("Повторить",Rect2(505,9,150,48),history.bind(false))
		button("Отмена",Rect2(942,9,139,48),apply.bind(false))
		button("Сохранить",Rect2(1090,9,174,48),apply.bind(true),true)
		button("Слои: %d / 100  %s" % [layers.size(),"‹" if collapsed else "›"],Rect2(683,9,235,48),func(): collapsed = not collapsed; refresh())
		if not collapsed: layer_controls()
		if selected>=0: transform_controls()
		catalog_controls()
	preview()


func layer_controls() -> void:
	for j in PER_PAGE:
		var i := layers.size()-1-list_page*PER_PAGE-j
		if i<0: break
		var item: Dictionary = layers[i]
		var y := 79+j*59
		var title := "%02d    %s" % [i+1, "Скрыт" if not item.visible else "#"+item.color.to_html(false).to_upper()]
		var btn := button(title,Rect2(914,y,284,53),select.bind(i),i==selected,18)
		btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		btn.text += "    "
		thumb(btn,item.id,item.color,Rect2(13,7,82,39))
		var trash := button("",Rect2(1205,y,60,53),remove.bind(i))
		trash.icon = preload("res://vinyl/trash.svg")
		trash.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		trash.tooltip_text = "Удалить слой"
	if not layers.is_empty():
		button("‹",Rect2(914,318,90,44),func(): list_page = maxi(0,list_page-1); refresh(),false,30)
		button("›",Rect2(1175,318,90,44),func(): list_page = mini((layers.size()-1)/PER_PAGE,list_page+1); refresh(),false,30)
		button("Выше",Rect2(914,373,171,50),shift.bind(1))
		button("Ниже",Rect2(1094,373,171,50),shift.bind(-1))
		button("Дубликат",Rect2(914,431,171,50),add_art.bind("",true))
		button("Показать" if not current().visible else "Скрыть",Rect2(1094,431,171,50),toggle.bind("visible"))
		button("Отразить",Rect2(914,489,171,50),toggle.bind("flip"),current().flip)
		button("Цвет",Rect2(1094,489,171,50),open_color,true)


func transform_controls() -> void:
	for i in 4:
		var btn := button(ICONS[i],Rect2(15+66*i,466,60,62),Callable(),false,32)
		btn.button_down.connect(start_hold.bind(VECTORS[i]))
		btn.button_up.connect(release)
	for j in 2:
		var x := 290+j*302
		var key := "angle" if j==0 else "size"
		button("−",Rect2(x,479,54,51),nudge.bind(key,-1),false,29)
		button("+",Rect2(x+238,479,54,51),nudge.bind(key,1),false,29)
	angle_slider = slider("angle",350,480,172,-180,180)
	size_slider = slider("size",652,480,172,5,600)
	if collapsed: button("Цвет",Rect2(966,462,224,62),func(): collapsed = false; open_color(),true)


func category_page(group: int, offset: int) -> void:
	category = group
	page = offset
	refresh()


func catalog_controls() -> void:
	for i in Catalog.GROUPS.size():
		button(Catalog.GROUPS[i],Rect2(15+179*i,560,174,49),category_page.bind(i,0),i==category)
	var pages := ceili(Catalog.COUNTS[category]/10.0)
	if pages>1:
		button("‹",Rect2(15,622,58,79),category_page.bind(category,1-page),false,34)
		button("›",Rect2(1207,622,58,79),category_page.bind(category,1-page),false,34)
	for i in mini(10,Catalog.COUNTS[category]-page*10):
		var id := Catalog.code(category,page*10+i)
		var btn := button("",Rect2(82+112*i,622,106,79),add_art.bind(id))
		thumb(btn,id,Color.WHITE,Rect2(8,9,90,61))


const SV := Rect2(924,132,278,240)
const HUE := Rect2(1218,132,40,240)
const SAMPLES := ["ffffff","b4bdce","232630","000000","ff2838","ff8a17","ffda37","3fe384","00e5ee","2065fa","9f4bff","ff4083"]


func color_controls() -> void:
	for area in [SV,HUE]:
		var surface := Control.new()
		surface.position = area.position
		surface.size = area.size
		surface.mouse_default_cursor_shape = Control.CURSOR_CROSS
		surface.gui_input.connect(palette_input.bind(area))
		add_child(surface)
	hex_field = LineEdit.new()
	hex_field.position = Vector2(1025,392)
	hex_field.size = Vector2(231,52)
	hex_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	hex_field.add_theme_font_size_override("font_size",24)
	hex_field.max_length = 7
	hex_field.text = "#"+current().color.to_html(false).to_upper()
	hex_field.text_changed.connect(func(value): if value.length()==7: parse_hex(value))
	add_child(hex_field)
	alpha_slider = slider("opacity",922,490,336,0,100)
	for i in SAMPLES.size():
		var swatch := button("",Rect2(18+i*73,479,65,58),set_color.bind(Color(SAMPLES[i])))
		for state in ["normal","hover","pressed"]:
			swatch.get_theme_stylebox(state).bg_color = Color(SAMPLES[i])
	button("Вернуть",Rect2(922,624,158,66),finish_color.bind(false))
	button("Применить",Rect2(1089,624,169,66),finish_color.bind(true),true)


func palette_input(event: InputEvent, area: Rect2) -> void:
	if event is InputEventMouseButton and event.pressed or event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		var p: Vector2 = (event.position/area.size).clamp(Vector2.ZERO,Vector2.ONE)
		var c: Color = current().color
		if area==HUE:
			hue = minf(0.99999,p.y)
			set_color(Color.from_hsv(hue,c.s,c.v))
		else:
			set_color(Color.from_hsv(hue,p.x,1-p.y))


func label(value: String, x: int, y: int, font := 20, tint := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x-200,y),value,HORIZONTAL_ALIGNMENT_CENTER,400,font,tint)


func draw_palette() -> void:
	var c: Color = current().color
	label("ЦВЕТ   /   СЛОЙ %02d" % (selected+1),1090,109,23,GOLD)
	draw_rect(SV,Color.from_hsv(hue,1,1))
	for i in 2:
		var a := SV.position
		var b := SV.end
		var clear := Color(1,1,1,0) if i==0 else Color(0,0,0,0)
		var colors := [Color.WHITE,clear,clear,Color.WHITE] if i==0 else [clear,clear,Color.BLACK,Color.BLACK]
		draw_polygon([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)],colors)
	for j in 240:
		draw_rect(Rect2(1218,132+j,40,1),Color.from_hsv(j/240.0,1,1))
	var mark := SV.position+SV.size*Vector2(c.s,1-c.v)
	draw_circle(mark,10,Color.BLACK,false,4,true)
	draw_circle(mark,9,Color.WHITE,false,2,true)
	draw_rect(Rect2(1215,129+hue*240,46,6),Color.WHITE,false,2)
	draw_rect(Rect2(925,394,86,48),c)
	label("Непрозрачность   %d%%" % current().opacity,1090,481,21)
	label("БЫСТРЫЕ ЦВЕТА",114,463,18,GOLD)
	label("Точный цвет   /   #RRGGBB",1090,582,18,MUTED)
	label("Цвет выбранного слоя",450,642,20,MUTED)


func outline() -> void:
	var item := current()
	var half := Catalog.texture(item.id).get_size()*0.5
	var pose: Transform2D = game.vehicle.get_node("Body").global_transform*Catalog.transform(item)
	# A long stripe can have all four corners outside the booth.
	if half.x*pose.x.length()>grab_area.size.x*0.4 or half.y*pose.y.length()>150:
		draw_circle(pose.origin,8,DARK,false,4,true)
		draw_circle(pose.origin,8,GOLD,false,2,true)
		draw_line(pose.origin-pose.x.normalized()*19,pose.origin+pose.x.normalized()*19,GOLD,2,true)
	for corner in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
		var p: Vector2 = pose*(corner*half)
		var dx: Vector2 = pose.x.normalized()*corner.x
		var dy: Vector2 = pose.y.normalized()*corner.y
		p += (dx+dy)*4
		draw_polyline([p-9*dx,p,p-9*dy],Color("12161e"),5,true)
		draw_polyline([p-9*dx,p,p-9*dy],GOLD,3,true)


func _draw() -> void:
	if selected>=0: outline()
	draw_rect(Rect2(0,0,1280,66),DARK)
	draw_rect(Rect2(0,434,1280,286),DARK)
	draw_line(Vector2(0,434),Vector2(1280,434),GOLD,2)
	draw_rect(Rect2(0,550,1280,170),PANEL)
	if not collapsed: draw_rect(Rect2(900,66,380,484 if not palette else 654),PANEL)
	label("ВИНИЛ",79,43,27,GOLD)
	label(game.Fleet.CARS[game.vehicle.model].title,237,42,22)
	if palette:
		draw_palette()
	elif selected>=0:
		label("Сдвиг  ·  1 пикс.",143,458,17,MUTED)
		label("Угол   %d°" % current().angle,435,466,21)
		label("Размер   %d%%" % current().size,737,466,21)
		if not collapsed:
			label("%d / %d" % [list_page+1,ceili(layers.size()/4.0)],1090,348,19,MUTED)
	else:
		label("Выберите рисунок в каталоге",preview_width/2,498,25)
		if not collapsed: label("Нет слоёв",1090,296,22,MUTED)
	if not message.is_empty():
		draw_rect(Rect2(125,77,650,47),DARK)
		label(message,450,108,21,GOLD)
