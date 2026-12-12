extends "res://tests/garage.gd"

const C = preload("res://vinyl/catalog.gd")
var editor
var car_id := "vaz_21099"


func open_editor() -> void:
	press("Внешний тюнинг")
	press("Покраска")
	press("Винил")
	editor = game.get_child(-1)


func drag(delta: Vector2) -> void:
	var start := Vector2(448,328)
	var touch := InputEventScreenTouch.new()
	touch.position = start
	touch.pressed = true
	editor._input(touch)
	for i in [0.5,1.0]:
		var move := InputEventScreenDrag.new()
		move.position = start+delta*game.vehicle.scale.x*i
		editor._input(move)
	touch.pressed = false
	editor._input(touch)


func place(id: String, point: Vector2, scale_pct: int, color: String, angle := 0) -> void:
	editor.add_art(id)
	editor.begin()
	editor.current().pos = point
	editor.current().color = Color(color)
	editor.size_slider.value = scale_pct
	editor.angle_slider.value = angle
	editor.commit()
	editor.preview()


func catalog_check() -> void:
	var hashes := {}
	for group in C.GROUPS.size():
		for i in C.COUNTS[group]:
			var id := C.code(group,i)
			var img := C.texture(id).get_image()
			assert(img.get_used_rect().has_area() and img.detect_alpha()!=Image.ALPHA_NONE,id)
			var digest := hash(img.get_data())
			assert(not hashes.has(digest),id)
			hashes[digest] = id
	assert(hashes.size()==100)
	print("100 distinct transparent textures")


func run() -> void:
	catalog_check()
	var cfg := ConfigFile.new()
	cfg.set_value("times","0",17.5)
	cfg.set_value("garage","vaz_2107",true)
	cfg.set_value(car_id,"front","front_sport")
	cfg.save(path)
	reopen()
	open_editor()
	assert(editor.layers.is_empty())
	place("stripe_2",Vector2(1030,492),350,"14233d")
	place("stripe_0",Vector2(1030,492),335,"ff2266")
	editor.change("angle",-24)
	editor.change("size",360)
	editor.commit()
	var stripe = editor.current().duplicate()
	editor.remove(1)
	editor.history(true)
	assert(editor.current()==stripe)
	editor.history(false)
	assert(editor.layers.size()==1)
	editor.history(true)
	await snapshot("vinyl-mask")
	editor.remove(1)
	place("line_1",Vector2(1030,524),390,"f4a012")
	place("race_0",Vector2(755,480),56,"ffffff")
	place("race_2",Vector2(1164,480),66,"ffffff")
	place("plate_3",Vector2(950,480),82,"101725")
	editor.category_page(4,0)
	editor.add_art("digit_7")
	drag(Vector2(-138,0))
	assert(editor.current().pos.is_equal_approx(Vector2(892,480)))
	editor.history(true)
	assert(editor.current().pos==Vector2(1030,480))
	editor.history(false)
	editor.change("size",73)
	editor.commit()
	editor.open_color()
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	tap.position = Vector2(278,1)
	editor.hue = 0.095
	editor.palette_input(tap,editor.SV)
	editor.finish_color(true)
	editor.add_art("",true)
	editor.start_hold(Vector2.RIGHT)
	editor._process(0.34+0.042*84)
	editor.release()
	assert(editor.current().pos.x>1000)
	editor.open_color()
	editor.hex_field.text="#18D8FF"
	editor.hex_field.text_changed.emit(editor.hex_field.text)
	editor.alpha_slider.value = 96
	await snapshot("vinyl-palette")
	editor.finish_color(true)
	assert(editor.layers[-1].color!=editor.layers[-2].color and editor.current().opacity==96)
	var saved = editor.layers.duplicate(true)
	editor.open_color()
	editor.set_color(Color.BLACK)
	editor.finish_color(false)
	assert(saved==editor.layers)
	await snapshot("vinyl-editor")
	editor.apply(true)
	reopen()
	assert(game.vehicle.artwork.layers==saved)
	await snapshot("vinyl-home")
	press("Внешний тюнинг")
	press("Обвес")
	press("Снять","front")
	assert(not game.vehicle.mounts.front.visible and saved==game.vehicle.artwork.layers)
	press("Спортивный","front")
	game.set_height(-50,"front")
	game.set_height(-50,"rear")
	await snapshot("vinyl-low")
	press("Назад")
	press("Назад")
	press("На трассу  ›")
	press("К соперникам")
	press("Заезд")
	assert(game.vehicle.artwork.layers==saved)
	await snapshot("vinyl-track")
	press("В гараж")
	press("›")
	open_editor()
	assert(editor.layers.is_empty())
	place("star_1",Vector2(1050,480),73,"ff1212")
	editor.apply(true)
	reopen()
	assert(game.vehicle.classic and game.vehicle.artwork.layers.size()==1)
	await snapshot("vinyl-seven")
	press("›")
	open_editor()
	assert(editor.layers==saved)
	editor.toggle("flip")
	editor.toggle("visible")
	editor.shift(-1)
	assert(not editor.current().visible and editor.current().flip)
	for i in 100-editor.layers.size(): editor.add_art("shape_3")
	editor.add_art("star_3")
	assert(editor.layers.size()==100 and not editor.message.is_empty())
	editor.remove(50)
	assert(editor.layers.size()==99)
	editor.add_art("race_0")
	assert(editor.layers.size()==100 and editor.current().id=="race_0")
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		# Hiding the source must leave the one-shot composite intact.
		var tex = game.vehicle.vinyl_buffer.get_texture()
		var previous = tex.get_image()
		assert(previous.get_used_rect().has_area())
		game.vehicle.artwork.hide()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		assert(tex.get_image().get_data()==previous.get_data())
		game.vehicle.artwork.show()
	editor.apply(false)
	assert(game.vehicle.artwork.layers==saved)
	press("Винил")
	editor = game.get_child(-1)
	for i in 100-saved.size(): editor.layers.append(C.layer("digit_8"))
	editor.apply(true)
	reopen()
	assert(game.vehicle.artwork.layers.size()==100)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(.4).timeout
	print("VINYL PASS")
	quit()
