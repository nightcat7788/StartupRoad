extends SceneTree

# BGM 编曲、循环接缝、鼓点、按需加载与交叉淡入的独立音频套件（headless 可跑）
const ERAS: Array = ["1980s", "1990s", "2000s", "2010s", "2020s"]
const OGG_OVERRIDE_ERAS: Array = ["1980s", "1990s", "2000s", "2010s", "2020s"]
const NEW_RITUAL_SFX: Array = [
	"era_shift", "era_shift_1993", "era_shift_2003", "era_shift_2014",
	"era_headline", "std_war_horn", "overseas_bell",
]

# Task 1 Step 4 实测后填入（保留 1 位小数），Task 7 用它做 ±2dB 响度对齐断言（2010s 锚定 -14.0 ± 2.0 dB）
const LEGACY_BGM_RMS_DB: Dictionary = {"1980s": -14.0, "1990s": -14.3, "2000s": -13.8, "2010s": -14.0, "2020s": -14.0}

var _passed: int = 0
var _failed: int = 0
var _step: int = 0
var _audio: AudioSynth = null
var _prewarm_t0: int = 0
var _runtime_started: bool = false
var _fade_done: bool = false
var _fade_deadline_ms: int = 0
var _curve_enabled: bool = false
var _curve_failed: bool = false
var _curve_samples: int = 0
var _curve_base_in: float = -80.0
var _curve_base_out: float = -80.0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", label)


func _rms_db(pcm: PackedByteArray) -> float:
	var n: int = pcm.size() / 2
	if n <= 0:
		return -120.0
	var acc: float = 0.0
	for i in range(n):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		acc += s * s
	return linear_to_db(sqrt(acc / float(n)))


func _peak_abs(pcm: PackedByteArray) -> int:
	var n: int = pcm.size() / 2
	var peak: int = 0
	for i in range(n):
		peak = maxi(peak, absi(pcm.decode_s16(i * 2)))
	return peak


