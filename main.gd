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

var racing := false
var navigation := Button.new()


func _ready() -> void:
	add_child(navigation)
	navigation.pressed.connect(switch_screen)
	navigation.add_theme_font_size_override("font_size", 32)
	navigation.add_theme_color_override("font_color", INK)
	for state in ["normal", "hover", "pressed"]:
		var style := panel(GOLD if state == "normal" else ICE)
		navigation.add_theme_stylebox_override(state, style)
		if state != "normal":
			navigation.add_theme_color_override("font_" + state + "_color", INK)
	refresh()


func panel(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	return style


func switch_screen() -> void:
	racing = not racing
	refresh()


func refresh() -> void:
	navigation.text = "В гараж" if racing else "На трассу  ›"
	navigation.position = Vector2(32, 24) if racing else Vector2(480, 573)
	navigation.size = Vector2(200, 66) if racing else Vector2(320, 90)
	queue_redraw()


func caption(value: String, x: float, y: float, size: int, color := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(x - width / 2, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func car(texture: Texture2D, origin: Vector2, factor: float) -> void:
	draw_set_transform(origin + Vector2(450, 287) * factor, 0, Vector2(446, 18) * factor)
	draw_circle(Vector2.ZERO, 1, Color(0, 0, 0, 0.62))
	draw_set_transform(origin, 0, Vector2.ONE * factor)
	draw_texture_rect(texture, Rect2(0, 0, 900, 300), false)
	for axle in [177, 723]:
		draw_texture_rect(WHEEL, Rect2(axle - 64, 162, 128, 128), false)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if not racing:
		draw_texture(GARAGE, Vector2.ZERO)
		caption("ВАЗ-21099", 640, 156, 56)
		car(BODY, Vector2(190, 205), 1.0)
		return

	draw_texture(TRACK, Vector2.ZERO)
	draw_texture(LIGHTS, Vector2(752, 67))
	car(RIVAL, Vector2(226, 222), 0.46)
	car(BODY, Vector2(226, 370), 0.46)
	instruments()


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
	draw_line(center, center + Vector2(-85, -28), GOLD, 5, true)
	draw_circle(center, 9, GOLD)
	caption("×1000 об/мин", 160, 706, 18, ICE)
	caption("0", 389, 646, 82)
	caption("км/ч", 389, 683, 25, ICE)
	caption("1", 567, 646, 82)
	caption("передача", 567, 683, 25, ICE)
	for i in range(2):
		draw_style_box(panel(Color("#283c53")), Rect2(680 + i * 143, 561, 124, 124))
		caption(["−", "+"][i], 742 + i * 143, 645, 66)
	draw_style_box(panel(GOLD), Rect2(1030, 548, 210, 150))
	for y in [570, 582, 594]:
		draw_rect(Rect2(1060, y, 150, 5), INK)
	caption("ГАЗ", 1135, 666, 42, INK)
