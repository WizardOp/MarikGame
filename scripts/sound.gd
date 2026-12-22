extends Node

const RATE := 22050
var clips := {}
var voices: Array[AudioStreamPlayer] = []
var voice_index := 0


func _ready() -> void:
	var durations := {"step": 0.10, "swing": 0.17, "hit": 0.20, "guard": 0.18, "shot": 0.23,
		"alert": 0.60, "police": 0.93, "clear": 0.74, "heal": 0.36}
	for cue in durations:
		clips[cue] = synthesize(cue, durations[cue])
	for i in range(6):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)


func play_cue(cue: String) -> void:
	var voice := voices[voice_index]
	voice_index = (voice_index + 1) % voices.size()
	voice.stream = clips[cue]
	voice.volume_db = -17.0 if cue == "step" else -11.0
	voice.play()


func synthesize(cue: String, duration: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = cue.hash()
	var buffer := PackedByteArray()
	var samples := int(duration * RATE)
	buffer.resize(samples * 2)
	var filtered := 0.0
	var phase := 0.0
	for i in range(samples):
		var time := float(i) / RATE
		var p := time / duration
		var noise := rng.randf_range(-1, 1)
		filtered = lerpf(filtered, noise, 0.27)
		var amplitude := 0.0
		var tone := 0.0
		match cue:
			"shot":
				amplitude = (noise * 0.72 + filtered * 0.28) * exp(-p * 12.0)
			"step":
				amplitude = (filtered * 0.68 + sin(time * 490) * 0.27) * exp(-p * 5.2)
			"swing":
				amplitude = (noise * 0.12 + filtered * 0.69) * pow(sin(p * PI), 2)
			"hit", "guard":
				tone = 68.0 + 85.0 * exp(-p * 7.0) if cue == "hit" else 140.0 + 93.0 * exp(-p * 4.5)
				phase += TAU * tone / RATE
				amplitude = (sin(phase) * 0.65 + filtered * 0.37) * exp(-p * 6.7)
			"alert", "police", "clear", "heal":
				var beat := int(p * 3.0)
				if cue == "alert":
					tone = [287.0, 243.0, 193.0][beat]
				elif cue == "police":
					tone = 595.0 + 155.0 * sin(p * TAU * 1.65)
				else:
					tone = [329.0, 415.0, 493.0][beat] * (1.3 if cue == "heal" else 1.0)
				phase += TAU * tone / RATE
				var envelope := sin(p * PI) if cue == "police" else pow(sin(fmod(p * 3.0, 1.0) * PI), 0.6)
				amplitude = (sin(phase) + sin(phase * 2.0) * 0.10) * envelope * 0.40
		amplitude *= smoothstep(0.0, 0.01, p) * (1.0 - smoothstep(0.94, 1.0, p))
		buffer.encode_s16(i * 2, int(clampf(amplitude, -1.0, 1.0) * 32767))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = buffer
	return clip