func _run_static_checks() -> void:
	# —— 编曲结构：4 段 × 16 步，A 段与旧主题一致 ——
	var legacy_a: Dictionary = {
		"1980s": [261.63, 293.66, 329.63, 392.00, 440.00, 392.00, 329.63, 293.66, 261.63, 329.63, 392.00, 523.25, 440.00, 392.00, 329.63, 261.63],
		"1990s": [392.00, 440.00, 493.88, 587.33, 659.25, 587.33, 493.88, 440.00, 392.00, 493.88, 587.33, 783.99, 659.25, 587.33, 493.88, 392.00],
		"2000s": [293.66, 369.99, 440.00, 587.33, 493.88, 440.00, 369.99, 329.63, 293.66, 440.00, 493.88, 587.33, 659.25, 587.33, 440.00, 369.99],
		"2020s": [440.00, 523.25, 659.25, 783.99, 659.25, 523.25, 493.88, 392.00, 329.63, 440.00, 523.25, 659.25, 587.33, 523.25, 493.88, 440.00],
	}
	for era in ERAS:
		var cfg: Dictionary = AudioSynth.ERA_THEMES[String(era)]
		var secs: Dictionary = cfg.get("sections", {})
		_assert(secs.size() == 4, "编曲 %s: 必须有 4 个段落" % String(era))
		for sk in AudioSynth.SECTION_ORDER:
			_assert(secs.has(sk), "编曲 %s: 缺少段落 %s" % [String(era), String(sk)])
			if not secs.has(sk):
				continue
			var sec: Dictionary = secs[sk]
			_assert((sec["melody"] as Array).size() == 16, "编曲 %s/%s: melody 必须 16 步" % [String(era), String(sk)])
			_assert((sec["bass"] as Array).size() == 16, "编曲 %s/%s: bass 必须 16 步" % [String(era), String(sk)])
			_assert(String(sec["drums"]).length() == 16, "编曲 %s/%s: drums 必须 16 字符" % [String(era), String(sk)])
		if legacy_a.has(String(era)):
			var a_mel: Array = (secs["A"] as Dictionary)["melody"]
			var same: bool = a_mel.size() == 16
			for i in range(mini(16, a_mel.size())):
				if absf(float(a_mel[i]) - float(legacy_a[String(era)][i])) > 0.01:
					same = false
			_assert(same, "编曲 %s: A 段必须与旧 16 步主题一致" % String(era))
		var uniq: Dictionary = {}
		for sk in AudioSynth.SECTION_ORDER:
			uniq[str((secs[sk] as Dictionary)["melody"])] = true
		_assert(uniq.size() >= 3, "编曲 %s: 四段 melody 至少 3 种不同（实际 %d）" % [String(era), uniq.size()])
		_assert(AudioSynth.DRUM_KITS.has(String(cfg.get("drum_kit", ""))), "编曲 %s: drum_kit 必须在 DRUM_KITS 中" % String(era))
		_assert(int(cfg.get("bpm", 0)) >= 90 and not String(cfg.get("time_sig", "")).is_empty(), "编曲 %s: 必须声明显式 bpm 与 time_sig" % String(era))

	# —— 循环接缝与电平 ——
	for era in ERAS:
		var wav: AudioStreamWAV = AudioSynth.synth_bgm_wav(String(era))
		var pcm: PackedByteArray = wav.data
		var frames: int = pcm.size() / 2
		var cfg: Dictionary = AudioSynth.ERA_THEMES[String(era)]
		# step_frames 必须与合成器用**同一个表达式**算（GDScript 的 round() 是四舍五入到远离零的一侧，
		# 2000s / 2020s 的 step 长度因此是奇数），否则断言会与实现错位
		var step_frames: int = maxi(1, int(round(float(AudioSynth.SAMPLE_RATE) * float(cfg["step_dur"]))))
		var total_steps: int = AudioSynth.SECTION_ORDER.size() * 16
		_assert(frames == total_steps * step_frames, "接缝 %s: 总帧数应为 %d 步 × %d（实际 %d）" % [String(era), total_steps, step_frames, frames])
		_assert(wav.mix_rate == AudioSynth.SAMPLE_RATE and not wav.stereo, "格式 %s: 应保持 %dHz 单声道" % [String(era), AudioSynth.SAMPLE_RATE])
		_assert(wav.format == AudioStreamWAV.FORMAT_16_BITS, "格式 %s: 应保持 16-bit" % String(era))
		_assert(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_end == frames, "接缝 %s: 循环区间应覆盖全曲" % String(era))
		# 循环尾样本与每个 step 的末样本必须归零：这样下一步的鼓起音才是"从静音起音"，
		# 而不是从非零电平跳变（那才是咔哒声）。step 的**首**样本不要求归零 —— 鼓的起音本就该在 step 开头。
		var tail: int = absi(pcm.decode_s16((frames - 1) * 2))
		_assert(tail <= 64, "接缝 %s: 循环尾样本幅度应 ≤64（实际 %d）" % [String(era), tail])
		var worst_end: int = 0
		for s_i in range(total_steps):
			worst_end = maxi(worst_end, absi(pcm.decode_s16((s_i * step_frames + step_frames - 1) * 2)))
		_assert(worst_end <= 64, "接缝 %s: 每个 step 末样本幅度应 ≤64（实际 %d）" % [String(era), worst_end])
		var peak: int = _peak_abs(pcm)
		# 电平区间：既不能是静音（> 1000），也不得触碰内部 ±0.75 混音限幅天花板
		# （≤ 24575 = 0.75 × 32767；PCM 编码上限是 ±32767，24575 不是编码上限）。
		# 严格的"不得触发内部限幅"（peak < 24575）由 Task 7 在响度校准时断言与修正 ——
		# 修它需要重新平衡各声部，属于校准工作。
		_assert(peak > 1000 and peak <= 24575, "电平 %s: 峰值应在 (1000, 24575] 内（实际 %d）" % [String(era), peak])

	# —— 鼓点落在拍点上：含 k 的 step 低频能量应显著高于不含 k 的 step ——
	for era in ERAS:
		var wav: AudioStreamWAV = AudioSynth.synth_bgm_wav(String(era))
		var pcm: PackedByteArray = wav.data
		var cfg: Dictionary = AudioSynth.ERA_THEMES[String(era)]
		var step_frames: int = maxi(1, int(round(float(AudioSynth.SAMPLE_RATE) * float(cfg["step_dur"]))))
		var kick_e: Array = []
		var rest_e: Array = []
		var step_i: int = 0
		var alpha: float = 0.042
		for sec_key in AudioSynth.SECTION_ORDER:
			var drums: String = String((cfg["sections"][sec_key] as Dictionary)["drums"])
			for s_i in range(16):
				var e: float = 0.0
				var base: int = step_i * step_frames
				var lp: float = 0.0
				for i in range(step_frames):
					var x: float = float(pcm.decode_s16((base + i) * 2)) / 32767.0
					lp = lp + alpha * (x - lp)
					e += lp * lp
				if drums.substr(s_i, 1) == "k":
					kick_e.append(e)
				else:
					rest_e.append(e)
				step_i += 1
		# 底鼓 step 数必须等于鼓谱里 k 的总数（当前 1980s=8 / 1990s=11 / 2000s=8 / 2020s=4）
		var expect_k: int = 0
		for sec_key in AudioSynth.SECTION_ORDER:
			var d_str: String = String((cfg["sections"][sec_key] as Dictionary)["drums"])
			for ch_i in range(d_str.length()):
				if d_str.substr(ch_i, 1) == "k":
					expect_k += 1
		_assert(kick_e.size() == expect_k and expect_k >= 4, "鼓点 %s: 底鼓 step 数应等于鼓谱中的 k 数（谱面 %d，实际 %d）" % [String(era), expect_k, kick_e.size()])
		var avg_k: float = 0.0
		for v in kick_e:
			avg_k += float(v)
		avg_k /= float(maxi(1, kick_e.size()))
		var avg_r: float = 0.0
		for v in rest_e:
			avg_r += float(v)
		avg_r /= float(maxi(1, rest_e.size()))
		_assert(avg_k >= avg_r * 2.0, "鼓点 %s: 底鼓 step 低频能量应 ≥ 非底鼓 step 的 2 倍（%.4f vs %.4f）" % [String(era), avg_k, avg_r])

	# —— 响度对齐：新编曲 RMS 需落在旧 BGM 的 ±2dB 内 ——
	for era in ERAS:
		var wav: AudioStreamWAV = AudioSynth.synth_bgm_wav(String(era))
		var rms: float = _rms_db(wav.data)
		var base: float = float(LEGACY_BGM_RMS_DB.get(String(era), 0.0))
		_assert(base != 0.0, "响度 %s: LEGACY_BGM_RMS_DB 必须已在 Task 1 填入" % String(era))
		_assert(absf(rms - base) <= 2.0, "响度 %s: 新 RMS %.1f dB 应在旧值 %.1f dB 的 ±2dB 内" % [String(era), rms, base])
		# 24575 = 0.75 × 32767 是 synth_bgm_wav 内部 clampf(±0.75) 的天花板；
		# 峰值恰好等于它说明混音正在被限幅（失真），因此要求严格小于。
		var peak: int = _peak_abs(wav.data)
		_assert(peak < 24575, "限幅 %s: 混音不得触发内部 ±0.75 限幅（峰值 %d）" % [String(era), peak])


