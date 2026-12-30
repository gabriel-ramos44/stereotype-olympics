extends Node3D
## Short shared procedural sounds, played only on actual contacts.
static var streams: Dictionary = {}
var audio: AudioStreamPlayer3D

func _ready() -> void:
	audio = AudioStreamPlayer3D.new()
	audio.volume_db = -17
	audio.max_distance = 15
	add_child(audio)
	for kind in ["clash", "hit", "sweep"]:
		if streams.has(kind):
			continue
		var data := PackedByteArray()
		data.resize(4410 * 2)
		for sample in range(4410):
			var time := sample / 22050.0
			var value: float
			if kind == "clash":
				value = (sin(time * TAU * 1450) + sin(time * TAU * 2317) * 0.5) * exp(-time * 28) * 0.4
			elif kind == "sweep":
				value = sin(time * TAU * (900 - time * 3200)) * sin(time * TAU * 503) * sin(minf(time * 20, 1) * PI / 2) * exp(-time * 27) * 0.35
			else:
				value = sin(time * TAU * (160 - time * 300)) * exp(-time * 40) * 0.7
			data.encode_s16(sample * 2, int(value * 32767))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 22050
		stream.data = data
		streams[kind] = stream

static func impact_stream(received: bool) -> AudioStreamWAV:
	var key := "hurt" if received else "contact"
	if streams.has(key):
		return streams[key]
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(6615 * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 92
	var low := 0.0
	for i in 6615:
		var t := float(i) / stream.mix_rate
		var grain := noise.randf_range(-1, 1)
		low = lerpf(low, grain, 0.18)
		# A short bright snap on contact, a lower, longer thump when struck.
		var snap := low * 1.4 if received else grain - low
		var pitch := 82.0 if received else 155.0
		var phase := TAU * (pitch * t + 1.8 * (1.0 - exp(-55.0 * t)))
		var body := sin(phase) * exp(-t * (18.0 if received else 34.0))
		var value := 0.68 * body + 0.45 * snap * exp(-t * 55.0)
		samples.encode_s16(i * 2, int(clampf(value, -1, 1) * 32767))
	stream.data = samples
	streams[key] = stream
	return stream

func play(kind: String) -> void:
	audio.stream = streams[kind]
	audio.play()
