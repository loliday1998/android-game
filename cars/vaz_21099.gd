extends Node2D

const Catalog = preload("res://cars/bumpers.gd")
const Racer = preload("res://racer.gd")
const Fleet = preload("res://cars/fleet.gd")
const RIMS := ["Штатные","Серебро · 5","Графит · 6","Бронза · 8","Сетка","Чёрные"]
var model := ""
var classic := false
var rim := 0
var darkness := 0
const BRAKE = preload("res://cars/brake.gdshader")
const PAINT = preload("res://cars/paint.gdshader")
const FINISHES := [Color("5782ba"), Color("bb1421"), Color("eeeeed"), Color("393c42"), Color("acb0b9"), Color("176349")]
@onready var mounts := {"front": $FrontBumper, "rear": $RearBumper, "skirt": $SideSkirt,
	"front_arch": $FrontFlare, "rear_arch": $RearFlare}
var equipped := {}
var heights := {"front": 0, "rear": 0}
var paint := 0


func _ready() -> void:
	for sprite in [$Body, $Fenders]:
		var shader := ShaderMaterial.new()
		shader.shader = PAINT
		shader.set_shader_parameter("fenders", sprite == $Fenders)
		sprite.material = shader


func load_model(car: String) -> void:
	model = car
	classic = car == Fleet.SEVEN
	var dir := "res://assets/cars/" + car + "/"
	var body := "body.png" if classic else "cabin.png"
	var panels := "mask.png" if classic else "cabin_mask.png"
	$Body/Glass.texture = load(dir+"glazing.svg")
	$Body/Reflections.texture = load(dir+"shine.png")
	$RearWheel.position.x = 499 if classic else 465
	$FrontWheel.position.x = 1671 if classic else 1659
	# Split the original texture at draw time. The same cut line is used
	# by the body and the two independent, non-rotating hub sprites.
	var centers := Vector4(479,589,1679,584) if classic else Vector4(466,586,1660,585)
	for brake in [$RearBrake,$FrontBrake]:
		var front: bool = brake == $FrontBrake
		var center := Vector2(centers.z,centers.w) if front else Vector2(centers.x,centers.y)
		brake.texture = load(dir+body)
		brake.region_rect = Rect2(center-Vector2(80,80),Vector2(160,160))
		brake.position = $FrontWheel.position if front else $RearWheel.position
		var mask := ShaderMaterial.new()
		mask.shader = BRAKE
		mask.set_shader_parameter("center",center)
		mask.set_shader_parameter("front",front)
		mask.set_shader_parameter("classic",classic)
		brake.material = mask
	queue_redraw()
	for sprite in [$Body,$Fenders]:
		sprite.material.set_shader_parameter("brake_centers",centers)
		sprite.material.set_shader_parameter("classic",classic)
		sprite.texture = load(dir+body)
		sprite.material.set_shader_parameter("panels",load(dir+panels))
		sprite.material.set_shader_parameter("hubs",Vector2($RearWheel.position.x,$FrontWheel.position.x))


func configure(config: ConfigFile) -> void:
	var car := Fleet.active(config)
	if car != model:
		load_model(car)
	tint(config.get_value(car,"tint",0))
	rim = clampi(config.get_value(car,"rim",0),0,RIMS.size()-1)
	for wheel in [$FrontWheel,$RearWheel]:
		wheel.texture = wheel_texture(rim)
	paint = clampi(int(config.get_value(car, "paint", 0)), 0, 5)
	for sprite in [$Body, $Fenders]:
		sprite.material.set_shader_parameter("paint", paint)
		sprite.material.set_shader_parameter("base", FINISHES[paint])
	for slot in mounts:
		var id := str(config.get_value(car, slot, "none" if slot not in ["front","rear"] else slot + "_stock"))
		var part := Catalog.lookup(slot, id, classic)
		equipped[slot] = part
		var sprite: Sprite2D = mounts[slot]
		sprite.visible = part.png != ""
		sprite.texture = load(part.png) if sprite.visible else null
		sprite.material = null
		if slot=="front": sprite.z_index = 3 if part.get("over_flare",false) else 1
		sprite.flip_h = part.get("flip",false)
		sprite.region_enabled = part.has("crop")
		sprite.region_rect = part.get("crop",Rect2())
		if part.has("mask") or part.has("sheet_mask"):
			var material_for_part := ShaderMaterial.new()
			material_for_part.shader = PAINT
			if part.has("sheet_mask"):
				material_for_part.set_shader_parameter("sheet_mask",part.sheet_mask)
			else:
				material_for_part.set_shader_parameter("panels", load(part.mask))
			material_for_part.set_shader_parameter("paint", paint)
			material_for_part.set_shader_parameter("base", Color("8494aa") if classic and paint==0 else FINISHES[paint])
			material_for_part.set_shader_parameter("reference", part.get("mid",0.41))
			sprite.material = material_for_part
	for slot in heights:
		var mm := int(config.get_value(car, slot + "_mm", 0))
		heights[slot] = clampi(snappedi(mm, 5), -50, 25)
	stance()
	set_vinyl(Vinyl.read(config,car))


