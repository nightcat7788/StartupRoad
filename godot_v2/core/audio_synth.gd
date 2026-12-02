class_name AudioSynth
extends Node

# 零外部音频文件依赖的商业大亨双通道引擎：交互 SFX + 4 时代自适应程序化 BGM
var muted: bool = false
var bgm_muted: bool = false
var current_era: String = "1980s"

var _player: AudioStreamPlayer = null
var _gen: AudioStreamGenerator = null
var _playback: AudioStreamGeneratorPlayback = null

var _bgm_player: AudioStreamPlayer = null
var _bgm_gen: AudioStreamGenerator = null
var _bgm_playback: AudioStreamGeneratorPlayback = null

var _bgm_phase: float = 0.0
var _bgm_bass_phase: float = 0.0
var _bgm_pad_phase: float = 0.0
var _bgm_step_t: float = 0.0
var _bgm_step_idx: int = 0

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
	_player = AudioStreamPlayer.new()
	_gen = AudioStreamGenerator.new()
	_gen.mix_rate = 22050.0
	_gen.buffer_length = 0.28
	_player.stream = _gen
	_player.volume_db = -10.0
	add_child(_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_gen = AudioStreamGenerator.new()
	_bgm_gen.mix_rate = 22050.0
	_bgm_gen.buffer_length = 0.35
	_bgm_player.stream = _bgm_gen
	_bgm_player.volume_db = -19.5
	add_child(_bgm_player)
	_bgm_player.play()
	_bgm_playback = _bgm_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _exit_tree() -> void:
	_shutdown_audio()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_shutdown_audio()


func _shutdown_audio() -> void:
	_playback = null
	_bgm_playback = null
	if _bgm_player != null:
		if _bgm_player.playing:
			_bgm_player.stop()
		_bgm_player.stream = null
	if _player != null:
		if _player.playing:
			_player.stop()
		_player.stream = null


func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless" or _bgm_player == null:
		return
	if muted or bgm_muted:
		if _bgm_player.playing:
			_bgm_player.stop()
		return
	if not _bgm_player.playing:
		_bgm_player.play()
		_bgm_playback = _bgm_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _bgm_playback == null:
		_bgm_playback = _bgm_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _bgm_playback == null:
		return
	_fill_bgm_buffer()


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
		_bgm_step_idx = 0
		_bgm_step_t = 0.0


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
	return muted


func toggle_bgm() -> bool:
	bgm_muted = not bgm_muted
	return bgm_muted


func play_sfx(kind: String) -> void:
	if muted or _player == null or DisplayServer.get_name() == "headless":
		return
	if not _player.playing:
		_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _playback == null:
		return
	match kind:
		"click":
			_emit_tones([[660.0, 0.035, 0.25]])
		"cash":
			_emit_tones([[784.0, 0.055, 0.30], [1046.5, 0.085, 0.32]])
		"fanfare":
			_emit_tones([[523.25, 0.06, 0.28], [659.25, 0.06, 0.28], [783.99, 0.06, 0.30], [1046.5, 0.10, 0.32]])
		"advance":
			_emit_tones([[440.0, 0.045, 0.22], [587.33, 0.06, 0.24]])
		"alert":
			_emit_tones([[330.0, 0.07, 0.30], [261.63, 0.09, 0.28]])


func _emit_tones(notes: Array) -> void:
	var sr: float = _gen.mix_rate
	for note in notes:
		var freq: float = float(note[0])
		var dur: float = float(note[1])
		var amp: float = float(note[2])
		var frames: int = mini(int(sr * dur), _playback.get_frames_available())
		for i in range(frames):
			var t: float = float(i) / sr
			var env: float = clampf(1.0 - (float(i) / float(maxi(1, frames))), 0.0, 1.0)
			var sample: float = sin(TAU * freq * t) * amp * env
			_playback.push_frame(Vector2(sample, sample))


func _fill_bgm_buffer() -> void:
	var avail: int = _bgm_playback.get_frames_available()
	if avail <= 0:
		return
	var to_fill: int = mini(avail, 1024)
	var sr: float = _bgm_gen.mix_rate
	var dt: float = 1.0 / sr
	var theme_cfg: Dictionary = ERA_THEMES.get(current_era, ERA_THEMES["1980s"])
	var step_dur: float = float(theme_cfg["step_dur"])
	var wave: String = String(theme_cfg["wave"])
	var mel_arr: Array = theme_cfg["melody"]
	var bass_arr: Array = theme_cfg["bass"]
	var mel_len: int = mel_arr.size()

	for _i in range(to_fill):
		var m_freq: float = float(mel_arr[_bgm_step_idx % mel_len])
		var b_freq: float = float(bass_arr[_bgm_step_idx % mel_len])
		var frac: float = clampf(_bgm_step_t / step_dur, 0.0, 1.0)
		var env: float = minf(frac * 18.0, 1.0) * pow(1.0 - frac, 1.25)

		_bgm_phase = fmod(_bgm_phase + m_freq * dt, 1.0)
		_bgm_bass_phase = fmod(_bgm_bass_phase + b_freq * dt, 1.0)
		_bgm_pad_phase = fmod(_bgm_pad_phase + (b_freq * 1.5) * dt, 1.0)

		var lead: float = 0.0
		match wave:
			"epiano":
				lead = (sin(TAU * _bgm_phase) * 0.72 + sin(TAU * _bgm_phase * 2.0) * 0.22 + sin(TAU * _bgm_phase * 3.0) * 0.06) * env
			"retro_fm":
				var tri: float = 4.0 * absf(_bgm_phase - 0.5) - 1.0
				lead = (tri * 0.65 + sin(TAU * _bgm_phase * 2.0) * 0.35) * env
			"urban_pulse":
				var pulse: float = 0.6 if _bgm_phase < 0.35 else -0.6
				lead = (sin(TAU * _bgm_phase) * 0.70 + pulse * 0.30) * env
			_:
				lead = (sin(TAU * _bgm_phase) * 0.65 + sin(TAU * _bgm_phase * 1.5) * 0.20 + sin(TAU * _bgm_phase * 2.0) * 0.15) * (env * 0.85 + 0.15)

		var bass: float = sin(TAU * _bgm_bass_phase) * 0.24
		var pad: float = sin(TAU * _bgm_pad_phase) * 0.09
		var mix_l: float = clampf(lead * 0.32 + bass + pad, -0.75, 0.75)
		var mix_r: float = clampf(lead * 0.29 + bass + pad * 1.15, -0.75, 0.75)
		_bgm_playback.push_frame(Vector2(mix_l, mix_r))

		_bgm_step_t += dt
		if _bgm_step_t >= step_dur:
			_bgm_step_t -= step_dur
			_bgm_step_idx = (_bgm_step_idx + 1) % mel_len
