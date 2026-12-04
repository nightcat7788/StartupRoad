class_name AudioSynth
extends Node

# 零外部音频文件依赖、零每帧 CPU 占用的全内存 16-bit PCM AudioStreamWAV 商业大亨双通道音效与 4 时代自适应 BGM 引擎
const SAMPLE_RATE: int = 22050
const SETTINGS_PATH: String = "user://zgc_v2_settings.cfg"

var muted: bool = false
var sfx_muted: bool = false
var bgm_muted: bool = false
var bgm_volume: float = 0.80
var sfx_volume: float = 0.85
var auto_save_enabled: bool = true
var fullscreen_enabled: bool = false
var current_era: String = "1980s"
var _loaded_bgm_era: String = ""

var _sfx_players: Array = []
var _sfx_cursor: int = 0
var _bgm_player: AudioStreamPlayer = null
var _bgm_duck_tween: Tween = null
var _sfx_cache: Dictionary = {}
var _bgm_cache: Dictionary = {}
var _bgm_tasks: Dictionary = {}
var _shutting_down: bool = false
var _sfx_rng: RandomNumberGenerator = RandomNumberGenerator.new()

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
	load_settings()
	_sfx_rng.randomize()
	for _i in range(2):
		var sp: AudioStreamPlayer = AudioStreamPlayer.new()
		sp.volume_db = _effective_sfx_db(false)
		add_child(sp)
		_sfx_players.append(sp)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = _effective_bgm_db()
	add_child(_bgm_player)
	_sync_bgm_playback()


func load_settings(cfg_path: String = SETTINGS_PATH) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(cfg_path) != OK:
		return
	bgm_muted = bool(cfg.get_value("audio", "bgm_muted", false))
	sfx_muted = bool(cfg.get_value("audio", "sfx_muted", false))
	bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", 0.80)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	auto_save_enabled = bool(cfg.get_value("gameplay", "auto_save_enabled", true))
	fullscreen_enabled = bool(cfg.get_value("display", "fullscreen", false))
	if DisplayServer.get_name() != "headless":
		_apply_window_mode()


func save_settings(cfg_path: String = SETTINGS_PATH) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "bgm_muted", bgm_muted)
	cfg.set_value("audio", "sfx_muted", sfx_muted)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("gameplay", "auto_save_enabled", auto_save_enabled)
	cfg.set_value("display", "fullscreen", fullscreen_enabled)
	cfg.save(cfg_path)


func _effective_bgm_db() -> float:
	if bgm_volume <= 0.005:
		return -80.0
	return GameFeelConfig.BGM_BASE_DB + linear_to_db(bgm_volume / 0.80)


func _effective_sfx_db(is_hover: bool) -> float:
	if sfx_volume <= 0.005:
		return -80.0
	return GameFeelConfig.SFX_BASE_DB + linear_to_db(sfx_volume / 0.85) - (6.0 if is_hover else 0.0)


func set_bgm_volume(v: float) -> void:
	bgm_volume = clampf(v, 0.0, 1.0)
	if _bgm_player != null:
		_bgm_player.volume_db = _effective_bgm_db()
	if DisplayServer.get_name() != "headless":
		save_settings()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	if DisplayServer.get_name() != "headless":
		save_settings()


func set_auto_save(enabled: bool) -> void:
	auto_save_enabled = enabled
	if DisplayServer.get_name() != "headless":
		save_settings()


func set_fullscreen(enabled: bool) -> void:
	fullscreen_enabled = enabled
	if DisplayServer.get_name() != "headless":
		_apply_window_mode()
		save_settings()


func _apply_window_mode() -> void:
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func _exit_tree() -> void:
	_shutdown_audio()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_shutdown_audio()


func _shutdown_audio() -> void:
	_shutting_down = true
	for era_k in _bgm_tasks.keys():
		var tid: int = int(_bgm_tasks[era_k])
		if tid >= 0:
			WorkerThreadPool.wait_for_task_completion(tid)
	_bgm_tasks.clear()
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	for sp in _sfx_players:
		var p: AudioStreamPlayer = sp
		if p != null:
			p.stop()
			p.stream = null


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


func toggle_sfx() -> bool:
	sfx_muted = not sfx_muted
	if DisplayServer.get_name() != "headless":
		save_settings()
	return sfx_muted


func toggle_bgm() -> bool:
	bgm_muted = not bgm_muted
	_sync_bgm_playback()
	if DisplayServer.get_name() != "headless":
		save_settings()
	return bgm_muted


