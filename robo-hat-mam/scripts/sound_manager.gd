class_name SoundManager
extends Node

var muted: bool = false
var _player_pool: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}

const SAMPLE_RATE := 22050


func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_player_pool.append(p)
	_build_sounds()


func set_muted(value: bool) -> void:
	muted = value


func play(sound_name: String) -> void:
	if muted:
		return
	if not _streams.has(sound_name):
		return
	for p in _player_pool:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.play()
			return
	_player_pool[0].stream = _streams[sound_name]
	_player_pool[0].play()


func _build_sounds() -> void:
	_streams["click"] = _make_tone_sequence([{"f1": 660.0, "f2": 780.0, "d": 0.055, "v": 0.25}])
	_streams["delete"] = _make_tone_sequence([{"f1": 420.0, "f2": 260.0, "d": 0.07, "v": 0.22}])
	_streams["step"] = _make_tone_sequence([{"f1": 360.0, "f2": 460.0, "d": 0.08, "v": 0.28}])
	_streams["turn"] = _make_tone_sequence([{"f1": 520.0, "f2": 600.0, "d": 0.06, "v": 0.2}])
	_streams["jump"] = _make_tone_sequence([
		{"f1": 280.0, "f2": 680.0, "d": 0.14, "v": 0.28},
		{"f1": 420.0, "f2": 320.0, "d": 0.06, "v": 0.18}
	])
	_streams["push"] = _make_tone_sequence([{"f1": 160.0, "f2": 110.0, "d": 0.12, "v": 0.35}])
	_streams["fill_pit"] = _make_tone_sequence([
		{"f1": 200.0, "f2": 120.0, "d": 0.08, "v": 0.32},
		{"f1": 392.0, "f2": 523.0, "d": 0.12, "v": 0.26}
	])
	_streams["switch"] = _make_tone_sequence([
		{"f1": 523.25, "f2": 523.25, "d": 0.07, "v": 0.26},
		{"f1": 659.25, "f2": 783.99, "d": 0.12, "v": 0.26}
	])
	_streams["collect"] = _make_tone_sequence([
		{"f1": 784.0, "f2": 784.0, "d": 0.06, "v": 0.28},
		{"f1": 1046.5, "f2": 1174.6, "d": 0.14, "v": 0.28}
	])
	_streams["bump"] = _make_tone_sequence([
		{"f1": 180.0, "f2": 95.0, "d": 0.13, "v": 0.38},
		{"f1": 120.0, "f2": 80.0, "d": 0.08, "v": 0.24}
	])
	_streams["splash"] = _make_tone_sequence([
		{"f1": 480.0, "f2": 190.0, "d": 0.16, "v": 0.32},
		{"f1": 260.0, "f2": 110.0, "d": 0.18, "v": 0.26}
	])
	_streams["win"] = _make_tone_sequence([
		{"f1": 523.25, "f2": 523.25, "d": 0.11, "v": 0.3},
		{"f1": 659.25, "f2": 659.25, "d": 0.11, "v": 0.3},
		{"f1": 783.99, "f2": 783.99, "d": 0.11, "v": 0.3},
		{"f1": 1046.5, "f2": 1046.5, "d": 0.28, "v": 0.32}
	])


func _make_tone_sequence(notes: Array) -> AudioStreamWAV:
	var total_samples := 0
	for n in notes:
		total_samples += int(float(n["d"]) * SAMPLE_RATE)

	var data := PackedByteArray()
	data.resize(total_samples * 2)
	var offset := 0
	var phase := 0.0

	for n in notes:
		var dur: float = float(n["d"])
		var f1: float = float(n["f1"])
		var f2: float = float(n["f2"])
		var vol: float = float(n["v"])
		var count := int(dur * SAMPLE_RATE)
		for i in range(count):
			var t := float(i) / maxf(1.0, float(count - 1))
			var freq := lerpf(f1, f2, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := 1.0
			if t < 0.08:
				env = t / 0.08
			elif t > 0.7:
				env = (1.0 - t) / 0.3
			var sample := sin(phase) * 0.75 + sin(phase * 2.0) * 0.25
			var val := int(clampf(sample * env * vol, -1.0, 1.0) * 32767.0)
			if val < 0:
				val += 65536
			var byte_idx := (offset + i) * 2
			data[byte_idx] = val & 0xFF
			data[byte_idx + 1] = (val >> 8) & 0xFF
		offset += count

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
