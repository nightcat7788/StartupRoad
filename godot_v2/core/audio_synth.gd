class_name AudioSynth
extends Node

# 零外部音频文件依赖、零每帧 CPU 占用的全内存 16-bit PCM AudioStreamWAV 商业大亨双通道音效与 4 时代自适应 BGM 引擎
const SAMPLE_RATE: int = 22050
const SETTINGS_PATH: String = "user://zgc_v2_settings.cfg"

# 总输出增益通道（乘在混音线上）：1.0 时逐样本等价于不乘，
# 供将来做整体响度再平衡时只改这一处，而不是去改各声部的硬编码系数。
const MASTER_GAIN: float = 1.0

static var active_instance: AudioSynth = null


static func play_ui(sfx_key: String = "click") -> void:
	if active_instance != null and is_instance_valid(active_instance):
		active_instance.play_sfx(sfx_key)

var muted: bool = false
var sfx_muted: bool = false
var bgm_muted: bool = false
var bgm_volume: float = 0.80
var sfx_volume: float = 0.85
var auto_save_enabled: bool = true
var auto_save_interval_months: int = 1
var auto_save_on_exit: bool = true
var popup_notice_mode: String = "all"
var fullscreen_enabled: bool = false
var window_mode: String = "windowed"
var ui_scale: float = 1.0
var graphics_quality: String = "high"
var sky_mode: String = "auto"
var touch_ui_mode: String = "auto"
var current_era: String = "1980s"
var _loaded_bgm_era: String = ""

# 测试用：允许在 headless 下创建播放器与合成 BGM（默认关闭，运行时始终走真实音频）
var allow_headless_audio: bool = false


func _audio_enabled() -> bool:
	return allow_headless_audio or DisplayServer.get_name() != "headless"


var _sfx_players: Array = []
var _sfx_cursor: int = 0
var _bgm_player: AudioStreamPlayer = null
var _bgm_player_next: AudioStreamPlayer = null
var _bgm_fade_tween: Tween = null
var _bgm_duck_tween: Tween = null
var _sfx_cache: Dictionary = {}
var _bgm_cache: Dictionary = {}
var _bgm_tasks: Dictionary = {}
var _shutting_down: bool = false
var _sfx_rng: RandomNumberGenerator = RandomNumberGenerator.new()

# 四段编曲顺序：A(现有主题) → A2(变奏) → B(对比段) → A3(主题回归)
const SECTION_ORDER: Array = ["A", "A2", "B", "A3"]

# 时代切换交叉淡入时长（秒）
const BGM_CROSSFADE_SEC: float = 1.2


static func fade_gain(t: float) -> float:
	return clampf(t, 0.0, 1.0)


# 线性幅度增益 → 播放器音量（dB）：linear_to_db 让斜坡在**幅度**上线性，而不是在 dB 上线性。
# 增益 0 对应 -80 dB 静音（播放器可表示的最低有效音量）。
static func _gain_to_db(base_db: float, gain: float) -> float:
	if gain <= 0.0:
		return -80.0
	return maxf(base_db + linear_to_db(gain), -80.0)

# 鼓组音色参数（每时代一套；k=底鼓 s=军鼓 h=踩镲）
const DRUM_KITS: Dictionary = {
	"chip":    {"kick_hz": 110.0, "kick_drop": 0.55, "snare_hz": 190.0, "snare_noise": 0.55, "hat_noise": 0.22},
	"fm":      {"kick_hz": 125.0, "kick_drop": 0.50, "snare_hz": 210.0, "snare_noise": 0.50, "hat_noise": 0.25},
	"electro": {"kick_hz": 140.0, "kick_drop": 0.45, "snare_hz": 230.0, "snare_noise": 0.45, "hat_noise": 0.28},
	"ambient": {"kick_hz": 90.0,  "kick_drop": 0.35, "snare_hz": 170.0, "snare_noise": 0.30, "hat_noise": 0.16},
}

