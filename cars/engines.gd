extends RefCounted

const STOCK := "vaz_21083"
const ENGINES := {
	STOCK: {"name": "ВАЗ-21083 1.5", "sound": "samara"},
}
# Three loops in ascending order, with their recorded RPM.
const PROFILES := {
	"samara": [
		[1200.0, preload("res://assets/audio/engines/samara/low.wav")],
		[3000.0, preload("res://assets/audio/engines/samara/mid.wav")],
		[6000.0, preload("res://assets/audio/engines/samara/high.wav")],
	],
}


static func profile(id: String) -> Array:
	return PROFILES[ENGINES.get(id, ENGINES[STOCK]).sound]