func play_sfx(kind: String) -> void:
	if muted or sfx_muted or _sfx_players.is_empty() or DisplayServer.get_name() == "headless":
		return
	var stream: AudioStreamWAV = _get_sfx_wav(kind)
	if stream == null:
		return
	var sp: AudioStreamPlayer = _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor += 1
	sp.stream = stream
	# 轻度音高随机扰动让高频点击/结算听感自然不机械
	if kind in ["click", "cash", "advance", "hover"]:
		sp.pitch_scale = 1.0 + _sfx_rng.randf_range(-GameFeelConfig.SFX_PITCH_JITTER, GameFeelConfig.SFX_PITCH_JITTER)
	else:
		sp.pitch_scale = 1.0
	sp.volume_db = _effective_sfx_db(kind == "hover")
	sp.play()
	# 重磅喜讯/解锁/警报时动态压低 BGM（Ducking -5.5dB），确保提示音清脆突出
	if kind in ["fanfare", "unlock", "alert"]:
		_duck_bgm()


func _duck_bgm() -> void:
	if _bgm_player == null or not _bgm_player.playing:
		return
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	_bgm_player.volume_db = _effective_bgm_db() - 5.5
	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.tween_interval(GameFeelConfig.BGM_DUCK_HOLD_SEC)
	_bgm_duck_tween.tween_property(_bgm_player, "volume_db", _effective_bgm_db(), GameFeelConfig.BGM_DUCK_RESTORE_SEC)


func _sync_bgm_playback(force_switch: bool = false) -> void:
	if DisplayServer.get_name() == "headless" or _bgm_player == null or _shutting_down:
		return
	if muted or bgm_muted:
		if _bgm_player.playing:
			_bgm_player.stop()
		return
	if force_switch or _bgm_player.stream == null or _loaded_bgm_era != current_era:
		if _bgm_cache.has(current_era):
			_bgm_player.stream = _bgm_cache[current_era]
			_loaded_bgm_era = current_era
			_bgm_player.play()
		else:
			_request_bgm_async(current_era)
	elif not _bgm_player.playing:
		_bgm_player.play()


func _request_bgm_async(era_key: String) -> void:
	if _shutting_down or _bgm_cache.has(era_key) or _bgm_tasks.has(era_key):
		return
	var tid: int = WorkerThreadPool.add_task(func() -> void:
		var wav: AudioStreamWAV = _build_bgm_wav(era_key)
		call_deferred("_on_bgm_ready", era_key, wav)
	)
	_bgm_tasks[era_key] = tid


func _on_bgm_ready(era_key: String, wav: AudioStreamWAV) -> void:
	if _bgm_tasks.has(era_key):
		var tid: int = int(_bgm_tasks[era_key])
		_bgm_tasks.erase(era_key)
		if tid >= 0:
			WorkerThreadPool.wait_for_task_completion(tid)
	if _shutting_down or wav == null:
		return
	_bgm_cache[era_key] = wav
	if not muted and not bgm_muted and _bgm_player != null and current_era == era_key and _loaded_bgm_era != era_key:
		_bgm_player.stream = wav
		_loaded_bgm_era = era_key
		_bgm_player.play()


func _get_sfx_wav(kind: String) -> AudioStreamWAV:
	if _sfx_cache.has(kind):
		return _sfx_cache[kind]
	var notes: Array = []
	match kind:
		"click":
			notes = [[680.0, 0.032, 0.26]]
		"hover":
			notes = [[920.0, 0.018, 0.14]]
		"cash":
			notes = [[784.0, 0.050, 0.30], [1046.5, 0.090, 0.34]]
		"unlock":
			notes = [[523.25, 0.055, 0.28], [659.25, 0.055, 0.30], [783.99, 0.055, 0.32], [987.77, 0.065, 0.32], [1174.66, 0.14, 0.36]]
		"fanfare":
			notes = [[523.25, 0.06, 0.30], [659.25, 0.06, 0.30], [783.99, 0.06, 0.32], [1046.5, 0.12, 0.35]]
		"advance":
			notes = [[440.0, 0.042, 0.24], [587.33, 0.065, 0.27]]
		"alert":
			notes = [[330.0, 0.07, 0.32], [261.63, 0.095, 0.30]]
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
			var frac: float = float(i) / float(frames)
			var env: float = minf(frac * 24.0, 1.0) * pow(1.0 - frac, 1.35)
			# 叠加基频 + 柔和二次/三次泛音，告别生硬单调正弦滴答
			var wave_v: float = sin(TAU * freq * t) * 0.76 + sin(TAU * freq * 2.0 * t) * 0.18 + sin(TAU * freq * 3.0 * t) * 0.06
			var s: int = clampi(int(round(wave_v * amp * env * 32767.0)), -32768, 32767)
			pcm.encode_s16(write_idx * 2, s)
			write_idx += 1

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	_sfx_cache[kind] = wav
	return wav


func _build_bgm_wav(era_key: String) -> AudioStreamWAV:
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
	return wav