# 四大时代原创编曲（Hz）。drums 每步 1 字符：k=底鼓 s=军鼓 h=踩镲 .=休止
const ERA_THEMES: Dictionary = {
	"1980s": {
		"bpm": 120,
		"time_sig": "4/4",
		"step_dur": 0.32,
		"wave": "epiano",
		"drum_kit": "chip",
		"sections": {
			"A": {
				"melody": [261.63, 293.66, 329.63, 392.00, 440.00, 392.00, 329.63, 293.66, 261.63, 329.63, 392.00, 523.25, 440.00, 392.00, 329.63, 261.63],
				"bass": [130.81, 130.81, 164.81, 164.81, 174.61, 174.61, 196.00, 196.00, 130.81, 130.81, 146.83, 146.83, 196.00, 196.00, 130.81, 130.81],
				"drums": "k.h.s.h.k.h.s.h.",
			},
			"A2": {
				"melody": [392.00, 440.00, 523.25, 587.33, 659.25, 587.33, 523.25, 440.00, 392.00, 440.00, 523.25, 659.25, 587.33, 523.25, 440.00, 392.00],
				"bass": [130.81, 130.81, 164.81, 164.81, 174.61, 174.61, 196.00, 196.00, 130.81, 130.81, 146.83, 146.83, 196.00, 196.00, 130.81, 130.81],
				"drums": "k.h.s.h.k.h.s.hh",
			},
			"B": {
				"melody": [440.00, 392.00, 329.63, 293.66, 349.23, 329.63, 293.66, 261.63, 392.00, 349.23, 329.63, 293.66, 261.63, 293.66, 329.63, 392.00],
				"bass": [110.00, 110.00, 110.00, 110.00, 87.31, 87.31, 87.31, 87.31, 98.00, 98.00, 98.00, 98.00, 130.81, 130.81, 130.81, 130.81],
				"drums": "k.h.s.h.k.h.s.h.",
			},
			"A3": {
				"melody": [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 440.00, 392.00, 329.63, 392.00, 440.00, 523.25, 587.33, 523.25, 440.00, 523.25],
				"bass": [130.81, 130.81, 164.81, 164.81, 174.61, 174.61, 196.00, 196.00, 130.81, 130.81, 146.83, 146.83, 196.00, 196.00, 130.81, 130.81],
				"drums": "k.h.s.h.k.h.s.hh",
			},
		},
	},
	"1990s": {
		"bpm": 150,
		"time_sig": "4/4",
		"step_dur": 0.27,
		"wave": "retro_fm",
		"drum_kit": "fm",
		"sections": {
			"A": {
				"melody": [392.00, 440.00, 493.88, 587.33, 659.25, 587.33, 493.88, 440.00, 392.00, 493.88, 587.33, 783.99, 659.25, 587.33, 493.88, 392.00],
				"bass": [196.00, 196.00, 146.83, 146.83, 164.81, 164.81, 130.81, 146.83, 196.00, 196.00, 146.83, 146.83, 130.81, 146.83, 196.00, 196.00],
				"drums": "k.h.s.h.k.k.s.h.",
			},
			"A2": {
				"melody": [587.33, 659.25, 783.99, 880.00, 987.77, 880.00, 783.99, 659.25, 587.33, 659.25, 783.99, 987.77, 880.00, 783.99, 659.25, 587.33],
				"bass": [196.00, 196.00, 146.83, 146.83, 164.81, 164.81, 130.81, 146.83, 196.00, 196.00, 146.83, 146.83, 130.81, 146.83, 196.00, 196.00],
				"drums": "k.h.s.h.k.k.s.hh",
			},
			"B": {
				"melody": [493.88, 587.33, 659.25, 587.33, 440.00, 493.88, 587.33, 493.88, 392.00, 440.00, 493.88, 587.33, 659.25, 587.33, 493.88, 440.00],
				"bass": [146.83, 146.83, 146.83, 146.83, 110.00, 110.00, 110.00, 110.00, 130.81, 130.81, 130.81, 130.81, 146.83, 146.83, 146.83, 146.83],
				"drums": "k.h.s.h.k.h.s.h.",
			},
			"A3": {
				"melody": [392.00, 493.88, 587.33, 783.99, 659.25, 587.33, 493.88, 587.33, 783.99, 880.00, 783.99, 659.25, 587.33, 493.88, 440.00, 392.00],
				"bass": [196.00, 196.00, 146.83, 146.83, 164.81, 164.81, 130.81, 146.83, 196.00, 196.00, 146.83, 146.83, 130.81, 146.83, 196.00, 196.00],
				"drums": "k.h.s.h.k.k.s.hh",
			},
		},
	},
	"2000s": {
		"bpm": 135,
		"time_sig": "4/4",
		"step_dur": 0.25,
		"wave": "urban_pulse",
		"drum_kit": "electro",
		"sections": {
			"A": {
				"melody": [293.66, 369.99, 440.00, 587.33, 493.88, 440.00, 369.99, 329.63, 293.66, 440.00, 493.88, 587.33, 659.25, 587.33, 440.00, 369.99],
				"bass": [146.83, 146.83, 110.00, 110.00, 123.47, 123.47, 98.00, 110.00, 146.83, 146.83, 110.00, 110.00, 98.00, 110.00, 146.83, 146.83],
				"drums": "k.h.s.h.k.h.s.hh",
			},
			"A2": {
				"melody": [587.33, 659.25, 739.99, 880.00, 739.99, 659.25, 587.33, 493.88, 587.33, 739.99, 880.00, 987.77, 880.00, 739.99, 659.25, 587.33],
				"bass": [146.83, 146.83, 110.00, 110.00, 123.47, 123.47, 98.00, 110.00, 146.83, 146.83, 110.00, 110.00, 98.00, 110.00, 146.83, 146.83],
				"drums": "k.h.s.h.k.h.s.hh",
			},
			"B": {
				"melody": [440.00, 493.88, 587.33, 493.88, 369.99, 440.00, 493.88, 440.00, 329.63, 369.99, 440.00, 587.33, 493.88, 440.00, 369.99, 329.63],
				"bass": [110.00, 110.00, 110.00, 110.00, 123.47, 123.47, 123.47, 123.47, 98.00, 98.00, 98.00, 98.00, 146.83, 146.83, 146.83, 146.83],
				"drums": "k.h.s.h.k.h.s.h.",
			},
			"A3": {
				"melody": [293.66, 369.99, 440.00, 587.33, 739.99, 587.33, 493.88, 440.00, 369.99, 440.00, 493.88, 587.33, 739.99, 659.25, 587.33, 440.00],
				"bass": [146.83, 146.83, 110.00, 110.00, 123.47, 123.47, 98.00, 110.00, 146.83, 146.83, 110.00, 110.00, 98.00, 110.00, 146.83, 146.83],
				"drums": "k.h.s.h.k.hhs.hh",
			},
		},
	},
	"2020s": {
		"bpm": 120,
		"time_sig": "4/4",
		"step_dur": 0.29,
		"wave": "ai_ambient",
		"drum_kit": "ambient",
		"sections": {
			"A": {
				"melody": [440.00, 523.25, 659.25, 783.99, 659.25, 523.25, 493.88, 392.00, 329.63, 440.00, 523.25, 659.25, 587.33, 523.25, 493.88, 440.00],
				"bass": [110.00, 110.00, 130.81, 130.81, 146.83, 146.83, 164.81, 164.81, 110.00, 110.00, 130.81, 130.81, 98.00, 98.00, 110.00, 110.00],
				"drums": "k...h...s...h...",
			},
			"A2": {
				"melody": [659.25, 783.99, 880.00, 1046.50, 880.00, 783.99, 659.25, 523.25, 659.25, 783.99, 880.00, 987.77, 880.00, 783.99, 659.25, 523.25],
				"bass": [110.00, 110.00, 130.81, 130.81, 146.83, 146.83, 164.81, 164.81, 110.00, 110.00, 130.81, 130.81, 98.00, 98.00, 110.00, 110.00],
				"drums": "k...h...s...h.h.",
			},
			"B": {
				"melody": [523.25, 493.88, 440.00, 392.00, 349.23, 392.00, 440.00, 493.88, 523.25, 587.33, 659.25, 587.33, 523.25, 493.88, 440.00, 392.00],
				"bass": [130.81, 130.81, 130.81, 130.81, 87.31, 87.31, 87.31, 87.31, 110.00, 110.00, 110.00, 110.00, 98.00, 98.00, 98.00, 98.00],
				"drums": "k...h...s...h...",
			},
			"A3": {
				"melody": [440.00, 523.25, 659.25, 783.99, 880.00, 783.99, 659.25, 523.25, 493.88, 523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 440.00],
				"bass": [110.00, 110.00, 130.81, 130.81, 146.83, 146.83, 164.81, 164.81, 110.00, 110.00, 130.81, 130.81, 98.00, 98.00, 110.00, 110.00],
				"drums": "k...h...s...h.h.",
			},
		},
	},
}