func _run_runtime_checks() -> void:
	var cache: Dictionary = _audio.get("_bgm_cache")
	_assert(cache.size() == 1 and cache.has(_audio.current_era), "按需加载时仅缓存当前时代的 BGM")
	_assert(_audio.get("_bgm_player") != null, "主 BGM player 应已创建")
	_assert(_audio.get("_bgm_player_next") != null, "淡入: 第二个 BGM player 应已创建")

	# —— 五时代年份映射校验 ——
	var year_cases: Array = [[1984, "1980s"], [1993, "1990s"], [2003, "2000s"], [2014, "2010s"], [2019, "2010s"], [2020, "2020s"]]
	for yc in year_cases:
		var yc_arr: Array = yc as Array
		var probe_a: AudioSynth = AudioSynth.new()
		probe_a.set_era_year(int(yc_arr[0]))
		_assert(probe_a.current_era == String(yc_arr[1]), "时代映射: %d 年应映射到 %s（实际 %s）" % [int(yc_arr[0]), String(yc_arr[1]), probe_a.current_era])
		probe_a.free()

	# —— SFX 播放路径 ——
	# headless 下没有输出设备，play() 创建的 AudioStreamPlayback 无法回收（ObjectDB instances leaked at exit），
	# 因此播放必须走 _sfx_play_if_device 守卫。这条断言把 SFX 路径纳入回归保护：
	# 守卫被摘掉时套件靠 runner 的 ObjectDB 泄漏检查变红。
	_audio.play_sfx("click")
	var sfx_cache: Dictionary = _audio.get("_sfx_cache")
	_assert(sfx_cache.has("click"), "SFX: play_sfx(\"click\") 应合成并缓存 click 音效流")
	var sfx_peak_limit: int = int(ceil(AudioSynth.SFX_PEAK_CEILING * 32767.0)) + 1
	for special_k in ["ipo_bell", "launch_hit", "fanfare", "era_shift", "era_shift_1993", "era_shift_2003", "era_shift_2014", "era_headline", "std_war_horn", "overseas_bell"]:
		var sk_s: String = String(special_k)
		_assert(AudioSynth.SFX_KEYS.has(sk_s), "SFX: SFX_KEYS 必须注册 %s" % sk_s)
		_audio.play_sfx(sk_s)
		_assert(sfx_cache.has(sk_s), "SFX: %s 应合成并缓存" % sk_s)
		var sw: AudioStreamWAV = sfx_cache.get(sk_s) as AudioStreamWAV
		var sw_peak: int = _peak_abs(sw.data) if sw != null else 0
		_assert(sw != null and sw_peak > 500 and sw_peak <= sfx_peak_limit, "SFX: %s 波形非静音且幅度安全（peak=%d）" % [sk_s, sw_peak])
	var w93: AudioStreamWAV = sfx_cache.get("era_shift_1993") as AudioStreamWAV
	var w03: AudioStreamWAV = sfx_cache.get("era_shift_2003") as AudioStreamWAV
	var w14: AudioStreamWAV = sfx_cache.get("era_shift_2014") as AudioStreamWAV
	_assert(w93 != null and w03 != null and w14 != null and w93.data != w03.data and w03.data != w14.data and w93.data != w14.data,
		"SFX: 三个时代专属跃迁音效（1993/2003/2014）波形必须各具特色互不相同")
	_audio.play_sfx("warn")
	_assert(sfx_cache.has("alert"), "SFX: warn 别名应归一映射到 alert 音效流")
	var sfx_players: Array = _audio.get("_sfx_players")
	_assert(not sfx_players.is_empty() and (sfx_players[0] as AudioStreamPlayer).stream != null,
		"SFX: click 音效流应已挂到 SFX player 上（且播放必须经过 _sfx_play_if_device 守卫）")

	# —— 交叉淡入 ——
	_assert(absf(AudioSynth.BGM_CROSSFADE_SEC - 1.2) < 0.001, "淡入: 时长应为 1.2 秒")
	_assert(absf(AudioSynth.fade_gain(0.0)) < 0.001, "淡入: t=0 增益应为 0")
	_assert(absf(AudioSynth.fade_gain(1.0) - 1.0) < 0.001, "淡入: t=1 增益应为 1")
	var mono_ok: bool = true
	for i in range(1, 20):
		if AudioSynth.fade_gain(float(i) / 20.0) < AudioSynth.fade_gain(float(i - 1) / 20.0):
			mono_ok = false
	_assert(mono_ok, "淡入: 增益曲线必须单调递增")
	# 淡入斜坡的基准：淡出起点（切换前主 player 的音量）与淡入终点（目标音量）
	_curve_base_out = float((_audio.get("_bgm_player") as AudioStreamPlayer).volume_db)
	_curve_base_in = _audio._effective_bgm_db()
	_curve_enabled = _curve_base_in > -79.0
	# 曲线采样**必须**开着：套件已把 bgm_volume 固定为 0.80，若它被关掉说明又读到了外部设置，
	# 此时下面的斜率断言会被整段跳过 —— 宁可判红，也不允许静默跳过。
	_assert(_curve_enabled, "淡入: 曲线采样必须启用（套件固定 bgm_volume=0.80，实际目标音量 %.1f dB）" % _curve_base_in)
	_audio.set_era_year(1984)
	_audio.set_era_year(1995)
	_assert(cache.size() == 1 and cache.has("1990s"), "切换时代时释放旧缓存并加载新曲")
	_audio._on_bgm_ready("1980s", AudioStreamWAV.new())
	_assert(not cache.has("1980s"), "过期的异步合成结果不会重新进入缓存")
	_assert(_audio.current_era == "1990s", "淡入: 1995 应切到 1990s")
	var tween: Tween = _audio.get("_bgm_fade_tween")
	_assert(tween != null, "淡入: 切换后应存在淡入 tween")
	# 终态断言必须等淡入**真正结束**（1.2 秒）之后才能做，因此挂在 tween 的 finished 信号上；
	# 不用 await 是因为 SceneTree._process 不能是协程（协程返回值会被当成 true 直接退树）。
	_fade_deadline_ms = Time.get_ticks_msec() + 5000
	if tween != null:
		tween.finished.connect(_on_bgm_fade_finished)


