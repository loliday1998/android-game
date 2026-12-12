extends Node2D

const Catalog = preload("res://cars/bumpers.gd")
const Racer = preload("res://racer.gd")
const Fleet = preload("res://cars/fleet.gd")
const RIMS := ["Штатные","Серебро · 5","Графит · 6","Бронза · 8","Сетка","Чёрные"]
var model := ""
var classic := false
var rim := 0
var darkness := 0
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
	$Body/Glass.texture = load(dir+"glass.png")
	$Body/Reflections.texture = load(dir+"shine.png")
	$RearWheel.position.x = 499 if classic else 465
	$FrontWheel.position.x = 1671 if classic else 1659
	for sprite in [$Body,$Fenders]:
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
		sprite.flip_h = part.get("flip",false)
		sprite.region_enabled = part.has("crop")
		sprite.region_rect = part.get("crop",Rect2())
		if part.has("mask"):
			var material_for_part := ShaderMaterial.new()
			material_for_part.shader = PAINT
			material_for_part.set_shader_parameter("panels", load(part.mask))
			material_for_part.set_shader_parameter("paint", paint)
			material_for_part.set_shader_parameter("base", Color("8494aa") if classic and paint==0 else FINISHES[paint])
			material_for_part.set_shader_parameter("reference", 0.41 if classic else {"front": 0.27, "rear": 0.37, "skirt": 0.4}[slot])
			sprite.material = material_for_part
	for slot in heights:
		var mm := int(config.get_value(car, slot + "_mm", 0))
		heights[slot] = clampi(snappedi(mm, 5), -50, 25)
	stance()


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