func wheel_texture(index: int) -> Texture2D:
	if index == 0:
		return load("res://assets/cars/%s/wheel.png" % (Fleet.SEVEN if classic else Fleet.FIRST))
	return load("res://assets/cars/rims/%d.png" % index)


func tint(value: int) -> void:
	darkness = clampi(value,0,100)
	$Body/Glass.modulate.a = darkness / 100.0


func roll(meters: float, spin_meters := 0.0) -> void:
	$FrontWheel.rotation = fmod((meters + (0.0 if classic else spin_meters)) / Racer.RADIUS, TAU)
	$RearWheel.rotation = fmod((meters + (spin_meters if classic else 0.0)) / Racer.RADIUS, TAU)


func _draw() -> void:
	# Inner wheel well behind the cut-outs, including at full suspension travel.
	for wheel in [$RearWheel,$FrontWheel]:
		draw_circle(wheel.position,98,Color("101013"))
	# Feather the shadow across the ground, independently of body roll.
	for i in range(12):
		draw_set_transform(Vector2(1024, 717), 0, Vector2(1020-i*22, 42-i*2.5))
		draw_circle(Vector2.ZERO, 1, Color(0, 0, 0, 0.105))


func stance() -> void:
	var rear: Vector2 = $RearWheel.position
	var span: float = $FrontWheel.position.x - rear.x
	var pixels: float = span / (Fleet.CARS[model].base * 1000.0)
	# The front arch is 13 px higher in the source art. Level the lips
	# around the fixed wheel centres without tilting the tyre contact line.
	var rake := 13.0 if classic else 0.0
	var angle := asin(((heights.rear - heights.front) * pixels + rake) / span)
	var lift := Vector2(0, -heights.rear * pixels)
	var pose := Transform2D(angle, rear + lift - rear.rotated(angle))
	$Body.transform = pose
	$Fenders.transform = pose
	$Fenders.visible = heights.front < 0 or heights.rear < 0
	for slot in mounts:
		mounts[slot].transform = pose.translated_local(equipped[slot].offset).scaled_local(equipped[slot].get("scale",Vector2.ONE))


const Vinyl = preload("res://vinyl/catalog.gd")
var vinyl_buffer: SubViewport
var artwork: Node2D


# One transparent body-space composite. Mount changes only rebind the texture.
func set_vinyl(layers: Array) -> void:
	if not layers.is_empty() and not vinyl_buffer:
		vinyl_buffer = SubViewport.new()
		vinyl_buffer.size = Vinyl.CANVAS
		vinyl_buffer.transparent_bg = true
		vinyl_buffer.disable_3d = true
		vinyl_buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vinyl_buffer)
		artwork = preload("res://vinyl/canvas.gd").new()
		vinyl_buffer.add_child(artwork)
	if artwork and artwork.layers != layers:
		artwork.layers = layers.duplicate(true)
		artwork.queue_redraw()
		vinyl_buffer.render_target_update_mode = SubViewport.UPDATE_ONCE
	for sprite in [$Body,$Fenders]:
		bind_vinyl(sprite,{},layers.is_empty())
	for slot in mounts:
		var sprite: Sprite2D = mounts[slot]
		var part: Dictionary = equipped[slot]
		if sprite.material:
			bind_vinyl(sprite,part,layers.is_empty())


func bind_vinyl(sprite: Sprite2D, part: Dictionary, empty: bool) -> void:
	var mat := sprite.material as ShaderMaterial
	mat.set_shader_parameter("has_vinyl",not empty)
	if empty: return
	mat.set_shader_parameter("vinyl",vinyl_buffer.get_texture())
	mat.set_shader_parameter("origin_px",part.get("offset",Vector2.ZERO))
	mat.set_shader_parameter("scale_px",part.get("scale",Vector2.ONE))
