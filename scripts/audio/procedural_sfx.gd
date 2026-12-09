extends RefCounted
class_name ProceduralSfx

## Short original sound effects synthesised at runtime. No external audio files.

var select_stream: AudioStreamWAV
var pour_stream: AudioStreamWAV
var complete_stream: AudioStreamWAV
var win_stream: AudioStreamWAV
var music_stream: AudioStreamWAV


func _init() -> void:
	select_stream = _tone(660.0, 0.07, 0.22, false)
	pour_stream = _pour(0.42)
	complete_stream = _chime([523.25, 659.25, 783.99], 0.11, 0.2)
	win_stream = _chime([523.25, 659.25, 783.99, 1046.5], 0.16, 0.22)
	music_stream = _pad()


func _tone(freq: float, duration: float, volume: float, noise: bool) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq * 10.0) + count
	for i in count:
		var t := float(i) / float(rate)
		var env := 1.0 - t / duration
		env = env * env
		var sample := sin(TAU * freq * t)
		if noise:
			sample = rng.randf() * 2.0 - 1.0
		var value := int(clampf(sample * env * volume, -1.0, 1.0) * 32767.0)
		data[i * 2] = value & 255
		data[i * 2 + 1] = (value >> 8) & 255
	return _wav(data, rate)


func _pour(duration: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var hold := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var env := sin(PI * t / duration)
		env = pow(env, 0.65)
		var drop := lerpf(520.0, 180.0, t / duration)
		hold += (rng.randf() * 2.0 - 1.0 - hold) * clampf(drop / 22050.0 * 18.0, 0.05, 0.45)
		var tone := sin(TAU * drop * t) * 0.35
		var sample := hold * 0.75 + tone
		var value := int(clampf(sample * env * 0.38, -1.0, 1.0) * 32767.0)
		data[i * 2] = value & 255
		data[i * 2 + 1] = (value >> 8) & 255
	return _wav(data, rate)


func _chime(freqs: Array, note: float, volume: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * (note * freqs.size() + 0.28))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var sample := 0.0
		for n in freqs.size():
			var start := float(n) * note * 0.72
			if t < start:
				continue
			var local := t - start
			var env := exp(-local * 4.2)
			sample += sin(TAU * float(freqs[n]) * local) * env
		sample /= float(freqs.size())
		var value := int(clampf(sample * volume, -1.0, 1.0) * 32767.0)
		data[i * 2] = value & 255
		data[i * 2 + 1] = (value >> 8) & 255
	return _wav(data, rate)


func _pad() -> AudioStreamWAV:
	var rate := 22050
	var duration := 4.0
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var edge := 0.06
		var env := 1.0
		if t < edge:
			env = t / edge
		elif t > duration - edge:
			env = (duration - t) / edge
		var sample := sin(TAU * 196.0 * t) * 0.22
		sample += sin(TAU * 246.94 * t) * 0.16
		sample += sin(TAU * 293.66 * t) * 0.1
		var value := int(clampf(sample * env * 0.45, -1.0, 1.0) * 32767.0)
		data[i * 2] = value & 255
		data[i * 2 + 1] = (value >> 8) & 255
	# Do not set LOOP_FORWARD. On Android the mixer reads that loop from the
	# audio callback and a bad end point kills the process. Playback is restarted
	# from the main thread when the clip finishes.
	return _wav(data, rate)


func _wav(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream
