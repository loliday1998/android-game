extends Node2D

const Catalog = preload("res://cars/bumpers.gd")
const Racer = preload("res://racer.gd")
const MASK = preload("res://assets/cars/vaz_21099/paint_mask.png")
const PAINT = preload("res://cars/paint.gdshader")
const MM_TO_PX := 1194.0 / 2460.0
var equipped := {}
var heights := {"front": 0, "rear": 0}
var paint := 0


func _ready() -> void:
	for sprite in [$Body, $Fenders]:
		var shader := ShaderMaterial.new()
		shader.shader = PAINT
		shader.set_shader_parameter("panels", MASK)
		shader.set_shader_parameter("fenders", sprite == $Fenders)
		sprite.material = shader


func configure(config: ConfigFile) -> void:
	for slot in ["front", "rear"]:
		var id := str(config.get_value("vaz_21099", slot, slot + "_stock"))
		var part := Catalog.lookup(slot, id)
		equipped[slot] = part
		var sprite: Sprite2D = $FrontBumper if slot == "front" else $RearBumper
		sprite.visible = part.png != ""
		sprite.texture = load(part.png) if sprite.visible else null
		var mm := int(config.get_value("vaz_21099", slot + "_mm", 0))
		heights[slot] = clampi(snappedi(mm, 5), -50, 25)
	paint = clampi(int(config.get_value("vaz_21099", "paint", 0)), 0, 2)
	for sprite in [$Body, $Fenders]:
		sprite.material.set_shader_parameter("paint", paint)
	stance()


func roll(meters: float) -> void:
	$FrontWheel.rotation = fmod(meters / Racer.RADIUS, TAU)
	$RearWheel.rotation = $FrontWheel.rotation


func _draw() -> void:
	draw_set_transform(Vector2(1024, 717), 0, Vector2(985, 35))
	draw_circle(Vector2.ZERO, 1, Color(0, 0, 0, 0.62))


func stance() -> void:
	var rear: Vector2 = $RearWheel.position
	var span: float = $FrontWheel.position.x - rear.x
	var angle := asin((heights.rear - heights.front) * MM_TO_PX / span)
	var lift := Vector2(0, -heights.rear * MM_TO_PX)
	var pose := Transform2D(angle, rear + lift - rear.rotated(angle))
	$Body.transform = pose
	$Fenders.transform = pose
	$Fenders.visible = heights.front < 0 or heights.rear < 0
	for slot in ["front", "rear"]:
		var bumper: Sprite2D = $FrontBumper if slot == "front" else $RearBumper
		bumper.transform = pose.translated_local(equipped[slot].offset)