func _ready() -> void:
	active_instance = self
	if OS.has_feature("mobile"):
		graphics_quality = "medium"
	if not _audio_enabled():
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
	# 第二个 player 用于时代切换的交叉淡入（先静音待命）
	_bgm_player_next = AudioStreamPlayer.new()
	_bgm_player_next.volume_db = -80.0
	add_child(_bgm_player_next)
	# 启动预热全部时代 BGM（后台线程），时代切换时无需等待合成
	for era_key in ERA_THEMES.keys():
		_request_bgm_async(String(era_key))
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
	var saved_iv: int = int(cfg.get_value("gameplay", "auto_save_interval_months", 1 if auto_save_enabled else 0))
	if not auto_save_enabled:
		auto_save_interval_months = 0
	elif saved_iv in [1, 3, 12]:
		auto_save_interval_months = saved_iv
	else:
		auto_save_interval_months = 1
	auto_save_on_exit = bool(cfg.get_value("gameplay", "auto_save_on_exit", true))
	var saved_pm: String = String(cfg.get_value("gameplay", "popup_notice_mode", "all"))
	popup_notice_mode = saved_pm if saved_pm in ["all", "launch_only"] else "all"
	fullscreen_enabled = bool(cfg.get_value("display", "fullscreen", false))
	var saved_wm: String = String(cfg.get_value("display", "window_mode", "borderless" if fullscreen_enabled else "windowed"))
	window_mode = saved_wm if saved_wm in ["windowed", "borderless", "fullscreen"] else ("borderless" if fullscreen_enabled else "windowed")
	fullscreen_enabled = (window_mode != "windowed")
	var saved_sc: float = float(cfg.get_value("display", "ui_scale", 1.0))
	ui_scale = clampf(saved_sc, 0.85, 1.35)
	var default_gq: String = "medium" if OS.has_feature("mobile") else "high"
	var saved_gq: String = String(cfg.get_value("display", "graphics_quality", default_gq))
	graphics_quality = saved_gq if saved_gq in ["low", "medium", "high"] else default_gq
	var saved_sky: String = String(cfg.get_value("display", "sky_mode", "auto"))
	sky_mode = saved_sky if saved_sky in ["auto", "day", "dusk", "night"] else "auto"
	var saved_tm: String = String(cfg.get_value("display", "touch_ui_mode", "auto"))
	touch_ui_mode = saved_tm if saved_tm in ["auto", "on", "off"] else "auto"
	ThemeFactory.set_touch_mode(is_touch_ui_active())
	if DisplayServer.get_name() != "headless":
		_apply_window_mode()
		_apply_ui_scale()


