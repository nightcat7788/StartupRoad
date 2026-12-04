extends SceneTree

# BGM 编曲、循环接缝、鼓点、预热与交叉淡入的独立音频套件（headless 可跑）
const ERAS: Array = ["1980s", "1990s", "2000s", "2020s"]

# Task 1 Step 4 实测后填入（保留 1 位小数），Task 7 用它做 ±2dB 响度对齐断言
const LEGACY_BGM_RMS_DB: Dictionary = {"1980s": -14.0, "1990s": -14.3, "2000s": -13.8, "2020s": -14.0}

var _passed: int = 0
var _failed: int = 0
var _step: int = 0
var _audio: AudioSynth = null
var _waited: int = 0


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
	# 旧实现基线：4 个时代都能合成、格式正确，并打印 RMS 供填入 LEGACY_BGM_RMS_DB
	var audio: AudioSynth = AudioSynth.new()
	for era in ERAS:
		var wav: AudioStreamWAV = audio._build_bgm_wav(String(era))
		print("LEGACY_RMS_DB %s=%.1f frames=%d" % [String(era), _rms_db(wav.data), wav.data.size() / 2])
		_assert(wav.mix_rate == 22050 and not wav.stereo, "基线 %s: 应为 22050Hz 单声道" % String(era))
		_assert(wav.data.size() > 0 and wav.data.size() % 2 == 0, "基线 %s: PCM 长度应非空且为偶数" % String(era))
	audio.free()


func _run_runtime_checks() -> void:
	# headless 下默认不创建播放器（保持现有行为）
	_assert(_audio.get("_bgm_player") == null, "headless 默认不应创建 BGM player")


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
		root.add_child(_audio)
		return false
	if _step == 3:
		_run_runtime_checks()
		_finish()
		return true
	return false
