extends Node

const Engines = preload("res://cars/engines.gd")
const Racer = preload("res://racer.gd")
const BUSES := ["Master", "Engines", "Effects", "UI"]
const DEFAULTS := [85, 90, 85, 80]
const CLIPS := {
	"count": [preload("res://assets/audio/race/count.wav"), 0.11],
	"green": [preload("res://assets/audio/race/green.wav"), 0.15],
	"finish": [preload("res://assets/audio/race/finish.wav"), 0.20],
	"shift": [preload("res://assets/audio/race/shift.wav"), 0.14],
	"click": [preload("res://assets/audio/ui/click.wav"), 0.07],
	"part": [preload("res://assets/audio/ui/part.wav"), 0.16],
}

signal played(cue: String)
var clips := {}
var motors := []
var tires: AudioStreamPlayer
var stage := 0
var whistle: AudioStreamPlayer
var dump: AudioStreamPlayer
var armed := false


# Original synthetic periodic compressor tone and a short filtered air release.
func turbo_clip(looping: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var frames := 4410
	var data := PackedByteArray()
	data.resize(frames*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2111
	var previous := 0.0
	for i in frames:
		var t := float(i)/frames
		var sample := sin(TAU*280*t)*0.65 + sin(TAU*560*t)*0.14
		if not looping:
			var noise := rng.randf_range(-1,1)
			sample = (noise-previous)*0.45*sin(PI*t)*exp(-2*t)
			previous = noise
		data.encode_s16(i*2,roundi(sample*32767))
	stream.data = data
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = frames
	return stream


func _ready() -> void:
	whistle = channel(turbo_clip(true),"Engines",0)
	dump = channel(turbo_clip(false),"Engines",0.15)
	for cue in CLIPS:
		var bus := "UI" if cue in ["click", "part"] else "Effects"
		clips[cue] = channel(CLIPS[cue][0], bus, CLIPS[cue][1])
	tires = channel(preload("res://assets/audio/race/tires.wav"), "Effects", 0)


func channel(stream: AudioStream, bus: String, gain: float) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = bus
	voice.volume_linear = gain
	add_child(voice)
	return voice


func apply_volume(config: ConfigFile) -> void:
	for i in range(BUSES.size()):
		var index := AudioServer.get_bus_index(BUSES[i])
		var level := clampf(config.get_value("audio", BUSES[i], DEFAULTS[i]), 0, 100)
		AudioServer.set_bus_mute(index, level == 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, 1) / 100.0))


func play(cue: String) -> void:
	clips[cue].play()
	played.emit(cue)


func begin(player: Racer, bot: Racer) -> void:
	stop()
	for car in [player, bot]:
		if car==null: continue
		var layers := Engines.profile(car.engine_id)
		var voices := []
		for layer in layers:
			var voice := channel(layer[1], "Engines", 0)
			voice.pitch_scale = car.rpm / layer[0]
			voice.play()
			voices.append(voice)
		var overtone = null
		if car.motor.harmonic > 0:
			overtone = channel(layers[1][1],"Engines",0)
			overtone.play()
		motors.append({"car": car, "layers": layers, "voices": voices, "rpm": car.rpm,
			"overtone":overtone, "gain": 0.0, "level": 0.31 if car == player else 0.115})
	if player.motor.setup.target > 0:
		whistle.play()
	tires.pitch_scale = 1.0
	tires.volume_linear = 0
	tires.play()
	stage = 3
	play("count")


func stop(keep_finish := false) -> void:
	armed = false
	whistle.stop()
	whistle.volume_linear = 0
	dump.stop()
	for motor in motors:
		if motor.overtone:
			motor.overtone.stop()
			motor.overtone.queue_free()
		for voice in motor.voices:
			voice.stop()
			voice.queue_free()
	motors.clear()
	tires.stop()
	for cue in ["count", "green", "shift", "finish"]:
		if cue != "finish" or not keep_finish:
			clips[cue].stop()


func update(dt: float, elapsed: float) -> void:
	var remaining := maxi(0, ceili(-elapsed - 0.00001))
	if remaining < stage:
		stage = remaining
		play("green" if stage == 0 else "count")
	for motor in motors:
		var car: Racer = motor.car
		var rpm := clampf(car.rpm, car.engine.idle, car.engine.limit)
		motor.rpm = lerpf(motor.rpm, rpm, 1.0 - exp(-dt * 32))
		var power: float = 0.25 + 0.12 * rpm / car.engine.limit + 0.63 * car.engine_load
		if car.limiting:
			power = 0.54 + 0.32 * sin(elapsed * TAU * 11)
		if car.finish >= 0:
			power = 0
		motor.gain = lerpf(motor.gain, power * motor.level * car.motor.muffler.gain, 1.0 - exp(-dt * 20))
		if motor.overtone:
			motor.overtone.pitch_scale = motor.rpm * 1.5 / motor.layers[1][0]
			motor.overtone.volume_linear = motor.gain * car.motor.harmonic
		var mid: float = motor.layers[1][0]
		var low := 1.0 - smoothstep(motor.layers[0][0], mid, motor.rpm)
		var high := smoothstep(mid, motor.layers[2][0], motor.rpm)
		var weights := [low, 1.0 - low - high, high]
		for i in range(3):
			var voice: AudioStreamPlayer = motor.voices[i]
			voice.pitch_scale = motor.rpm / motor.layers[i][0]
			voice.volume_linear = weights[i] * motor.gain
	var driver: Racer = motors[0].car
	if whistle.playing:
		var turbo := driver.motor
		whistle.pitch_scale = 0.35 + turbo.shaft_fraction()*1.25
		whistle.volume_linear = 0 if driver.finish >= 0 else 0.045*turbo.shaft_fraction()*turbo.boost
		if driver.engine_load > 0 and turbo.boost > 0.16:
			armed = true
		elif armed and not driver.gas_open:
			armed = false
			if not driver.limiting and driver.finish < 0 and turbo.kit.dump:
				dump.play()
				played.emit("dump")
	var road := 0.0 if driver.finish >= 0 else minf(driver.speed / 55.0, 1.0)
	# Reuse the rolling-noise loop for scrub. Slip is measured in m/s.
	var scrub := 0.0 if driver.finish >= 0 else smoothstep(0.0, 6.0, driver.slip_speed)
	var blend := 1.0 - exp(-dt * 12)
	tires.pitch_scale = lerpf(tires.pitch_scale, 1.0 + 0.7 * scrub, blend)
	tires.volume_linear = lerpf(tires.volume_linear, maxf(road, scrub) * 0.13, blend)