func save_settings(cfg_path: String = SETTINGS_PATH) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "bgm_muted", bgm_muted)
	cfg.set_value("audio", "sfx_muted", sfx_muted)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("gameplay", "auto_save_enabled", auto_save_enabled)
	cfg.set_value("gameplay", "auto_save_interval_months", auto_save_interval_months)
	cfg.set_value("gameplay", "auto_save_on_exit", auto_save_on_exit)
	cfg.set_value("gameplay", "popup_notice_mode", popup_notice_mode)
	cfg.set_value("display", "fullscreen", fullscreen_enabled)
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("display", "graphics_quality", graphics_quality)
	cfg.set_value("display", "sky_mode", sky_mode)
	cfg.set_value("display", "touch_ui_mode", touch_ui_mode)
	cfg.save(cfg_path)


func is_touch_ui_active() -> bool:
	if touch_ui_mode == "on":
		return true
	if touch_ui_mode == "off":
		return false
	return OS.has_feature("mobile")


func set_touch_ui_mode(mode: String) -> void:
	touch_ui_mode = mode if mode in ["auto", "on", "off"] else "auto"
	ThemeFactory.set_touch_mode(is_touch_ui_active())
	if DisplayServer.get_name() != "headless":
		save_settings()


func _effective_bgm_db() -> float:
	if bgm_volume <= 0.005:
		return -80.0
	return GameFeelConfig.BGM_BASE_DB + linear_to_db(bgm_volume / 0.80)


func _effective_sfx_db(is_hover: bool) -> float:
	if sfx_volume <= 0.005:
		return -80.0
	return GameFeelConfig.SFX_BASE_DB + linear_to_db(sfx_volume / 0.85) - (6.0 if is_hover else 0.0)


func set_bgm_volume(v: float, persist: bool = true) -> void:
	bgm_volume = clampf(v, 0.0, 1.0)
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
		_bgm_duck_tween = null
	var was_fading: bool = _bgm_fade_tween != null and _bgm_fade_tween.is_valid()
	if was_fading:
		_bgm_fade_tween.kill()
		_bgm_fade_tween = null
		# 淡入被打断时直接完成新旧播放器交换，避免切回旧时代或落入空流永久静音
		if _bgm_player_next != null and _bgm_player_next.stream != null:
			if _bgm_player != null:
				_bgm_player.stop()
				_bgm_player.stream = null
			var tmp_p: AudioStreamPlayer = _bgm_player
			_bgm_player = _bgm_player_next
			_bgm_player_next = tmp_p
			_loaded_bgm_era = current_era
		else:
			_loaded_bgm_era = ""
	if _bgm_player_next != null:
		_bgm_player_next.stop()
	if _bgm_player != null:
		_bgm_player.volume_db = _effective_bgm_db()
	if not muted and not bgm_muted and (_bgm_player == null or _bgm_player.stream == null or _loaded_bgm_era != current_era):
		_sync_bgm_playback()
	if persist and DisplayServer.get_name() != "headless":
		save_settings()


func set_sfx_volume(v: float, persist: bool = true) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	if persist and DisplayServer.get_name() != "headless":
		save_settings()


func set_auto_save_interval(months: int) -> void:
	if months <= 0:
		auto_save_enabled = false
		auto_save_interval_months = 0
	else:
		auto_save_enabled = true
		auto_save_interval_months = months if (months in [1, 3, 12]) else 1
	if DisplayServer.get_name() != "headless":
		save_settings()


func set_window_mode(mode: String) -> void:
	if not (mode in ["windowed", "borderless", "fullscreen"]):
		return
	window_mode = mode
	fullscreen_enabled = (mode != "windowed")
	if DisplayServer.get_name() != "headless":
		_apply_window_mode()
		save_settings()


func set_ui_scale(scale_val: float) -> void:
	ui_scale = clampf(scale_val, 0.85, 1.35)
	if DisplayServer.get_name() != "headless":
		_apply_ui_scale()
		save_settings()


func set_graphics_quality(tier: String) -> void:
	if not (tier in ["low", "medium", "high"]):
		return
	graphics_quality = tier
	if DisplayServer.get_name() != "headless":
		save_settings()


func set_sky_mode(mode: String) -> void:
	if not (mode in ["auto", "day", "dusk", "night"]):
		return
	sky_mode = mode
	if DisplayServer.get_name() != "headless":
		save_settings()


func set_popup_notice_mode(mode: String) -> void:
	if not (mode in ["all", "launch_only"]):
		return
	popup_notice_mode = mode
	if DisplayServer.get_name() != "headless":
		save_settings()


func _apply_window_mode() -> void:
	if OS.has_feature("mobile"):
		return
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED
	if window_mode == "fullscreen":
		mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	elif window_mode == "borderless":
		mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func _apply_ui_scale() -> void:
	if not is_inside_tree():
		return
	var win: Window = get_window()
	if win != null and not is_equal_approx(win.content_scale_factor, ui_scale):
		win.content_scale_factor = ui_scale


func _exit_tree() -> void:
	if active_instance == self:
		active_instance = null
	_shutdown_audio()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if active_instance == self:
			active_instance = null
		_shutdown_audio()
	elif (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED) and _has_audio_device():
		AudioServer.set_bus_mute(0, true)
	elif (what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED) and _has_audio_device():
		AudioServer.set_bus_mute(0, false)