func _sample_fade_curve() -> void:
	# 淡入过程中逐帧采样，验证**实际播放的斜坡**就是 fade_gain 曲线。
	# 用截断感知的参考比对：给定淡入侧实测增益 g_in，淡出侧应等于
	# AudioSynth._gain_to_db(_curve_base_out, 1.0 - g_in)。
	# （旧的「归一化后 g_in + g_out == 1」在淡出基线很低、_gain_to_db 截断到 -80 dB 时会假失败。）
	# 线性 dB 斜坡不满足此式，仍会被判红。
	if not _curve_enabled:
		return
	var player: AudioStreamPlayer = _audio.get("_bgm_player")
	var player_next: AudioStreamPlayer = _audio.get("_bgm_player_next")
	if player == null or player_next == null:
		return
	var in_db: float = player_next.volume_db
	# 只有待命 player 音量严格处于 -80 与目标音量之间时，才是淡入过程中
	if in_db <= -79.9 or in_db >= _curve_base_in - 0.01:
		return
	var g_in: float = pow(10.0, (in_db - _curve_base_in) / 20.0)
	var ref_out_db: float = AudioSynth._gain_to_db(_curve_base_out, 1.0 - g_in)
	_curve_samples += 1
	if not _curve_failed and absf(player.volume_db - ref_out_db) > 0.5:
		_curve_failed = true
		_assert(false, "淡入: 淡出斜坡与 fade_gain 参考曲线不符（实测 %.2f dB，参考 %.2f dB）" % [player.volume_db, ref_out_db])


