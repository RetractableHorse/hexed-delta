extends Node
## Generates simple synthesized SFX at runtime. Digital beeps/buzzes for the machine aesthetic.
## Access via SfxGen.jump, SfxGen.dash, SfxGen.death, then Audio.play_sfx(SfxGen.jump)

var jump: AudioStream
var dash: AudioStream
var death: AudioStream
var land: AudioStream
var wall_slide: AudioStream


func _ready() -> void:
	jump = _generate_jump()
	dash = _generate_dash()
	death = _generate_death()
	land = _generate_land()
	wall_slide = _generate_wall_slide()


func _generate_jump() -> AudioStreamWAV:
	# Quick rising chirp — digital jump
	var sample_rate := 22050
	var duration := 0.12
	var samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in samples:
		var t : float = float(i) / sample_rate
		var progress : float = float(i) / samples
		# Rising frequency from 400 to 1200 Hz
		var freq : float = lerpf(400.0, 1200.0, progress)
		var sample : float = sin(t * freq * TAU) * 0.5
		# Add a bit of square wave grit
		sample += sign(sin(t * freq * 0.5 * TAU)) * 0.15
		# Envelope — quick attack, quick decay
		var env : float = (1.0 - progress) * minf(progress * 20.0, 1.0)
		sample *= env
		var val := int(clampf(sample, -1.0, 1.0) * 32767)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF

	return _make_wav(data, sample_rate)


func _generate_dash() -> AudioStreamWAV:
	# Whoosh — noise burst with pitch sweep
	var sample_rate := 22050
	var duration := 0.15
	var samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in samples:
		var t : float = float(i) / sample_rate
		var progress : float = float(i) / samples
		# Noise + swept sine
		var noise : float = randf_range(-1.0, 1.0)
		var freq : float = lerpf(800.0, 200.0, progress)
		var tone : float = sin(t * freq * TAU)
		var sample : float = noise * 0.3 + tone * 0.3
		# Sharp attack, quick fade
		var env : float = (1.0 - progress * progress) * minf(progress * 30.0, 1.0)
		sample *= env
		var val := int(clampf(sample, -1.0, 1.0) * 32767)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF

	return _make_wav(data, sample_rate)


func _generate_death() -> AudioStreamWAV:
	# Descending glitchy buzz — system crash
	var sample_rate := 22050
	var duration := 0.5
	var samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in samples:
		var t : float = float(i) / sample_rate
		var progress : float = float(i) / samples
		# Descending frequency with bit-crush feel
		var freq : float = lerpf(600.0, 80.0, progress * progress)
		var sample : float = sin(t * freq * TAU)
		# Square wave distortion
		sample = sign(sample) * 0.4
		# Add noise that increases
		sample += randf_range(-1.0, 1.0) * progress * 0.3
		# Sub-bass rumble
		sample += sin(t * 60.0 * TAU) * 0.2
		# Envelope
		var env : float = 1.0 - progress * progress * 0.5
		sample *= env
		var val := int(clampf(sample, -1.0, 1.0) * 32767)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF

	return _make_wav(data, sample_rate)


func _generate_land() -> AudioStreamWAV:
	# Short thud — low impact
	var sample_rate := 22050
	var duration := 0.08
	var samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in samples:
		var t : float = float(i) / sample_rate
		var progress : float = float(i) / samples
		var freq : float = lerpf(300.0, 100.0, progress)
		var sample : float = sin(t * freq * TAU) * 0.5
		sample += randf_range(-1.0, 1.0) * 0.1
		var env : float = (1.0 - progress) * (1.0 - progress)
		sample *= env
		var val := int(clampf(sample, -1.0, 1.0) * 32767)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF

	return _make_wav(data, sample_rate)


func _generate_wall_slide() -> AudioStreamWAV:
	# Continuous scrape — short buzz loop
	var sample_rate := 22050
	var duration := 0.06
	var samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in samples:
		var t : float = float(i) / sample_rate
		var progress : float = float(i) / samples
		var sample : float = randf_range(-1.0, 1.0) * 0.15
		sample += sin(t * 180.0 * TAU) * 0.1
		var env : float = 1.0 - absf(progress - 0.5) * 2.0
		sample *= env
		var val := int(clampf(sample, -1.0, 1.0) * 32767)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF

	return _make_wav(data, sample_rate)


func _make_wav(data: PackedByteArray, sample_rate: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	return wav
