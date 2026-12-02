class_name AudioSynth
extends Node

# 零外部音频文件依赖、零每帧 CPU 占用的全内存 16-bit PCM AudioStreamWAV 商业大亨双通道音效与 4 时代自适应 BGM 引擎
const SAMPLE_RATE: int = 22050

var muted: bool = false
var bgm_muted: bool = false
var current_era: String = "1980s"

var _sfx_player: AudioStreamPlayer = null
var _bgm_player: AudioStreamPlayer = null
var _sfx_cache: Dictionary = {}
var _bgm_cache: Dictionary = {}

# 四大时代原创五声/科技旋律循环（Hz）
const ERA_THEMES: Dictionary = {
	"1980s": {
		"step_dur": 0.32,
		"wave": "epiano",
		"melody": [261.63, 293.66, 329.63, 392.00, 440.00, 392.00, 329.63, 293.66, 261.63, 329.63, 392.00, 523.25, 440.00, 392.00, 329.63, 261.63],
		"bass": [130.81, 130.81, 164.81, 164.81, 174.61, 174.61, 196.00, 196.00, 130.81, 130.81, 146.83, 146.83, 196.00, 196.00, 130.81, 130.81],
	},
	"1990s": {
		"step_dur": 0.27,
		"wave": "retro_fm",
		"melody": [392.00, 440.00, 493.88, 587.33, 659.25, 587.33, 493.88, 440.00, 392.00, 493.88, 587.33, 783.99, 659.25, 587.33, 493.88, 392.00],
		"bass": [196.00, 196.00, 146.83, 146.83, 164.81, 164.81, 130.81, 146.83, 196.00, 196.00, 146.83, 146.83, 130.81, 146.83, 196.00, 196.00],
	},
	"2000s": {
		"step_dur": 0.25,
		"wave": "urban_pulse",
		"melody": [293.66, 369.99, 440.00, 587.33, 493.88, 440.00, 369.99, 329.63, 293.66, 440.00, 493.88, 587.33, 659.25, 587.33, 440.00, 369.99],
		"bass": [146.83, 146.83, 110.00, 110.00, 123.47, 123.47, 98.00, 110.00, 146.83, 146.83, 110.00, 110.00, 98.00, 110.00, 146.83, 146.83],
	},
	"2020s": {
		"step_dur": 0.29,
		"wave": "ai_ambient",
		"melody": [440.00, 523.25, 659.25, 783.99, 659.25, 523.25, 493.88, 392.00, 329.63, 440.00, 523.25, 659.25, 587.33, 523.25, 493.88, 440.00],
		"bass": [110.00, 110.00, 130.81, 130.81, 146.83, 146.83, 164.81, 164.81, 110.00, 110.00, 130.81, 130.81, 98.00, 98.00, 110.00, 110.00],
	},
}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -20.0
	add_child(_bgm_player)
	_sync_bgm_playback()


func _exit_tree() -> void:
	_shutdown_audio()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_shutdown_audio()


func _shutdown_audio() -> void:
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null


func set_era_year(year: int) -> void:
	var next_era: String = "1980s"
	if year >= 2014:
		next_era = "2020s"
	elif year >= 2000:
		next_era = "2000s"
	elif year >= 1990:
		next_era = "1990s"
	if next_era != current_era:
		current_era = next_era
		_sync_bgm_playback(true)


func era_music_label() -> String:
	match current_era:
		"1980s":
			return "80s 创业钢琴"
		"1990s":
			return "90s 电子合成"
		"2000s":
			return "00s 都市脉冲"
		_:
			return "20s 算力氛围"


func toggle_mute() -> bool:
	muted = not muted
	_sync_bgm_playback()
	return muted


func toggle_bgm() -> bool:
	bgm_muted = not bgm_muted
	_sync_bgm_playback()
	return bgm_muted


func play_sfx(kind: String) -> void:
	if muted or _sfx_player == null or DisplayServer.get_name() == "headless":
		return
	var stream: AudioStreamWAV = _get_sfx_wav(kind)
	if stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.play()


func _sync_bgm_playback(force_switch: bool = false) -> void:
	if DisplayServer.get_name() == "headless" or _bgm_player == null:
		return
	if muted or bgm_muted:
		if _bgm_player.playing:
			_bgm_player.stop()
		return
	if force_switch or _bgm_player.stream == null:
		_bgm_player.stream = _get_bgm_wav(current_era)
		_bgm_player.play()
	elif not _bgm_player.playing:
		_bgm_player.play()