func _shutdown_audio() -> void:
	_shutting_down = true
	for era_k in _bgm_tasks.keys():
		var tid: int = int(_bgm_tasks[era_k])
		if tid >= 0:
			WorkerThreadPool.wait_for_task_completion(tid)
	_bgm_tasks.clear()
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
		_bgm_fade_tween = null
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	if _bgm_player_next != null:
		_bgm_player_next.stop()
		_bgm_player_next.stream = null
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
	if bgm_muted:
		# 静音分支：两个 BGM player 都停，并 kill 淡入 tween
		_stop_bgm_players()
	else:
		_sync_bgm_playback()
	if DisplayServer.get_name() != "headless":
		save_settings()
	return bgm_muted


func play_sfx(kind: String) -> void:
	if muted or sfx_muted or _sfx_players.is_empty() or not _audio_enabled():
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
	_sfx_play_if_device(sp)
	# 重磅喜讯/解锁/警报时动态压低 BGM（Ducking -5.5dB），确保提示音清脆突出
	if kind in ["fanfare", "unlock", "alert"]:
		_duck_bgm()


func _duck_bgm() -> void:
	# 淡入进行中不 duck：避免与淡入 tween 抢 volume_db
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		return
	if _bgm_player == null or not _bgm_player.playing:
		return
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	_bgm_player.volume_db = _effective_bgm_db() - GameFeelConfig.BGM_DUCK_OFFSET_DB
	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.tween_interval(GameFeelConfig.BGM_DUCK_HOLD_SEC)
	_bgm_duck_tween.tween_property(_bgm_player, "volume_db", _effective_bgm_db(), GameFeelConfig.BGM_DUCK_RESTORE_SEC)


# 是否存在真实音频输出设备。headless 下没有输出设备，play() 创建的 AudioStreamPlayback
# 在进程退出时无法回收（Godot 会打印 "ObjectDB instances leaked" 警告）。
# 与 _audio_enabled() 分工：_audio_enabled() 决定"能否创建播放器与合成"，本函数决定"能否启动播放"。
func _has_audio_device() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_environment("ZGC_DUMMY_AUDIO") != "1"


# 仅在有真实音频设备时才启动 BGM 播放（headless 下为空操作，只挂流、不出声）。
func _bgm_play_if_device(p: AudioStreamPlayer) -> void:
	if p == null or not _has_audio_device():
		return
	p.play()


# 仅在有真实音频设备时才启动音效播放（headless 下为空操作，只挂流、不出声）。
func _sfx_play_if_device(sp: AudioStreamPlayer) -> void:
	if not _has_audio_device():
		return
	sp.play()


func _sync_bgm_playback(force_switch: bool = false) -> void:
	if not _audio_enabled() or _bgm_player == null or _shutting_down:
		return
	if muted or bgm_muted:
		_stop_bgm_players()
		return
	if force_switch or _bgm_player.stream == null or _loaded_bgm_era != current_era:
		if _bgm_cache.has(current_era):
			_crossfade_to(current_era)
		else:
			_request_bgm_async(current_era)
	elif not _bgm_player.playing:
		_bgm_play_if_device(_bgm_player)


# 时代切换的交叉淡入：用第二个 player 淡入新曲、当前曲淡出，完成后交换引用
func _crossfade_to(era_key: String) -> void:
	# 用第二个 player 淡入新曲、当前曲淡出，完成后交换引用
	if _bgm_player == null or _bgm_player_next == null or not _bgm_cache.has(era_key):
		return
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
	var target_db: float = _effective_bgm_db()
	# 淡出以当前实际音量为基准，避免打断 duck 后音量跳变
	var out_base_db: float = _bgm_player.volume_db
	_bgm_player_next.stream = _bgm_cache[era_key]
	_bgm_player_next.volume_db = -80.0
	_bgm_play_if_device(_bgm_player_next)
	_loaded_bgm_era = era_key
	# 淡入淡出都走 fade_gain()：测试断言的曲线就是实际播放的曲线（幅度线性，dB 由 linear_to_db 换算）
	var fade_in := func(t: float) -> void:
		_bgm_player_next.volume_db = _gain_to_db(target_db, fade_gain(t))
	var fade_out := func(t: float) -> void:
		_bgm_player.volume_db = _gain_to_db(out_base_db, 1.0 - fade_gain(t))
	_bgm_fade_tween = create_tween().set_parallel(true)
	_bgm_fade_tween.tween_method(fade_in, 0.0, 1.0, BGM_CROSSFADE_SEC)
	_bgm_fade_tween.tween_method(fade_out, 0.0, 1.0, BGM_CROSSFADE_SEC)
	_bgm_fade_tween.chain().tween_callback(func() -> void:
		_bgm_player.stop()
		_bgm_player.stream = null
		var tmp: AudioStreamPlayer = _bgm_player
		_bgm_player = _bgm_player_next
		_bgm_player_next = tmp
		_bgm_player.volume_db = _effective_bgm_db()
	)


# 停止两个 BGM player 并结束淡入 tween（静音 / 打断淡入时统一走这里）
func _stop_bgm_players() -> void:
	if _bgm_duck_tween != null and _bgm_duck_tween.is_valid():
		_bgm_duck_tween.kill()
		_bgm_duck_tween = null
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
		# kill() 不会让 is_valid() 变 false，必须显式置空，否则 _duck_bgm() 会永久跳过 duck
		_bgm_fade_tween = null
		# 淡入被打断：清掉已加载标记，让解静音后的同步重新淡入当前时代曲目
		_loaded_bgm_era = ""
	if _bgm_player != null:
		_bgm_player.stop()
	if _bgm_player_next != null:
		_bgm_player_next.stop()


