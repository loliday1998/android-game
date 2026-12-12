extends Button

const DARK_CARD := Color("17181b")
const AMBER := Color("ffb034")
var preview: Texture2D
var status := ""
var kind: String
var active: bool
var tint: Color
var face := FontVariation.new()


func _ready() -> void:
	face.base_font = ThemeDB.fallback_font
	face.variation_embolden = 0.6
	focus_mode = FOCUS_NONE
	# Keep native Button input and accessibility, draw our own face.
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		add_theme_color_override(key, Color.TRANSPARENT)


func plate(rect: Rect2, top: Color, bottom: Color, border: Color, lit: bool) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(10)
	box.bg_color = bottom
	box.border_color = border
	box.set_border_width_all(2)
	if lit:
		box.shadow_color = Color(1,0.44,0,0.6)
		box.shadow_size = 10
	draw_style_box(box, rect)
	for i in range(3, int(rect.size.y)-3):
		var pad := 3 + maxf(0, 9 - minf(i,rect.size.y-i)) * 0.65
		var p := rect.position + Vector2(pad, i)
		draw_line(p, p+Vector2(rect.size.x-2*pad,0), top.lerp(bottom, i/rect.size.y), 1)


func _draw() -> void:
	var hot := active or button_pressed
	var c := AMBER if hot else Color("f2efeb")
	if disabled: c = Color("747478")
	var font_size := 25
	if kind == "choice" and size.x < 220: font_size = 21
	var label := text
	var y := size.y/2 + 9
	var x := 0.0
	match kind:
		"model", "rim":
			plate(Rect2(Vector2.ZERO,size),Color("303137"),DARK_CARD,AMBER if hot else Color("48484c"),hot)
			if kind == "rim":
				draw_texture_rect(preview,Rect2(size.x/2-39,6,78,78),false)
				font_size = 19
				y = 106
			else:
				draw_string(face,Vector2(0,83),status,HORIZONTAL_ALIGNMENT_CENTER,size.x,21,c)
				y = 46
		"pin":
			var p := Vector2(112,32)
			draw_line(p,p+Vector2(0,64),AMBER,3)
			draw_circle(p+Vector2(0,66),9,AMBER)
			draw_circle(p+Vector2(0,66),4,DARK_CARD)
			plate(Rect2(0,0,224,64),Color("292a30"),DARK_CARD,AMBER,true)
			p.x = 34
			if status == "flag":
				draw_line(p+Vector2(-12,17),p+Vector2(-12,-15),AMBER,3)
				for i in 12:
					if (i%4 + floori(i/4.0))%2 == 0:
						draw_rect(Rect2(p+Vector2(-11+i%4*7,-15+floori(i/4.0)*7),Vector2(7,7)),AMBER)
			elif status == "home":
				draw_polyline([p+Vector2(-15,14),p+Vector2(-15,-6),p+Vector2(0,-15),p+Vector2(15,-6),p+Vector2(15,14)],AMBER,3,true)
				for i in 3:
					draw_line(p+Vector2(-9,1+i*6),p+Vector2(9,1+i*6),AMBER,3)
			else:
				draw_arc(p+Vector2(-8,-7),9,0,TAU,32,AMBER,4,true)
				draw_line(p,p+Vector2(15,15),AMBER,5,true)
				draw_line(p+Vector2(9,10),p+Vector2(14,5),AMBER,4,true)
			y = 40
			x = 22
			font_size = 23
		"tyre":
			plate(Rect2(Vector2.ZERO,size),Color("2c2d30"),DARK_CARD,AMBER if hot else Color("48484c"),hot)
			var dims := preview.get_size() * (105.0 / preview.get_height())
			draw_texture_rect(preview,Rect2(Vector2(81,60)-dims/2,dims),false)
			draw_string(face,Vector2(157,52),text,HORIZONTAL_ALIGNMENT_LEFT,270,28,Color.WHITE)
			draw_string(face,Vector2(157,88),status,HORIZONTAL_ALIGNMENT_LEFT,270,21,c)
			return
		"nav":
			plate(Rect2(Vector2.ZERO,size),Color("343539"),DARK_CARD,AMBER if hot else Color("5a595b"),false)
			x = 23
			var p := Vector2(51,41)
			if text=="Тюнинг":
				for i in range(3):
					var a := p + Vector2(-16,i*12-12)
					draw_line(a,a+Vector2(32,0),AMBER,3,true)
					draw_circle(a+Vector2(9 if i!=1 else 24,0),5,AMBER)
			else:
				draw_polyline([p+Vector2(-24,7),p+Vector2(-22,-1),p+Vector2(-15,-3),p+Vector2(-6,-12),p+Vector2(7,-12),p+Vector2(15,-3),p+Vector2(24,1),p+Vector2(24,7),p+Vector2(-24,7)],AMBER,3,true)
				for i in [-14,14]: draw_circle(p+Vector2(i,8),5,AMBER)
		"arrow":
			plate(Rect2(Vector2.ZERO,size),Color("303743"),DARK_CARD,AMBER if hot else Color("5a646e"),hot)
			var center := size*0.5
			var step := 1 if text=="‹" else -1
			draw_polyline([center+Vector2(9*step,-19),center-Vector2(10*step,0),center+Vector2(9*step,19)],AMBER,6,true)
			return
		"action":
			font_size = 24
			if disabled:
				plate(Rect2(Vector2.ZERO,size),Color("323439"),DARK_CARD,Color("54575b"),false)
			else:
				plate(Rect2(Vector2.ZERO,size),Color("ffbc45"),Color("e98308"),Color("ffcc67"),button_pressed)
				c = Color("171410")
		"swatch":
			var r := Rect2(7, 5, size.x-14, 58)
			plate(r, tint.lightened(0.3), tint.darkened(0.4), AMBER if hot else Color("989693"), hot)
			draw_colored_polygon([Vector2(12,36), Vector2(20,11), Vector2(size.x-32,11)], Color(1,1,1,0.26))
			y = 94
			font_size = 21
		"go", "tab":
			if kind == "go" or hot:
				plate(Rect2(Vector2.ZERO,size), Color("ffbd43"), Color("e57d06"), Color("ffcd69"), hot)
				c = Color("19150f")
			else:
				plate(Rect2(Vector2.ZERO,size), Color("37363a"), Color("18181b"), Color("555458"), false)
			font_size = 30 if kind == "go" else 23
		"choice", "reset":
			plate(Rect2(Vector2.ZERO,size), Color("493420") if hot else Color("323135"), Color("171619"), AMBER if hot or kind=="reset" else Color("56555a"), hot)
			if hot and size.x > 320 and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x < size.x * 0.65:
				var p := size * Vector2(0.88,0.5)
				draw_polyline([p+Vector2(-11,0),p+Vector2(-3,8),p+Vector2(12,-10)],AMBER,4,true)
			if kind == "reset":
				c = AMBER
		"back":
			draw_polyline([Vector2(55,16),Vector2(39,31),Vector2(55,46)], AMBER,6,true)
			return
		"menu":
			x = 30
			var p := Vector2(size.x*0.5-92,size.y/2)
			if text=="Обвес":
				draw_polyline([p+Vector2(-23,-8),p+Vector2(-17,9),p+Vector2(17,9),p+Vector2(23,-8),p+Vector2(12,-5),p+Vector2(-12,-5),p+Vector2(-23,-8)],AMBER,3,true)
				draw_line(p+Vector2(-11,4),p+Vector2(11,4),AMBER,3)
			elif text=="Посадка":
				for i in range(4):
					var a := p+Vector2(-13,i*8-15)
					draw_line(a,a+Vector2(26,6),AMBER,4,true)
					if i<3: draw_line(a+Vector2(26,6),a+Vector2(0,8),Color("ba7628"),3,true)
			else:
				draw_rect(Rect2(p+Vector2(-12,-17),Vector2(17,11)), AMBER)
				draw_line(p+Vector2(-16,-1),p+Vector2(10,-1),AMBER,9)
				draw_line(p+Vector2(-6,-1),p+Vector2(-14,17),AMBER,7,true)
				for i in range(3): draw_circle(p+Vector2(18,i*7-8),2,AMBER)
		"settings":
			font_size = 20
			c = AMBER
	draw_string(face, Vector2(x,y),label,HORIZONTAL_ALIGNMENT_CENTER,size.x,font_size,c)