func _get_sfx_wav(kind: String) -> AudioStreamWAV:
	if _sfx_cache.has(kind):
		return _sfx_cache[kind]
	var notes: Array = []
	match kind:
		"click":
			notes = [[660.0, 0.035, 0.28]]
		"cash":
			notes = [[784.0, 0.055, 0.32], [1046.5, 0.085, 0.34]]
		"fanfare":
			notes = [[523.25, 0.06, 0.30], [659.25, 0.06, 0.30], [783.99, 0.06, 0.32], [1046.5, 0.11, 0.34]]
		"advance":
			notes = [[440.0, 0.045, 0.25], [587.33, 0.065, 0.27]]
		"alert":
			notes = [[330.0, 0.07, 0.32], [261.63, 0.09, 0.30]]
		_:
			return null

	var total_frames: int = 0
	for n in notes:
		total_frames += maxi(1, int(round(float(SAMPLE_RATE) * float(n[1]))))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(total_frames * 2)
	var write_idx: int = 0
	for n in notes:
		var freq: float = float(n[0])
		var frames: int = maxi(1, int(round(float(SAMPLE_RATE) * float(n[1]))))
		var amp: float = float(n[2])
		for i in range(frames):
			var t: float = float(i) / float(SAMPLE_RATE)
			var env: float = clampf(1.0 - (float(i) / float(frames)), 0.0, 1.0)
			var s: int = clampi(int(round(sin(TAU * freq * t) * amp * env * 32767.0)), -32768, 32767)
			pcm.encode_s16(write_idx * 2, s)
			write_idx += 1

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	_sfx_cache[kind] = wav
	return wav


func _get_bgm_wav(era_key: String) -> AudioStreamWAV:
	if _bgm_cache.has(era_key):
		return _bgm_cache[era_key]
	var cfg: Dictionary = ERA_THEMES.get(era_key, ERA_THEMES["1980s"])
	var step_dur: float = float(cfg["step_dur"])
	var wave: String = String(cfg["wave"])
	var mel_arr: Array = cfg["melody"]
	var bass_arr: Array = cfg["bass"]
	var steps: int = mel_arr.size()
	var step_frames: int = maxi(1, int(round(float(SAMPLE_RATE) * step_dur)))
	var total_frames: int = steps * step_frames
	var dt: float = 1.0 / float(SAMPLE_RATE)

	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(total_frames * 2)
	var m_phase: float = 0.0
	var b_phase: float = 0.0
	var p_phase: float = 0.0
	var idx: int = 0
	for s_i in range(steps):
		var m_freq: float = float(mel_arr[s_i])
		var b_freq: float = float(bass_arr[s_i])
		for i in range(step_frames):
			var frac: float = float(i) / float(step_frames)
			var env: float = minf(frac * 18.0, 1.0) * pow(1.0 - frac, 1.25)
			m_phase = fmod(m_phase + m_freq * dt, 1.0)
			b_phase = fmod(b_phase + b_freq * dt, 1.0)
			p_phase = fmod(p_phase + (b_freq * 1.5) * dt, 1.0)

			var lead: float = 0.0
			match wave:
				"epiano":
					lead = (sin(TAU * m_phase) * 0.72 + sin(TAU * m_phase * 2.0) * 0.22 + sin(TAU * m_phase * 3.0) * 0.06) * env
				"retro_fm":
					var tri: float = 4.0 * absf(m_phase - 0.5) - 1.0
					lead = (tri * 0.65 + sin(TAU * m_phase * 2.0) * 0.35) * env
				"urban_pulse":
					var pulse: float = 0.6 if m_phase < 0.35 else -0.6
					lead = (sin(TAU * m_phase) * 0.70 + pulse * 0.30) * env
				_:
					lead = (sin(TAU * m_phase) * 0.65 + sin(TAU * m_phase * 1.5) * 0.20 + sin(TAU * m_phase * 2.0) * 0.15) * (env * 0.85 + 0.15)

			var bass: float = sin(TAU * b_phase) * 0.24
			var pad: float = sin(TAU * p_phase) * 0.09
			var mix: float = clampf(lead * 0.30 + bass + pad, -0.75, 0.75)
			pcm.encode_s16(idx * 2, clampi(int(round(mix * 32767.0)), -32768, 32767))
			idx += 1

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_frames
	wav.data = pcm
	_bgm_cache[era_key] = wav
	return wav