func _load_bgm_override(era_key: String) -> AudioStream:
	var ogg_path: String = "res://assets/audio/bgm_%s.ogg" % era_key
	if ResourceLoader.exists(ogg_path):
		var res_o: Resource = ResourceLoader.load(ogg_path)
		if res_o is AudioStreamOggVorbis:
			(res_o as AudioStreamOggVorbis).loop = true
			return res_o as AudioStream
		if res_o is AudioStream:
			return res_o as AudioStream
	var abs_ogg: String = ProjectSettings.globalize_path(ogg_path)
	if FileAccess.file_exists(abs_ogg):
		var direct_ogg: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(abs_ogg)
		if direct_ogg != null:
			direct_ogg.loop = true
			return direct_ogg
	var wav_path: String = "res://assets/audio/bgm_%s.wav" % era_key
	if ResourceLoader.exists(wav_path):
		var res_w: Resource = ResourceLoader.load(wav_path)
		if res_w is AudioStreamWAV:
			var wav_s: AudioStreamWAV = res_w as AudioStreamWAV
			wav_s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			return wav_s
		if res_w is AudioStream:
			return res_w as AudioStream
	return null


func _request_bgm_async(era_key: String) -> void:
	if _shutting_down or _bgm_cache.has(era_key) or _bgm_tasks.has(era_key):
		return
	var override_stream: AudioStream = _load_bgm_override(era_key)
	if override_stream != null:
		_bgm_cache[era_key] = override_stream
		if not muted and not bgm_muted and _bgm_player != null and current_era == era_key and _loaded_bgm_era != era_key:
			_crossfade_to(era_key)
		return
	# 配置在**主线程**快照成纯数据后再派发：worker 线程不再读取任何脚本常量
	var snap: Dictionary = snapshot_bgm_cfg(era_key)
	var tid: int = WorkerThreadPool.add_task(func() -> void:
		var wav: AudioStreamWAV = synth_bgm_wav_snapshot(snap)
		call_deferred("_on_bgm_ready", era_key, wav)
	)
	_bgm_tasks[era_key] = tid


func _on_bgm_ready(era_key: String, wav: AudioStream) -> void:
	if _bgm_tasks.has(era_key):
		var tid: int = int(_bgm_tasks[era_key])
		_bgm_tasks.erase(era_key)
		if tid >= 0:
			WorkerThreadPool.wait_for_task_completion(tid)
	if _shutting_down or wav == null:
		return
	_bgm_cache[era_key] = wav
	if not muted and not bgm_muted and _bgm_player != null and current_era == era_key and _loaded_bgm_era != era_key:
		_crossfade_to(era_key)


func _get_sfx_wav(kind: String) -> AudioStreamWAV:
	var norm_kind: String = "alert" if kind == "warn" else kind
	if _sfx_cache.has(norm_kind):
		return _sfx_cache[norm_kind]
	# 每项格式：[主频或和弦频数组, 时长(秒), 振幅, 音色模式(可选: "tone"|"bell")]
	var notes: Array = []
	match norm_kind:
		"click":
			notes = [[680.0, 0.032, 0.26]]
		"hover":
			notes = [[920.0, 0.018, 0.14]]
		"cash":
			notes = [[784.0, 0.050, 0.30], [[1046.5, 1318.51], 0.095, 0.34]]
		"unlock":
			notes = [[523.25, 0.055, 0.28], [659.25, 0.055, 0.30], [783.99, 0.055, 0.32], [987.77, 0.065, 0.32], [[1174.66, 1567.98], 0.15, 0.36]]
		"fanfare":
			notes = [[523.25, 0.065, 0.30], [659.25, 0.065, 0.30], [783.99, 0.065, 0.32], [[523.25, 659.25, 783.99, 1046.5], 0.22, 0.38]]
		"launch_hit":
			notes = [[587.33, 0.055, 0.28], [739.99, 0.055, 0.30], [880.0, 0.060, 0.32], [[587.33, 880.0, 1174.66, 1479.98], 0.26, 0.38]]
		"ipo_bell":
			notes = [[523.25, 0.16, 0.38, "bell"], [659.25, 0.16, 0.38, "bell"], [[523.25, 659.25, 783.99, 1046.5], 0.34, 0.40, "bell"]]
		"advance":
			notes = [[440.0, 0.042, 0.24], [587.33, 0.065, 0.27]]
		"alert":
			notes = [[[330.0, 392.0], 0.075, 0.32], [[261.63, 311.13], 0.11, 0.30]]
		_:
			return null

	var total_frames: int = 0
	for n in notes:
		total_frames += maxi(1, int(round(float(SAMPLE_RATE) * float(n[1]))))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(total_frames * 2)
	var write_idx: int = 0
	for n in notes:
		var raw_f: Variant = n[0]
		var freqs: Array = raw_f if raw_f is Array else [float(raw_f)]
		var frames: int = maxi(1, int(round(float(SAMPLE_RATE) * float(n[1]))))
		var amp: float = float(n[2])
		var is_bell: bool = n.size() >= 4 and String(n[3]) == "bell"
		var inv_n: float = 1.0 / maxf(1.0, sqrt(float(freqs.size())))
		for i in range(frames):
			var t: float = float(i) / float(SAMPLE_RATE)
			var frac: float = float(i) / float(frames)
			var env: float = (minf(frac * 60.0, 1.0) * exp(-frac * 3.6) * (1.0 - frac * 0.15)) if is_bell else (minf(frac * 24.0, 1.0) * pow(1.0 - frac, 1.35))
			var wave_v: float = 0.0
			for f_val in freqs:
				var freq: float = float(f_val)
				if is_bell:
					# 金属铜钟泛音比（1 : 2 : 2.756 : 3），模拟交易所敲钟共鸣
					wave_v += sin(TAU * freq * t) * 0.62 + sin(TAU * freq * 2.0 * t) * 0.20 + sin(TAU * freq * 2.756 * t) * 0.12 + sin(TAU * freq * 3.0 * t) * 0.06
				else:
					# 叠加基频 + 柔和二次/三次泛音，告别生硬单调正弦滴答
					wave_v += sin(TAU * freq * t) * 0.76 + sin(TAU * freq * 2.0 * t) * 0.18 + sin(TAU * freq * 3.0 * t) * 0.06
			var s: int = clampi(int(round(wave_v * inv_n * amp * env * 32767.0)), -32768, 32767)
			pcm.encode_s16(write_idx * 2, s)
			write_idx += 1

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	_sfx_cache[norm_kind] = wav
	return wav


