extends Control

const GARAGE := "res://main.tscn"
const ART := "res://assets/splash.jpg"
const AMBER := Color("ffad30")
var artwork: Texture2D
var progress := 0.0
var failed := false


func _ready() -> void:
	get_window().title = "Точка зацепа"
	if ResourceLoader.exists(ART):
		artwork = load(ART)
	set_process(false)
	failed = ResourceLoader.load_threaded_request(GARAGE) != OK
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	set_process(not failed)


func _process(_delta: float) -> void:
	var values := []
	var status := ResourceLoader.load_threaded_get_status(GARAGE, values)
	if not values.is_empty():
		progress = clampf(values[0], 0, 1)
	if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		set_process(false)
		failed = status != ResourceLoader.THREAD_LOAD_LOADED
		if not failed:
			failed = get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(GARAGE)) != OK
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_rect(area, Color("060b13"))
	if OS.has_feature("mobile"):
		var safe := get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
		if area.intersects(safe):
			area = area.intersection(safe)
	var source := artwork.get_size() if artwork else Vector2(1280,720)
	var fit := source * minf(area.size.x/source.x,area.size.y/source.y)
	var frame := Rect2(area.get_center()-fit*0.5,fit)
	var font := ThemeDB.fallback_font
	var unit := fit.y/720.0
	if artwork:
		draw_texture_rect(artwork, frame, false)
	else:
		draw_string(font,frame.position+Vector2(0,375*unit),"ТОЧКА ЗАЦЕПА",HORIZONTAL_ALIGNMENT_CENTER,fit.x,roundi(67*unit))
		draw_rect(Rect2(frame.get_center()+Vector2(-172,48)*unit,Vector2(344,4)*unit),AMBER)
	var label := "Не удалось открыть гараж" if failed else "Загрузка…"
	draw_string(font,frame.position+Vector2(0,666*unit),label,HORIZONTAL_ALIGNMENT_CENTER,fit.x,roundi(24*unit))
	var track := Rect2(frame.position+Vector2(fit.x*0.28,683*unit),Vector2(fit.x*0.44,4*unit))
	draw_rect(track,Color("54565b"))
	track.size.x *= progress
	draw_rect(track,AMBER)
