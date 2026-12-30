extends Node

var _sounds: Dictionary[StringName, AudioStreamPlayer]


func _ready() -> void:
	_add_sound(&"hit", _transient(0.10, 190.0, 0.69, 330.0, 5))
	_add_sound(&"perfect", _transient(0.17, 300.0, 0.80, 135.0, 8))
	_add_sound(&"slice", _transient(0.13, 460.0, 0.84, 120.0, 3))
	_add_sound(&"bounce", _transient(0.08, 114.0, 0.22, 100.0, 9))
	_add_sound(&"miss", _transient(0.09, 560.0, 0.90, 160.0, 7))
	_add_sound(&"point", _transient(0.16, 155.0, 0.48, 240.0, 12))
	_add_sound(&"win", _transient(0.29, 111.0, 0.65, 535.0, 15))
	_add_sound(&"select", _transient(0.05, 225.0, 0.32, 220.0, 6))
	_add_sound(&"dash", _transient(0.12, 285.0, 0.83, 105.0, 21))
	_add_sound(&"slow", _transient(0.24, 160.0, 0.56, 310.0, 24))


func play_cue(cue: StringName) -> void:
	_sounds[cue].play()


func _add_sound(cue: StringName, sample: AudioStreamWAV) -> void:
	var output := AudioStreamPlayer.new()
	output.stream = sample
	output.volume_db = -11.0
	add_child(output)
	_sounds[cue] = output


func _transient(length: float, pitch: float, noise_mix: float, sweep: float, seed_value: int) -> AudioStreamWAV:
	const RATE := 22050
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var count := roundi(length * RATE)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var previous_noise := 0.0
	for i in count:
		var time := float(i) / RATE
		var progress := time / length
		var envelope := minf(1.0, time * 740.0) * pow(1.0 - progress, 3.4)
		var noise := random.randf_range(-1.0, 1.0)
		var textured_noise := noise - previous_noise * 0.54
		previous_noise = noise
		var thump := sin(TAU * (pitch * time + sweep * time * exp(-time * 38.0)))
		var sample := clampf(lerpf(thump, textured_noise, noise_mix) * envelope * 0.75, -1.0, 1.0)
		samples.encode_s16(i * 2, roundi(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	return stream