func _on_bgm_fade_finished() -> void:
	# 淡入结束后的终态：新曲已换到主 player 上，待命 player 已清空，时代标记与当前时代一致
	if _fade_done:
		return
	_fade_done = true
	var player: AudioStreamPlayer = _audio.get("_bgm_player")
	var player_next: AudioStreamPlayer = _audio.get("_bgm_player_next")
	_assert(player != null and player.stream != null, "淡入: 结束后主 player 应持有新曲")
	# 主 player 拿到的必须**就是新时代的那条流**：只看 stream != null 无法区分"拿到了新曲"与"拿到了旧曲"
	var expected: AudioStream = (_audio.get("_bgm_cache") as Dictionary).get(_audio.current_era, null) as AudioStream
	_assert(expected != null and player.stream == expected,
		"淡入: 结束后主 player 应持有当前时代（%s）的流" % _audio.current_era)
	for era_ov in OGG_OVERRIDE_ERAS:
		var ogg_p: String = "res://assets/audio/bgm_%s.ogg" % String(era_ov)
		var has_f: bool = ResourceLoader.exists(ogg_p) or FileAccess.file_exists(ProjectSettings.globalize_path(ogg_p))
		_assert(has_f, "覆写轨: %s 必须提供 OGG 实录配乐文件" % String(era_ov))
		var s_ov: AudioStream = _audio._load_bgm_override(String(era_ov))
		var is_ov: bool = s_ov is AudioStreamOggVorbis and (s_ov as AudioStreamOggVorbis).loop
		_assert(is_ov, "覆写轨: %s 应命中外部 OGG 循环 BGM 覆写文件" % String(era_ov))
		var ov_len: float = s_ov.get_length() if s_ov != null else 0.0
		_assert(ov_len >= 100.0, "覆写轨: %s 曲长应 >= 100s（实际 %.1fs）" % [String(era_ov), ov_len])
	_assert(player_next != null and player_next.stream == null, "淡入: 结束后待命 player 应已清空")
	_assert(_audio.get("_loaded_bgm_era") == _audio.current_era, "淡入: 结束后已加载时代应与当前时代一致")
	if _curve_enabled:
		_assert(_curve_samples > 0, "淡入: 未能在淡入过程中采样到斜率")
	_finish()