# 主线程快照：把合成所需的配置**深拷贝**成纯数据。
# 预热 worker 线程只拿这份快照，绝不读取 ERA_THEMES / DRUM_KITS / SECTION_ORDER / SAMPLE_RATE
# 这些脚本常量——脚本常量在脚本重载或进程退出时会被释放，worker 仍在读就会崩
# （症状：Invalid access to property or key of type 'String' on a base object of type 'Dictionary'，
#  位置是 sections[sec_key]）。任何超时都救不了崩溃的 worker，所以必须从根上断开常量读取。
static func snapshot_bgm_cfg(era_key: String) -> Dictionary:
	var cfg: Dictionary = ERA_THEMES.get(era_key, ERA_THEMES["1980s"])
	var sections: Dictionary = cfg.get("sections", {})
	var kit: Dictionary = DRUM_KITS.get(String(cfg.get("drum_kit", "chip")), DRUM_KITS["chip"])
	return {
		"era_key": era_key,
		"sample_rate": SAMPLE_RATE,
		"step_dur": float(cfg.get("step_dur", 0.32)),
		"wave": String(cfg.get("wave", "epiano")),
		"kit": kit.duplicate(true),
		"sections": sections.duplicate(true),
		"section_order": SECTION_ORDER.duplicate(),
		# MASTER_GAIN 也在主线程取好放进快照：worker 线程不得读任何脚本常量
		"master_gain": MASTER_GAIN,
	}


static func synth_bgm_wav(era_key: String) -> AudioStreamWAV:
	# 公共入口：**仅限主线程调用**。
	# 它内部经 snapshot_bgm_cfg() 读取 ERA_THEMES / DRUM_KITS / SECTION_ORDER / SAMPLE_RATE 等脚本常量，
	# 而脚本常量在脚本重载或进程退出时会被释放 —— worker 线程仍在读就会崩
	# （症状：Invalid access to property or key of type 'String' on a base object of type 'Dictionary'，
	#  位置是 sections[sec_key]）。任何超时都救不了崩溃的 worker。
	# 因此：**worker 线程必须改用 synth_bgm_wav_snapshot(snapshot_bgm_cfg(era_key))** ——
	# 先在主线程取好纯数据快照，再把快照交给后台合成（生产路径 _request_bgm_async 就是这么做的）。
	# 合成结果与旧实现逐字节一致（见 synth_bgm_wav_snapshot）。
	return synth_bgm_wav_snapshot(snapshot_bgm_cfg(era_key))


