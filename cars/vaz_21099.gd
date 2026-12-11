extends Node2D

const Catalog = preload("res://cars/bumpers.gd")
const Racer = preload("res://racer.gd")
var equipped := {}


func configure(config: ConfigFile) -> void:
	for slot in ["front", "rear"]:
		var id := str(config.get_value("vaz_21099", slot, slot + "_stock"))
		var part := Catalog.lookup(slot, id)
		equipped[slot] = part
		var sprite: Sprite2D = $FrontBumper if slot == "front" else $RearBumper
		sprite.visible = part.png != ""
		sprite.texture = load(part.png) if sprite.visible else null
		sprite.position = part.offset


func roll(meters: float) -> void:
	$FrontWheel.rotation = fmod(meters / Racer.RADIUS, TAU)
	$RearWheel.rotation = $FrontWheel.rotation


func _draw() -> void:
	draw_set_transform(Vector2(1024, 717), 0, Vector2(985, 35))
	draw_circle(Vector2.ZERO, 1, Color(0, 0, 0, 0.62))