func _finish() -> void:
	print("AUDIO_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		_run_static_checks()
		return false
	if _step == 2:
		_audio = AudioSynth.new()
		_audio.allow_headless_audio = true
		root.add_child(_audio)
		# 套件必须与开发者本机的 user://zgc_v2_settings.cfg 完全无关：
		# AudioSynth._ready 会读取真实存档 —— 存档里的 bgm_muted=true 会让交叉淡入 tween 根本不创建（套件变红），
		# bgm_volume<=0.005 会让 _effective_bgm_db() 返回 -80，曲线采样被整段跳过（套件假绿）。
		# 因此这里显式覆盖成确定的测试设置，并把播放器音量按覆盖后的设置重新算一遍。
		_audio.muted = false
		_audio.bgm_muted = false
		_audio.bgm_volume = 0.80
		_audio.sfx_muted = false
		_audio.sfx_volume = 0.85
		var bgm_player: AudioStreamPlayer = _audio.get("_bgm_player")
		if bgm_player != null:
			bgm_player.volume_db = _audio._effective_bgm_db()
		for sp in _audio.get("_sfx_players"):
			(sp as AudioStreamPlayer).volume_db = _audio._effective_sfx_db(false)
		_audio._sync_bgm_playback()
		_prewarm_t0 = Time.get_ticks_msec()
		return false
	var cache: Dictionary = _audio.get("_bgm_cache")
	if cache.has(_audio.current_era):
		if not _runtime_started:
			_runtime_started = true
			_run_runtime_checks()
		else:
			_sample_fade_curve()
			if not _fade_done and Time.get_ticks_msec() > _fade_deadline_ms:
				# 兜底：淡入 tween 未在期限内结束（例如被 kill），不无限挂起
				_assert(false, "淡入: tween 未在 5 秒内结束")
				_fade_done = true
				_finish()
				return true
		return false
	# 墙钟期限而非帧数：帧率随机器负载波动，帧数上限会在负载高时假失败
	if Time.get_ticks_msec() - _prewarm_t0 > 15000:
		_assert(false, "15 秒内未加载当前时代 BGM")
		_finish()
		return true
	return false