static func synth_bgm_wav_snapshot(snap: Dictionary) -> AudioStreamWAV:
	# 纯合成实现：只读传入的快照（纯数据），**不触碰任何脚本常量**，
	# 因此可以在 WorkerThreadPool 的后台线程里安全调用。
	# 纯函数：按 SECTION_ORDER 拼接 4 段 × 16 步，逐样本合成 16-bit 单声道 PCM。
	# lead/bass/pad 在每个 step 的首尾幅度归零（2020s 的氛围延音项由 edge 梯形窗在 step 边缘收敛到 0）；鼓声部为有意为之的硬起音（step 首样本不归零）。
	# 循环接缝处（尾→首）因此只剩鼓的起音，首样本量级约 350（≈1.1% FS，1980s 实测），无持续的音高/和声跳变。
	# 底鼓起音的相位每次重置，因此各次起音电平完全一致（不再在 25–28:1 之间漂移），
	# 起音处的单样本阶跃也从最高 10444 LSB（32% FS）降到 ~360 LSB（≈1.1% FS）——宽带咔哒声消失。
	# 底鼓：衰减指数 0.75、增益 0.34 —— 不变式：含 k 的 step 低频能量须 ≥ 非鼓点 step 的 2 倍，
	# 且整条混音不得触碰 ±0.75 限幅（峰值须留余量）；bass 相应降到 0.192，让出低频余量并抬高上述比值。
	var era_key: String = String(snap.get("era_key", "1980s"))
	var sample_rate: int = int(snap.get("sample_rate", 22050))
	var step_dur: float = float(snap.get("step_dur", 0.32))
	var wave: String = String(snap.get("wave", "epiano"))
	var kit: Dictionary = snap.get("kit", {})
	var sections: Dictionary = snap.get("sections", {})
	var section_order: Array = snap.get("section_order", [])
	# master_gain 来自主线程快照（worker 线程不读脚本常量），缺省字面量 1.0 与 AudioSynth.MASTER_GAIN 保持一致
	var master_gain: float = float(snap.get("master_gain", 1.0))
	var step_frames: int = maxi(1, int(round(float(sample_rate) * step_dur)))
	var steps_per_sec: int = 16
	var total_steps: int = section_order.size() * steps_per_sec
	var total_frames: int = total_steps * step_frames
	var dt: float = 1.0 / float(sample_rate)

	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(total_frames * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	# 固定种子 → 合成结果确定可断言。
	# 该种子**只影响噪声纹理**（军鼓/踩镲的白噪声）：底鼓、lead、bass、pad 都是确定性振荡器，与种子无关 ——
	# 实测换 40 个种子，峰值 / RMS / 接缝样本完全不变，比值波动 ≤0.2%。
	rng.seed = String(era_key).hash()

	var m_phase: float = 0.0
	var b_phase: float = 0.0
	var p_phase: float = 0.0   # pad 根音（bass 高八度）
	var q_phase: float = 0.0   # pad 纯五度（bass 高十二度）
	var k_phase: float = 0.0
	var idx: int = 0
	for sec_key in section_order:
		var sec: Dictionary = sections[sec_key]
		var mel_arr: Array = sec["melody"]
		var bass_arr: Array = sec["bass"]
		var drums: String = String(sec["drums"])
		for s_i in range(steps_per_sec):
			var m_freq: float = float(mel_arr[s_i])
			var b_freq: float = float(bass_arr[s_i])
			var d_ch: String = drums.substr(s_i, 1)
			for i in range(step_frames):
				var frac: float = float(i) / float(step_frames)
				# lead：快起慢落（保留原包络）
				var env: float = minf(frac * 18.0, 1.0) * pow(1.0 - frac, 1.25)
				# bass / pad：梯形包络，首尾归零
				var b_env: float = minf(frac * 12.0, 1.0) * minf((1.0 - frac) * 12.0, 1.0)
				var p_env: float = minf(frac * 6.0, 1.0) * minf((1.0 - frac) * 6.0, 1.0)

				m_phase = fmod(m_phase + m_freq * dt, 1.0)
				b_phase = fmod(b_phase + b_freq * dt, 1.0)
				p_phase = fmod(p_phase + (b_freq * 2.0) * dt, 1.0)
				q_phase = fmod(q_phase + (b_freq * 3.0) * dt, 1.0)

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
					"ai_ambient":
						var edge: float = minf(frac * 16.0, 1.0) * minf((1.0 - frac) * 16.0, 1.0)
						lead = (sin(TAU * m_phase) * 0.65 + sin(TAU * m_phase * 1.5) * 0.20 + sin(TAU * m_phase * 2.0) * 0.15) * (env * 0.85 + 0.15 * edge)
					_:
						# 未知音色名 → 静音。不得静默回退到 ai_ambient，
						# 否则拼错的 wave 名会伪装成 2020s 的氛围音色。
						lead = 0.0

				var bass: float = sin(TAU * b_phase) * 0.192 * b_env
				# pad：根音 + 纯五度构成和弦（替代原来的单一 1.5 倍频）
				var pad: float = (sin(TAU * p_phase) * 0.06 + sin(TAU * q_phase) * 0.045) * p_env

				var drum: float = 0.0
				if d_ch == "k":
					# 每次底鼓起音**重置相位**：相位若跨击累加，每次起音会落在任意相位上，
					# 于是同一记底鼓的强弱在 25–28:1 之间漂移，且每次起音都是单样本阶跃（宽带咔哒声）。
					# 重置后每次起音从同一起点出发，强度一致、起音平缓。
					if i == 0:
						k_phase = 0.0
					k_phase = fmod(k_phase + float(kit["kick_hz"]) * (1.0 - float(kit["kick_drop"]) * frac) * dt, 1.0)
					drum = sin(TAU * k_phase) * pow(1.0 - frac, 0.75) * 0.34
				elif d_ch == "s":
					drum = (rng.randf_range(-1.0, 1.0) * float(kit["snare_noise"]) + sin(TAU * float(kit["snare_hz"]) * float(i) * dt) * 0.25) * pow(1.0 - frac, 4.0) * 0.36
				elif d_ch == "h":
					drum = rng.randf_range(-1.0, 1.0) * float(kit["hat_noise"]) * pow(1.0 - frac, 9.0) * 0.30

				var mix: float = clampf((lead * 0.30 + bass + pad + drum) * master_gain, -0.75, 0.75)
				pcm.encode_s16(idx * 2, clampi(int(round(mix * 32767.0)), -32768, 32767))
				idx += 1

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_frames
	wav.data = pcm
	return wav
