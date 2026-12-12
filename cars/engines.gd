extends RefCounted

const STOCK := "vaz_2111"
const ENGINES := {
	"vaz_2103": {
		"name":"ВАЗ-2103 1.45", "sound":"classic", "cc":1452, "fuel":"Карбюратор",
		"peak_nm":105.0,"peak_ps":71.0,"power_rpm":5000.0,
		"idle":900.0,"limit":6300.0,"inertia":0.14,"rev_rate":3600.0,
		"cut_hysteresis":120.0,"shift_hint":5500.0,
		# Estimated between the two rated points.
		"curve":[Vector2(900,65),Vector2(1500,82),Vector2(2500,98),Vector2(3500,105),
			Vector2(4500,103),Vector2(5000,99.735),Vector2(5500,87),Vector2(6300,65),Vector2(7200,44)]
	},
	STOCK: {
		"name": "ВАЗ-2111 1.5i", "sound": "samara", "cc": 1499,
		"peak_nm": 116.0, "peak_ps": 78.0, "power_rpm": 5400.0,
		"idle": 900.0, "limit": 6300.0, "inertia": 0.14,
		"rev_rate": 3600.0, "cut_hysteresis": 120.0, "shift_hint": 5900.0,
		# Approximate full-throttle torque (rpm, N·m). 1 metric hp = 735.499 W.
		"curve": [
			Vector2(900, 72), Vector2(1500, 94), Vector2(2200, 108),
			Vector2(3000, 116), Vector2(3800, 114), Vector2(4500, 111),
			Vector2(5000, 106), Vector2(5400, 101.45), Vector2(5800, 91),
			Vector2(6100, 82), Vector2(6300, 73),Vector2(7200,48),
		],
	},
}


static func specs(id: String) -> Dictionary:
	# Old saves may still contain the prototype's vaz_21083 identifier.
	return ENGINES.get(id, ENGINES[STOCK])


static func torque(engine: Dictionary, rpm: float) -> float:
	var curve: Array = engine.curve
	for i in range(1, curve.size()):
		var end: Vector2 = curve[i]
		if rpm <= end.x:
			var start: Vector2 = curve[i - 1]
			return lerpf(start.y, end.y, clampf(inverse_lerp(start.x, end.x, rpm), 0, 1))
	return curve.back().y


# Three loops in ascending order, with their recorded RPM.
const PROFILES := {
	# Reuse existing loops with a lower pitch for the carburetted motor.
	"classic": [
		[1350.0, preload("res://assets/audio/engines/samara/low.wav")],
		[3350.0, preload("res://assets/audio/engines/samara/mid.wav")],
		[6600.0, preload("res://assets/audio/engines/samara/high.wav")],
	],
	"samara": [
		[1200.0, preload("res://assets/audio/engines/samara/low.wav")],
		[3000.0, preload("res://assets/audio/engines/samara/mid.wav")],
		[6000.0, preload("res://assets/audio/engines/samara/high.wav")],
	],
}


static func profile(id: String) -> Array:
	return PROFILES[specs(id).sound]
