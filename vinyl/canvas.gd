extends Node2D

const Catalog = preload("res://vinyl/catalog.gd")
var layers := []


func _draw() -> void:
	for item in layers:
		if not item.visible or item.opacity==0: continue
		var art := Catalog.texture(item.id)
		draw_set_transform_matrix(Catalog.transform(item))
		draw_texture(art,-art.get_size()*0.5,Color(item.color,item.opacity/100.0))
