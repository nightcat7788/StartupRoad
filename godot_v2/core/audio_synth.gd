class_name AudioSynth
extends Node

signal graphics_quality_selected(tier: String)

# 零外部音频文件依赖、零每帧 CPU 占用的全内存 16-bit PCM AudioStreamWAV 商业大亨双通道音效与 5 时代自适应 BGM 引擎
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
var auto_save_interval_months: int = 3
var auto_save_on_exit: bool = true
var popup_notice_mode: String = "all"
var fullscreen_enabled: bool = false
var window_mode: String = "windowed"
var ui_scale: float = 1.0
# 仅保存用户选择，临时降档不随音量、帧率等设置写回。
var graphics_quality: String = "high"
var _temporary_quality := ""
var frame_limit: int = 60
var sky_mode: String = "auto"
var touch_ui_mode: String = "auto"
var _native_touch_seen := false
var current_era: String = "1980s"
var _loaded_bgm_era: String = ""
var _next_bgm_era: String = ""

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
const SFX_KEYS: Array = [
	"click", "hover", "cash", "unlock", "fanfare",
	"launch_hit", "ipo_bell", "advance", "alert",
	"stamp", "paper", "build", "spark", "gavel", "toast",
	"era_shift", "era_shift_1993", "era_shift_2003", "era_shift_2014",
	"era_headline", "std_war_horn", "overseas_bell",
]
const SFX_PEAK_CEILING: float = 0.92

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
	"cloud":   {"kick_hz": 118.0, "kick_drop": 0.48, "snare_hz": 220.0, "snare_noise": 0.40, "hat_noise": 0.24},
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
	"2010s": {
		"bpm": 128,
		"time_sig": "4/4",
		"step_dur": 0.24,
		"wave": "cloud_pluck",
		"drum_kit": "cloud",
		"sections": {
			"A": {
				"melody": [349.23, 440.00, 523.25, 659.25, 587.33, 523.25, 440.00, 392.00, 349.23, 440.00, 523.25, 698.46, 659.25, 587.33, 523.25, 440.00],
				"bass": [174.61, 174.61, 130.81, 130.81, 146.83, 146.83, 116.54, 130.81, 174.61, 174.61, 130.81, 130.81, 116.54, 130.81, 174.61, 174.61],
				"drums": "k.h.s.h.k.h.s.hh",
			},
			"A2": {
				"melody": [523.25, 587.33, 698.46, 783.99, 880.00, 783.99, 698.46, 587.33, 523.25, 659.25, 698.46, 880.00, 783.99, 698.46, 659.25, 523.25],
				"bass": [174.61, 174.61, 130.81, 130.81, 146.83, 146.83, 116.54, 130.81, 174.61, 174.61, 130.81, 130.81, 116.54, 130.81, 174.61, 174.61],
				"drums": "k.h.s.h.k.hhs.hh",
			},
			"B": {
				"melody": [440.00, 523.25, 587.33, 523.25, 466.16, 440.00, 392.00, 349.23, 392.00, 440.00, 523.25, 587.33, 659.25, 587.33, 523.25, 440.00],
				"bass": [146.83, 146.83, 146.83, 146.83, 116.54, 116.54, 116.54, 116.54, 130.81, 130.81, 130.81, 130.81, 174.61, 174.61, 174.61, 174.61],
				"drums": "k.h.s.h.k.h.s.h.",
			},
			"A3": {
				"melody": [349.23, 440.00, 523.25, 698.46, 783.99, 698.46, 659.25, 587.33, 523.25, 587.33, 698.46, 880.00, 783.99, 698.46, 587.33, 523.25],
				"bass": [174.61, 174.61, 130.81, 130.81, 146.83, 146.83, 116.54, 130.81, 174.61, 174.61, 130.81, 130.81, 116.54, 130.81, 174.61, 174.61],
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
	if is_mobile_platform():
		graphics_quality = "medium"
	if not _audio_enabled():
		return
	load_settings()
	if is_mobile_platform() and DisplayServer.get_name() != "headless":
		# 展开、收起可能在同一帧连发尺寸通知。等待窗口完成本次布局后再读物理尺寸。
		get_window().size_changed.connect(_apply_ui_scale, CONNECT_DEFERRED)
	_sfx_rng.randomize()
	for _i in range(4):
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
	# 只请求当前时代。跨时代淡出时，旧曲由正在播放的播放器持有。
	_sync_bgm_playback()


func load_settings(cfg_path: String = SETTINGS_PATH) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(cfg_path) == OK:
		_temporary_quality = ""
		bgm_muted = bool(cfg.get_value("audio", "bgm_muted", false))
		sfx_muted = bool(cfg.get_value("audio", "sfx_muted", false))
		bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", 0.80)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
		auto_save_enabled = bool(cfg.get_value("gameplay", "auto_save_enabled", true))
		var saved_iv: int = int(cfg.get_value("gameplay", "auto_save_interval_months", 3 if auto_save_enabled else 0))
		if not auto_save_enabled:
			auto_save_interval_months = 0
		elif saved_iv in [1, 3, 12]:
			auto_save_interval_months = saved_iv
		else:
			auto_save_interval_months = 3
		auto_save_on_exit = bool(cfg.get_value("gameplay", "auto_save_on_exit", true))
		var saved_pm: String = String(cfg.get_value("gameplay", "popup_notice_mode", "all"))
		popup_notice_mode = saved_pm if saved_pm in ["all", "launch_only"] else "all"
		fullscreen_enabled = bool(cfg.get_value("display", "fullscreen", false))
		var saved_wm: String = String(cfg.get_value("display", "window_mode", "borderless" if fullscreen_enabled else "windowed"))
		window_mode = saved_wm if saved_wm in ["windowed", "borderless", "fullscreen"] else ("borderless" if fullscreen_enabled else "windowed")
		fullscreen_enabled = (window_mode != "windowed")
		var saved_sc: float = float(cfg.get_value("display", "ui_scale", 1.0))
		ui_scale = clampf(saved_sc, 0.85, 1.35)
		var default_gq: String = "medium" if is_mobile_platform() else "high"
		var saved_gq: String = String(cfg.get_value("display", "graphics_quality", default_gq))
		graphics_quality = saved_gq if saved_gq in ["low", "medium", "high"] else default_gq
		var saved_limit := int(cfg.get_value("display", "frame_limit", 60))
		frame_limit = saved_limit if saved_limit in [30, 60, 120] else 60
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
	cfg.set_value("display", "frame_limit", frame_limit)
	cfg.set_value("display", "sky_mode", sky_mode)
	cfg.set_value("display", "touch_ui_mode", touch_ui_mode)
	var tmp_cfg: String = cfg_path + ".tmp"
	if cfg.save(tmp_cfg) == OK:
		if not GameState._atomic_replace_file(tmp_cfg, cfg_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg))
			cfg.save(cfg_path)
	else:
		cfg.save(cfg_path)


static func is_mobile_platform() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.get_name() in ["Android", "iOS"]


func is_touch_ui_active() -> bool:
	if touch_ui_mode == "on":
		return true
	if touch_ui_mode == "off":
		return false
	return is_mobile_platform() or _native_touch_seen or DisplayServer.is_touchscreen_available()


# 只记本次运行的真实手指输入。模拟鼠标和窗口尺寸不改变用户的布局偏好。
func observe_touch(event: InputEventScreenTouch) -> bool:
	if _native_touch_seen or event.device == -1 or not event.pressed or event.canceled:
		return false
	_native_touch_seen = true
	return touch_ui_mode == "auto" and not ThemeFactory.touch_mode_active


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
			_loaded_bgm_era = _next_bgm_era
		else:
			_loaded_bgm_era = ""
		_next_bgm_era = ""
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
		auto_save_interval_months = months if (months in [1, 3, 12]) else 3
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


func set_frame_limit(fps: int) -> void:
	if fps not in [30, 60, 120]:
		return
	frame_limit = fps
	if DisplayServer.get_name() != "headless":
		save_settings()


func effective_graphics_quality() -> String:
	return graphics_quality if _temporary_quality.is_empty() else _temporary_quality


func set_temporary_quality(tier: String) -> void:
	if tier in ["medium", "low"]:
		_temporary_quality = tier


func set_graphics_quality(tier: String) -> void:
	if not (tier in ["low", "medium", "high"]):
		return
	graphics_quality = tier
	_temporary_quality = ""
	graphics_quality_selected.emit(tier)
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
	if is_mobile_platform():
		return
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED
	if window_mode == "fullscreen":
		mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	elif window_mode == "borderless":
		mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


static func recommended_mobile_ui_scale(dpi: int, base_scale: float = 1.0, window_size := Vector2i.ZERO) -> float:
	if not is_equal_approx(base_scale, 1.0):
		return clampf(base_scale, 0.85, 1.35)
	var phone_scale := 1.15 if dpi <= 0 else clampf(snappedf(float(dpi) / 280.0, 0.05), 1.10, 1.25)
	if window_size.x <= 0 or window_size.y <= 0:
		return phone_scale
	# expand 已按宽度铺满接近方形的内屏，额外按 DPI 放大会挤掉面板空间。
	# 按实际窗口比例过渡到普通横屏手机倍率，画布缩放不影响判定。
	var aspect := float(window_size.x) / window_size.y
	return snappedf(lerpf(1.0, phone_scale, smoothstep(1.54, 16.0 / 9.0, aspect)), 0.05)


func _apply_ui_scale() -> void:
	if not is_inside_tree():
		return
	var win: Window = get_window()
	if win == null:
		return
	var eff_scale: float = ui_scale
	if is_mobile_platform() and DisplayServer.get_name() != "headless":
		eff_scale = recommended_mobile_ui_scale(DisplayServer.screen_get_dpi(), ui_scale, win.size)
	if not is_equal_approx(win.content_scale_factor, eff_scale):
		win.content_scale_factor = eff_scale


func _exit_tree() -> void:
	if active_instance == self:
		active_instance = null
	_shutdown_audio()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_mobile_platform() and is_node_ready():
		_apply_ui_scale.call_deferred()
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
	# 五时代自适应配乐（1984 / 1993 / 2003 / 2014 / 2020）
	var next_era: String = "1980s"
	if year >= 2020:
		next_era = "2020s"
	elif year >= 2014:
		next_era = "2010s"
	elif year >= 2003:
		next_era = "2000s"
	elif year >= 1993:
		next_era = "1990s"
	if next_era != current_era:
		current_era = next_era
		_bgm_cache.clear()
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
	var norm_kind: String = "alert" if kind == "warn" else kind
	var stream: AudioStream = _get_sfx_stream(norm_kind)
	if stream == null:
		return
	var sp: AudioStreamPlayer = _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor += 1
	sp.stream = stream
	# 轻度音高随机扰动让高频点击/拟物落印听感自然不机械
	if norm_kind in ["click", "cash", "advance", "hover", "paper", "stamp", "build", "spark"]:
		sp.pitch_scale = 1.0 + _sfx_rng.randf_range(-GameFeelConfig.SFX_PITCH_JITTER, GameFeelConfig.SFX_PITCH_JITTER)
	else:
		sp.pitch_scale = 1.0
	sp.volume_db = _effective_sfx_db(norm_kind == "hover")
	_sfx_play_if_device(sp)
	# 重磅喜讯/解锁/警报/敲锤/敲钟/时代跃迁/号外/标准之战/出海时动态压低 BGM（Ducking -5.5dB），确保提示音清脆突出
	if norm_kind in ["fanfare", "unlock", "alert", "ipo_bell", "launch_hit", "gavel", "era_shift", "era_shift_1993", "era_shift_2003", "era_shift_2014", "era_headline", "std_war_horn", "overseas_bell"]:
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
	_next_bgm_era = era_key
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
		_next_bgm_era = ""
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
	if _shutting_down or wav == null or era_key != current_era:
		return
	_bgm_cache[era_key] = wav
	if not muted and not bgm_muted and _bgm_player != null and current_era == era_key and _loaded_bgm_era != era_key:
		_crossfade_to(era_key)


func _load_sfx_override(norm_kind: String) -> AudioStream:
	var wav_path: String = "res://assets/audio/sfx_%s.wav" % norm_kind
	if ResourceLoader.exists(wav_path):
		var res_w: Resource = ResourceLoader.load(wav_path)
		if res_w is AudioStreamWAV:
			var wav_s: AudioStreamWAV = res_w as AudioStreamWAV
			wav_s.loop_mode = AudioStreamWAV.LOOP_DISABLED
			return wav_s
		if res_w is AudioStream:
			return res_w as AudioStream
	var ogg_path: String = "res://assets/audio/sfx_%s.ogg" % norm_kind
	if ResourceLoader.exists(ogg_path):
		var res_o: Resource = ResourceLoader.load(ogg_path)
		if res_o is AudioStreamOggVorbis:
			(res_o as AudioStreamOggVorbis).loop = false
			return res_o as AudioStream
		if res_o is AudioStream:
			return res_o as AudioStream
	var abs_ogg: String = ProjectSettings.globalize_path(ogg_path)
	if FileAccess.file_exists(abs_ogg):
		var direct_ogg: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(abs_ogg)
		if direct_ogg != null:
			direct_ogg.loop = false
			return direct_ogg
	return null


func _get_sfx_stream(kind: String) -> AudioStream:
	var norm_kind: String = "alert" if kind == "warn" else kind
	if _sfx_cache.has(norm_kind):
		return _sfx_cache[norm_kind] as AudioStream
	if not (norm_kind in SFX_KEYS):
		return null
	var override_s: AudioStream = _load_sfx_override(norm_kind)
	if override_s != null:
		_sfx_cache[norm_kind] = override_s
		return override_s
	var wav: AudioStreamWAV = _synth_sfx_wav(norm_kind)
	if wav != null:
		_sfx_cache[norm_kind] = wav
	return wav


static func _sfx_mix_modal(buf: Array[float], start_s: float, dur_s: float, partials: Array, amp: float, attack_s: float, decay_rate: float, pitch_drop: float = 0.0, drop_rate: float = 35.0) -> void:
	var sr: float = float(SAMPLE_RATE)
	var i0: int = clampi(int(round(start_s * sr)), 0, buf.size())
	var count: int = mini(buf.size() - i0, maxi(1, int(round(dur_s * sr))))
	if count <= 0 or partials.is_empty():
		return
	var tail_frames: int = mini(count, maxi(1, int(round(0.004 * sr))))
	var att_s: float = maxf(0.0005, attack_s)
	for i in range(count):
		var t: float = float(i) / sr
		var att: float = minf(1.0, t / att_s)
		var tail: float = 1.0 if i < count - tail_frames else float(count - i) / float(tail_frames)
		var env: float = att * exp(-t * decay_rate) * tail
		var phase_shift: float = 0.0
		if absf(pitch_drop) > 0.0001:
			phase_shift = pitch_drop * (1.0 - exp(-t * drop_rate)) / maxf(1.0, drop_rate)
		var val: float = 0.0
		for p_v in partials:
			var p: Array = p_v as Array
			var freq: float = float(p[0])
			var w: float = float(p[1])
			var d_mul: float = float(p[2]) if p.size() >= 3 else 1.0
			var p_env: float = exp(-t * decay_rate * maxf(0.0, d_mul - 1.0)) if d_mul > 1.0 else 1.0
			val += sin(TAU * freq * (t + phase_shift)) * w * p_env
		buf[i0 + i] += val * amp * env


static func _sfx_mix_noise(buf: Array[float], start_s: float, dur_s: float, amp: float, hp_hz: float, lp_hz: float, attack_s: float, decay_rate: float, rng: RandomNumberGenerator, shimmer_hz: float = 0.0) -> void:
	var sr: float = float(SAMPLE_RATE)
	var i0: int = clampi(int(round(start_s * sr)), 0, buf.size())
	var count: int = mini(buf.size() - i0, maxi(1, int(round(dur_s * sr))))
	if count <= 0:
		return
	var lp_a: float = clampf(TAU * lp_hz / (TAU * lp_hz + sr), 0.001, 0.999)
	var hp_a: float = clampf(sr / (TAU * hp_hz + sr), 0.001, 0.999)
	var lp_state: float = 0.0
	var hp_state: float = 0.0
	var prev_in: float = 0.0
	var tail_frames: int = mini(count, maxi(1, int(round(0.004 * sr))))
	var att_s: float = maxf(0.0005, attack_s)
	for i in range(count):
		var t: float = float(i) / sr
		var x: float = rng.randf_range(-1.0, 1.0)
		hp_state = hp_a * (hp_state + x - prev_in)
		prev_in = x
		lp_state += lp_a * (hp_state - lp_state)
		var att: float = minf(1.0, t / att_s)
		var tail: float = 1.0 if i < count - tail_frames else float(count - i) / float(tail_frames)
		var mod_v: float = (0.72 + 0.28 * sin(TAU * shimmer_hz * t)) if shimmer_hz > 0.0 else 1.0
		var env: float = att * exp(-t * decay_rate) * tail * mod_v
		buf[i0 + i] += lp_state * amp * env


static func _sfx_mix_bell(buf: Array[float], start_s: float, dur_s: float, base_freq: float, amp: float, brightness: float = 1.0, decay_rate: float = 5.0) -> void:
	var partials: Array = [
		[base_freq, 0.50, 1.0],
		[base_freq + 1.1, 0.14, 1.15],
		[base_freq * 2.0, 0.20 * brightness, 1.45],
		[base_freq * 2.756, 0.12 * brightness, 1.85],
		[base_freq * 3.0, 0.08 * brightness, 2.1],
		[base_freq * 4.07, 0.05 * brightness, 2.7],
	]
	_sfx_mix_modal(buf, start_s, dur_s, partials, amp, 0.0018, decay_rate)


static func _synth_sfx_wav(norm_kind: String) -> AudioStreamWAV:
	var dur_map: Dictionary = {
		"click": 0.045,
		"hover": 0.028,
		"cash": 0.25,
		"unlock": 0.44,
		"fanfare": 0.50,
		"launch_hit": 0.54,
		"ipo_bell": 0.86,
		"advance": 0.19,
		"alert": 0.27,
		"stamp": 0.18,
		"paper": 0.18,
		"build": 0.28,
		"spark": 0.24,
		"gavel": 0.32,
		"toast": 0.25,
		"era_shift": 0.92,
		"era_shift_1993": 0.96,
		"era_shift_2003": 0.98,
		"era_shift_2014": 1.05,
		"era_headline": 0.36,
		"std_war_horn": 0.48,
		"overseas_bell": 0.46,
	}
	if not dur_map.has(norm_kind):
		return null
	var total_dur: float = float(dur_map[norm_kind])
	var total_frames: int = maxi(1, int(round(float(SAMPLE_RATE) * total_dur)))
	var buf: Array[float] = []
	buf.resize(total_frames)
	buf.fill(0.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(norm_kind.hash()) ^ 1597463007

	match norm_kind:
		"click":
			# 温润机械键帽咔嗒：瞬态微冲击 + PBT/木质腔体共振 + 轻回弹
			_sfx_mix_noise(buf, 0.0, 0.012, 0.55, 1800.0, 6500.0, 0.0005, 190.0, rng)
			_sfx_mix_modal(buf, 0.0, 0.036, [[430.0, 0.52, 1.0], [980.0, 0.32, 1.5], [1920.0, 0.16, 2.2]], 0.42, 0.0008, 72.0, 0.18, 95.0)
			_sfx_mix_modal(buf, 0.013, 0.018, [[1460.0, 0.65, 1.0], [2680.0, 0.35, 1.6]], 0.12, 0.001, 120.0)
		"hover":
			# 极轻纸面摩擦：高通柔噪擦纸 + 极轻空气感共鸣
			_sfx_mix_noise(buf, 0.0, 0.026, 0.34, 2400.0, 5600.0, 0.004, 85.0, rng)
			_sfx_mix_modal(buf, 0.002, 0.020, [[1120.0, 0.7, 1.0], [2240.0, 0.3, 1.6]], 0.08, 0.003, 95.0)
		"cash":
			# 收银机弹簧叮铃 + 双硬币轻碰
			_sfx_mix_noise(buf, 0.0, 0.025, 0.40, 900.0, 4200.0, 0.0008, 120.0, rng)
			_sfx_mix_modal(buf, 0.0, 0.045, [[285.0, 0.65, 1.0], [640.0, 0.35, 1.6]], 0.28, 0.001, 58.0, 0.15, 70.0)
			_sfx_mix_bell(buf, 0.022, 0.09, 2640.0, 0.30, 1.1, 24.0)
			_sfx_mix_bell(buf, 0.066, 0.10, 3135.96, 0.28, 1.15, 22.0)
			_sfx_mix_bell(buf, 0.095, 0.15, 1567.98, 0.36, 1.0, 11.5)
			_sfx_mix_bell(buf, 0.102, 0.14, 2093.0, 0.24, 0.9, 13.0)
		"advance":
			# 账本翻页 + 轻稳落印
			_sfx_mix_noise(buf, 0.0, 0.095, 0.38, 1200.0, 4600.0, 0.012, 26.0, rng, 28.0)
			_sfx_mix_modal(buf, 0.082, 0.085, [[185.0, 0.58, 1.0], [390.0, 0.28, 1.6], [760.0, 0.14, 2.2]], 0.34, 0.002, 30.0, 0.22, 55.0)
			_sfx_mix_modal(buf, 0.092, 0.095, [[440.0, 0.48, 1.0], [587.33, 0.52, 1.1]], 0.22, 0.004, 18.0)
		"alert":
			# 低沉木槌双敲（警示感而不刺耳）
			_sfx_mix_noise(buf, 0.0, 0.018, 0.44, 650.0, 3200.0, 0.0008, 135.0, rng)
			_sfx_mix_modal(buf, 0.0, 0.11, [[295.0, 0.54, 1.0], [610.0, 0.30, 1.6], [1140.0, 0.16, 2.3]], 0.50, 0.0012, 24.0, 0.16, 65.0)
			_sfx_mix_noise(buf, 0.115, 0.018, 0.46, 580.0, 2900.0, 0.0008, 135.0, rng)
			_sfx_mix_modal(buf, 0.115, 0.145, [[235.0, 0.54, 1.0], [495.0, 0.28, 1.6], [940.0, 0.18, 2.2]], 0.52, 0.0012, 20.0, 0.18, 60.0)
		"unlock":
			# 里程碑解锁：温润马林巴敲击琶音 + 清脆铜铃收尾
			var u_notes: Array = [[0.0, 523.25], [0.055, 659.25], [0.110, 783.99], [0.165, 987.77]]
			for un_v in u_notes:
				var un: Array = un_v as Array
				var ut: float = float(un[0])
				var uf: float = float(un[1])
				_sfx_mix_noise(buf, ut, 0.012, 0.22, 1600.0, 5400.0, 0.0006, 170.0, rng)
				_sfx_mix_modal(buf, ut, 0.11, [[uf, 0.68, 1.0], [uf * 2.0, 0.22, 1.6], [uf * 3.0, 0.10, 2.4]], 0.34, 0.0015, 18.0)
			_sfx_mix_bell(buf, 0.225, 0.21, 1174.66, 0.36, 1.0, 9.5)
			_sfx_mix_bell(buf, 0.232, 0.20, 1567.98, 0.30, 0.95, 10.5)
		"fanfare":
			# 喜报铜管三连推进 + 明亮大三和弦收束
			var f_steps: Array = [[0.0, 523.25], [0.065, 659.25], [0.130, 783.99]]
			for fs_v in f_steps:
				var fs: Array = fs_v as Array
				var ft: float = float(fs[0])
				var ff: float = float(fs[1])
				_sfx_mix_noise(buf, ft, 0.016, 0.18, 1200.0, 4400.0, 0.001, 120.0, rng)
				_sfx_mix_modal(buf, ft, 0.11, [[ff, 0.62, 1.0], [ff * 2.0, 0.26, 1.3], [ff * 3.0, 0.12, 1.8]], 0.34, 0.004, 14.0)
			for cf_v in [523.25, 659.25, 783.99, 1046.50]:
				var cf: float = float(cf_v)
				_sfx_mix_modal(buf, 0.195, 0.295, [[cf, 0.60, 1.0], [cf * 2.0, 0.25, 1.35], [cf * 3.0, 0.15, 1.9]], 0.24, 0.006, 7.0)
			_sfx_mix_bell(buf, 0.20, 0.28, 1046.50, 0.22, 0.9, 8.0)
		"launch_hit":
			# 新品首发聚光灯低频冲击 + D大调星光喝彩和弦
			_sfx_mix_modal(buf, 0.0, 0.16, [[112.0, 0.72, 1.0], [224.0, 0.28, 1.8]], 0.48, 0.001, 16.0, 0.55, 38.0)
			_sfx_mix_noise(buf, 0.0, 0.045, 0.36, 1500.0, 6200.0, 0.001, 65.0, rng)
			var l_steps: Array = [[0.035, 587.33], [0.095, 739.99], [0.155, 880.0]]
			for ls_v in l_steps:
				var ls: Array = ls_v as Array
				var lt: float = float(ls[0])
				var lf: float = float(ls[1])
				_sfx_mix_modal(buf, lt, 0.12, [[lf, 0.66, 1.0], [lf * 2.0, 0.24, 1.4], [lf * 3.0, 0.10, 2.0]], 0.30, 0.003, 14.0)
			for lc_v in [587.33, 880.0, 1174.66, 1479.98]:
				_sfx_mix_bell(buf, 0.215, 0.32, float(lc_v), 0.22, 1.0, 6.8)
		"ipo_bell":
			# 厚重交易所青铜钟三连鸣响（含木槌击钟瞬态 + 低频厚腔体 + 泛音拍频）
			var strikes: Array = [[0.0, [523.25]], [0.17, [659.25]], [0.34, [523.25, 783.99, 1046.50]]]
			for st_v in strikes:
				var st_a: Array = st_v as Array
				var st_t: float = float(st_a[0])
				var st_fs: Array = st_a[1] as Array
				var st_dur: float = 0.50 if st_t >= 0.30 else 0.32
				_sfx_mix_noise(buf, st_t, 0.022, 0.42, 700.0, 3800.0, 0.0008, 120.0, rng)
				_sfx_mix_modal(buf, st_t, 0.16, [[175.0, 0.65, 1.0], [261.63, 0.35, 1.4]], 0.30, 0.001, 16.0, 0.14, 48.0)
				var inv_s: float = 1.0 / sqrt(float(st_fs.size()))
				for bf_v in st_fs:
					_sfx_mix_bell(buf, st_t, st_dur, float(bf_v), 0.44 * inv_s, 1.15, 4.4 if st_t >= 0.30 else 6.8)
		"stamp":
			# 签约/拍板/审批落印：厚实橡木印章压纸低沉闷响 + 抬印微吸声
			_sfx_mix_noise(buf, 0.0, 0.032, 0.52, 480.0, 2600.0, 0.0008, 88.0, rng)
			_sfx_mix_modal(buf, 0.0, 0.11, [[155.0, 0.58, 1.0], [340.0, 0.28, 1.6], [710.0, 0.14, 2.3]], 0.56, 0.0012, 26.0, 0.45, 58.0)
			_sfx_mix_noise(buf, 0.062, 0.038, 0.24, 1600.0, 4800.0, 0.003, 72.0, rng)
			_sfx_mix_modal(buf, 0.065, 0.055, [[520.0, 0.62, 1.0], [1040.0, 0.38, 1.8]], 0.16, 0.002, 42.0)
		"paper":
			# 报刊/年报/契约翻页：起页轻拂 + 宽幅折纸沙沙摩擦 + 落页轻弹
			_sfx_mix_noise(buf, 0.0, 0.075, 0.34, 1600.0, 5400.0, 0.012, 28.0, rng, 22.0)
			_sfx_mix_noise(buf, 0.048, 0.12, 0.44, 1100.0, 4500.0, 0.014, 22.0, rng, 34.0)
			_sfx_mix_noise(buf, 0.095, 0.022, 0.28, 2200.0, 6200.0, 0.001, 110.0, rng)
			_sfx_mix_modal(buf, 0.105, 0.048, [[360.0, 0.60, 1.0], [820.0, 0.40, 1.9]], 0.14, 0.002, 48.0, 0.12, 65.0)
		"build":
			# 扩建/买地/建厂木石夯击：重夯低频冲击 + 金属铁锤叮敲 + 碎石尘落
			_sfx_mix_modal(buf, 0.0, 0.14, [[138.0, 0.62, 1.0], [315.0, 0.26, 1.5], [680.0, 0.12, 2.2]], 0.56, 0.001, 20.0, 0.58, 42.0)
			_sfx_mix_noise(buf, 0.0, 0.055, 0.48, 650.0, 3400.0, 0.001, 52.0, rng)
			_sfx_mix_modal(buf, 0.112, 0.14, [[485.0, 0.42, 1.0], [1180.0, 0.34, 1.4], [2440.0, 0.24, 1.9]], 0.40, 0.001, 24.0, 0.14, 72.0)
			_sfx_mix_noise(buf, 0.112, 0.070, 0.34, 1100.0, 4600.0, 0.001, 44.0, rng, 18.0)
		"spark":
			# 研发立项/突破微电火花：三段微电弧噼啪 + 晶莹石英科研共振
			_sfx_mix_noise(buf, 0.0, 0.024, 0.48, 2800.0, 8600.0, 0.0005, 115.0, rng, 90.0)
			_sfx_mix_noise(buf, 0.028, 0.026, 0.52, 3200.0, 9200.0, 0.0005, 105.0, rng, 110.0)
			_sfx_mix_noise(buf, 0.056, 0.028, 0.38, 2600.0, 8200.0, 0.0008, 95.0, rng, 85.0)
			_sfx_mix_bell(buf, 0.022, 0.14, 1318.51, 0.26, 1.1, 15.0)
			_sfx_mix_bell(buf, 0.068, 0.165, 1760.0, 0.32, 1.15, 12.0)
			_sfx_mix_bell(buf, 0.110, 0.125, 2637.02, 0.22, 1.0, 14.0)
		"gavel":
			# 高管任命/并购敲锤：硬木法槌双敲音座（沉稳权威）
			_sfx_mix_noise(buf, 0.0, 0.020, 0.52, 720.0, 3600.0, 0.0006, 140.0, rng)
			_sfx_mix_modal(buf, 0.0, 0.13, [[215.0, 0.48, 1.0], [490.0, 0.28, 1.5], [1080.0, 0.16, 2.0], [2140.0, 0.08, 2.6]], 0.56, 0.0009, 22.0, 0.24, 68.0)
			_sfx_mix_noise(buf, 0.132, 0.022, 0.56, 760.0, 3800.0, 0.0006, 130.0, rng)
			_sfx_mix_modal(buf, 0.132, 0.18, [[232.0, 0.48, 1.0], [525.0, 0.28, 1.45], [1160.0, 0.16, 1.95], [2280.0, 0.08, 2.5]], 0.62, 0.0009, 17.5, 0.26, 65.0)
		"toast":
			# 右下角常规吐司轻柔风铃：双音暖竹/玻璃风铃（轻盈不打扰）
			_sfx_mix_bell(buf, 0.0, 0.16, 880.0, 0.26, 0.75, 13.0)
			_sfx_mix_bell(buf, 0.072, 0.175, 1318.51, 0.30, 0.80, 11.0)
			_sfx_mix_noise(buf, 0.0, 0.025, 0.10, 2600.0, 6000.0, 0.005, 85.0, rng)
		"era_shift":
			# 时代跃迁恢弘铜管 + 钟琴上行和弦（通用兜底）
			_sfx_mix_modal(buf, 0.0, 0.28, [[98.0, 0.68, 1.0], [146.83, 0.32, 1.4]], 0.40, 0.006, 9.0, 0.22, 24.0)
			var es_steps: Array = [[0.02, 261.63], [0.11, 329.63], [0.20, 392.00], [0.29, 493.88]]
			for es_v in es_steps:
				var es_a: Array = es_v as Array
				var es_t: float = float(es_a[0])
				var es_f: float = float(es_a[1])
				_sfx_mix_modal(buf, es_t, 0.22, [[es_f, 0.56, 1.0], [es_f * 2.0, 0.28, 1.25], [es_f * 3.0, 0.16, 1.75]], 0.28, 0.012, 8.5)
				_sfx_mix_bell(buf, es_t + 0.01, 0.24, es_f * 2.0, 0.16, 1.05, 10.0)
			for ec_v in [261.63, 392.00, 523.25, 659.25, 783.99]:
				var ec_f: float = float(ec_v)
				_sfx_mix_modal(buf, 0.38, 0.53, [[ec_f, 0.58, 1.0], [ec_f * 2.0, 0.26, 1.3], [ec_f * 3.0, 0.16, 1.8]], 0.22, 0.018, 4.4)
			_sfx_mix_bell(buf, 0.40, 0.50, 1046.50, 0.26, 1.10, 5.2)
			_sfx_mix_bell(buf, 0.44, 0.46, 1318.51, 0.20, 1.05, 5.8)
			_sfx_mix_noise(buf, 0.36, 0.14, 0.12, 3200.0, 7800.0, 0.015, 18.0, rng, 24.0)
		"era_shift_1993":
			# 1993 市场化浪潮：复古暖铜管五声上扬 + 清脆钟琴落定
			_sfx_mix_modal(buf, 0.0, 0.32, [[130.81, 0.64, 1.0], [196.00, 0.36, 1.35]], 0.38, 0.012, 6.8, 0.14, 22.0)
			var e93_steps: Array = [[0.02, 261.63], [0.105, 293.66], [0.19, 329.63], [0.275, 392.00], [0.36, 440.00]]
			for e93_v in e93_steps:
				var e93_a: Array = e93_v as Array
				var e93_t: float = float(e93_a[0])
				var e93_f: float = float(e93_a[1])
				# 复古暖铜管（柔和三阶泛音）
				_sfx_mix_modal(buf, e93_t, 0.24, [[e93_f, 0.54, 1.0], [e93_f * 2.0, 0.29, 1.2], [e93_f * 3.0, 0.17, 1.65]], 0.26, 0.016, 7.6)
				# 钟琴高八度点缀
				_sfx_mix_bell(buf, e93_t + 0.012, 0.24, e93_f * 2.0, 0.18, 0.95, 10.5)
			for e93_c in [261.63, 329.63, 392.00, 523.25, 659.25]:
				var e93_cf: float = float(e93_c)
				_sfx_mix_modal(buf, 0.42, 0.53, [[e93_cf, 0.56, 1.0], [e93_cf * 2.0, 0.28, 1.25], [e93_cf * 3.0, 0.16, 1.75]], 0.23, 0.020, 4.2)
			_sfx_mix_bell(buf, 0.44, 0.50, 1046.50, 0.28, 1.05, 5.0)
			_sfx_mix_bell(buf, 0.49, 0.45, 1567.98, 0.20, 1.00, 5.8)
		"era_shift_2003":
			# 2003 互联腾飞纪元：晶莹玻璃数字琶音 + 通透弦乐大七和弦（Dmaj7）
			var e03_arp: Array = [
				[0.0, 587.33], [0.055, 739.99], [0.11, 880.00], [0.165, 1108.73],
				[0.22, 1174.66], [0.275, 1479.98], [0.33, 1760.00],
			]
			for e03_v in e03_arp:
				var e03_a: Array = e03_v as Array
				var e03_t: float = float(e03_a[0])
				var e03_f: float = float(e03_a[1])
				_sfx_mix_bell(buf, e03_t, 0.28, e03_f, 0.24, 1.22, 9.2)
				_sfx_mix_modal(buf, e03_t, 0.18, [[e03_f, 0.72, 1.0], [e03_f * 2.0, 0.28, 1.6]], 0.14, 0.002, 14.0)
			_sfx_mix_noise(buf, 0.02, 0.20, 0.10, 3600.0, 8800.0, 0.020, 14.0, rng, 36.0)
			# 弦乐暖和弦铺底（微失谐双声部展宽）
			for e03_c in [293.66, 369.99, 440.00, 554.37, 587.33, 739.99]:
				var e03_cf: float = float(e03_c)
				_sfx_mix_modal(buf, 0.24, 0.72, [
					[e03_cf, 0.44, 1.0], [e03_cf * 1.0035, 0.30, 1.05],
					[e03_cf * 2.0, 0.18, 1.35], [e03_cf * 3.0, 0.08, 1.9],
				], 0.19, 0.075, 3.6)
			_sfx_mix_bell(buf, 0.40, 0.56, 2349.32, 0.18, 1.18, 5.2)
		"era_shift_2014":
			# 2014 移动与智算纪元：低频冲击铺底 + 宏阔未来感高频谐波光晕
			_sfx_mix_modal(buf, 0.0, 0.44, [[73.42, 0.74, 1.0], [110.00, 0.26, 1.3]], 0.52, 0.004, 5.6, 0.42, 18.0)
			_sfx_mix_noise(buf, 0.0, 0.12, 0.24, 240.0, 2200.0, 0.003, 22.0, rng)
			# 高频未来感云谐波逐层绽放（Am9 / C Lydian 科幻色彩）
			var e14_pad: Array = [220.00, 329.63, 440.00, 493.88, 659.25, 987.77]
			for e14_i in range(e14_pad.size()):
				var e14_f: float = float(e14_pad[e14_i])
				var e14_t: float = 0.06 + float(e14_i) * 0.055
				_sfx_mix_modal(buf, e14_t, 0.96 - e14_t, [
					[e14_f, 0.48, 1.0], [e14_f * 1.004, 0.26, 1.04],
					[e14_f * 2.0, 0.18, 1.3], [e14_f * 4.0, 0.08, 1.85],
				], 0.18, 0.065, 2.9)
			# 高频量子微光脉冲
			var e14_hi: Array = [[0.24, 1318.51], [0.32, 1760.00], [0.40, 1975.53], [0.48, 2637.02]]
			for e14_h in e14_hi:
				var ha: Array = e14_h as Array
				_sfx_mix_bell(buf, float(ha[0]), 0.52, float(ha[1]), 0.16, 1.28, 4.6)
			_sfx_mix_noise(buf, 0.22, 0.34, 0.14, 4200.0, 9600.0, 0.060, 8.5, rng, 48.0)
		"era_headline":
			# 报社电传打字瞬态 + 低沉青铜压印鼓点（era_event 号外开窗）
			for tt_i in range(3):
				var tt_s: float = float(tt_i) * 0.044
				_sfx_mix_noise(buf, tt_s, 0.016, 0.44, 2400.0, 7800.0, 0.0006, 145.0, rng)
				_sfx_mix_modal(buf, tt_s, 0.026, [[1680.0 + float(tt_i) * 140.0, 0.62, 1.0], [3220.0, 0.38, 1.8]], 0.24, 0.0008, 92.0)
			_sfx_mix_noise(buf, 0.125, 0.075, 0.28, 1100.0, 4600.0, 0.006, 32.0, rng, 28.0)
			_sfx_mix_modal(buf, 0.140, 0.21, [[142.0, 0.56, 1.0], [284.0, 0.26, 1.45], [568.0, 0.18, 2.0]], 0.54, 0.0015, 15.0, 0.36, 48.0)
			_sfx_mix_bell(buf, 0.145, 0.20, 523.25, 0.24, 0.85, 11.5)
		"std_war_horn":
			# 沉稳低音号角 + 硬木法槌敲定音（标准之战 / 资本寒冬）
			for hf_v in [146.83, 220.00, 293.66]:
				var hf: float = float(hf_v)
				_sfx_mix_modal(buf, 0.0, 0.36, [[hf, 0.54, 1.0], [hf * 2.0, 0.26, 1.2], [hf * 3.0, 0.14, 1.6], [hf * 4.0, 0.06, 2.1]], 0.30, 0.024, 5.2)
			_sfx_mix_noise(buf, 0.0, 0.08, 0.14, 900.0, 2800.0, 0.015, 28.0, rng)
			_sfx_mix_noise(buf, 0.245, 0.024, 0.52, 740.0, 3600.0, 0.0007, 130.0, rng)
			_sfx_mix_modal(buf, 0.245, 0.22, [[224.0, 0.50, 1.0], [510.0, 0.28, 1.5], [1120.0, 0.14, 2.0], [2200.0, 0.08, 2.5]], 0.58, 0.001, 16.5, 0.26, 62.0)
		"overseas_bell":
			# 清亮双音航钟 + 温暖和弦（出海远征 / 平台生态升级）
			_sfx_mix_noise(buf, 0.0, 0.015, 0.28, 1800.0, 6200.0, 0.0006, 160.0, rng)
			_sfx_mix_bell(buf, 0.0, 0.26, 987.77, 0.40, 1.15, 8.2)
			_sfx_mix_noise(buf, 0.112, 0.015, 0.30, 1800.0, 6400.0, 0.0006, 160.0, rng)
			_sfx_mix_bell(buf, 0.112, 0.33, 1318.51, 0.42, 1.18, 6.4)
			for oc_v in [329.63, 493.88, 659.25, 783.99]:
				var oc_f: float = float(oc_v)
				_sfx_mix_modal(buf, 0.155, 0.30, [[oc_f, 0.66, 1.0], [oc_f * 2.0, 0.24, 1.5], [oc_f * 3.0, 0.10, 2.2]], 0.20, 0.014, 7.2)

	var peak_v: float = 0.0
	for i in range(total_frames):
		peak_v = maxf(peak_v, absf(buf[i]))
	var gain_scale: float = (0.88 / peak_v) if peak_v > 0.88 else 1.0
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(total_frames * 2)
	for i in range(total_frames):
		var s_norm: float = clampf(buf[i] * gain_scale, -SFX_PEAK_CEILING, SFX_PEAK_CEILING)
		pcm.encode_s16(i * 2, clampi(int(round(s_norm * 32767.0)), -32768, 32767))

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = pcm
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
					"cloud_pluck":
						lead = (sin(TAU * m_phase) * 0.62 + sin(TAU * m_phase * 2.0) * 0.24 + sin(TAU * m_phase * 3.0) * 0.14) * env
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
