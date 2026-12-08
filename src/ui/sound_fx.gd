class_name SoundFX
extends Node
## Web- og mobil-sikker (single-threaded) procedurel lydgenerator.
## Genererer små bløde brætspilslyde direkte i RAM som AudioStreamWAV,
## så vi undgår eksterne lydfiler og tråd-problemer i iOS Safari HTML5.

var muted: bool = false
var _player_pool: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}


func _ready() -> void:
	for _i in range(4):
		var asp := AudioStreamPlayer.new()
		asp.volume_db = -6.0
		add_child(asp)
		_player_pool.append(asp)

	_streams["step"] = _build_tone_wav(520.0, 680.0, 0.055, 0.45)
	_streams["card"] = _build_tone_wav(340.0, 460.0, 0.065, 0.35)
	_streams["capture"] = _build_tone_wav(420.0, 175.0, 0.16, 0.55)
	_streams["goal"] = _build_chord_wav([523.25, 659.25, 783.99], 0.22, 0.45)
	_streams["win"] = _build_chord_wav([523.25, 659.25, 783.99, 1046.5], 0.48, 0.55)
	_streams["your_turn"] = _build_two_note_chime_wav(587.33, 880.0, 0.32, 0.48)
	_streams["chat"] = _build_tone_wav(580.0, 940.0, 0.055, 0.38)


func play_step() -> void:
	_play("step")


func play_card() -> void:
	_play("card")


func play_capture() -> void:
	_play("capture")


func play_goal() -> void:
	_play("goal")


func play_win() -> void:
	_play("win")


func play_your_turn() -> void:
	_play("your_turn")


func play_chat() -> void:
	_play("chat")


func _play(key: String) -> void:
	if muted or not _streams.has(key):
		return
	var stream: AudioStreamWAV = _streams[key] as AudioStreamWAV
	for asp in _player_pool:
		if not asp.playing:
			asp.stream = stream
			asp.play()
			return
	_player_pool[0].stream = stream
	_player_pool[0].play()


func _build_tone_wav(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var mix_rate: int = 22050
	var sample_count: int = int(duration * float(mix_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase: float = 0.0
	for i in range(sample_count):
		var t: float = float(i) / float(max(1, sample_count - 1))
		var freq: float = lerpf(freq_start, freq_end, t)
		var env: float = sin(min(1.0, t * 8.0) * PI * 0.5) * pow(1.0 - t, 1.8)
		phase += TAU * freq / float(mix_rate)
		var sample_f: float = sin(phase) * amp * env
		var pcm: int = clampi(int(sample_f * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _build_chord_wav(freqs: Array[float], duration: float, amp: float) -> AudioStreamWAV:
	var mix_rate: int = 22050
	var sample_count: int = int(duration * float(mix_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(max(1, sample_count - 1))
		var env: float = sin(min(1.0, t * 10.0) * PI * 0.5) * pow(1.0 - t, 1.35)
		var sum_s: float = 0.0
		var time_sec: float = float(i) / float(mix_rate)
		for f in freqs:
			sum_s += sin(TAU * f * time_sec)
		var sample_f: float = (sum_s / float(max(1, freqs.size()))) * amp * env
		var pcm: int = clampi(int(sample_f * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _build_two_note_chime_wav(f1: float, f2: float, duration: float, amp: float) -> AudioStreamWAV:
	var mix_rate: int = 22050
	var sample_count: int = int(duration * float(mix_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var split: int = int(float(sample_count) * 0.42)

	for i in range(sample_count):
		var time_sec: float = float(i) / float(mix_rate)
		var sample_f: float = 0.0
		if i < split:
			var t1: float = float(i) / float(max(1, split - 1))
			var env1: float = sin(min(1.0, t1 * 10.0) * PI * 0.5) * pow(1.0 - t1 * 0.7, 1.4)
			sample_f = (sin(TAU * f1 * time_sec) + 0.25 * sin(TAU * f1 * 2.0 * time_sec)) * amp * env1 * 0.85
		else:
			var t2: float = float(i - split) / float(max(1, sample_count - split - 1))
			var env2: float = sin(min(1.0, t2 * 12.0) * PI * 0.5) * pow(1.0 - t2, 1.55)
			sample_f = (sin(TAU * f2 * time_sec) + 0.25 * sin(TAU * f2 * 2.0 * time_sec)) * amp * env2 * 0.85
		var pcm: int = clampi(int(sample_f * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav2 := AudioStreamWAV.new()
	wav2.format = AudioStreamWAV.FORMAT_16_BITS
	wav2.mix_rate = mix_rate
	wav2.stereo = false
	wav2.data = data
	return wav2
