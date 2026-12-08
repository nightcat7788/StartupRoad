extends SceneTree

# 把 4 个时代 BGM 导出为 16-bit 单声道 WAV，供人工试听。
# 用法：$env:ZGC_BGM_DIR='C:\some\dir'; godot --headless --path godot_v2 -s res://tests/export_bgm_wav.gd

func _write_wav(path: String, pcm: PackedByteArray, mix_rate: int) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var data_size: int = pcm.size()
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data_size)
	f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(mix_rate)
	f.store_32(mix_rate * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data_size)
	f.store_buffer(pcm)
	f.close()
	return true


func _init() -> void:
	var out_dir: String = OS.get_environment("ZGC_BGM_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://bgm_export")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var failed: int = 0
	for era in ["1980s", "1990s", "2000s", "2020s"]:
		var wav: AudioStreamWAV = AudioSynth.synth_bgm_wav(String(era))
		var path: String = out_dir.path_join("bgm_%s.wav" % String(era))
		var ok: bool = _write_wav(path, wav.data, wav.mix_rate)
		if not ok:
			failed += 1
		print("[EXPORT] %s -> %s (%s, %d 帧, %.1f 秒)" % [
			String(era), path, "OK" if ok else "FAIL",
			wav.data.size() / 2, float(wav.data.size() / 2) / float(wav.mix_rate)
		])
	# 导出脚本不是测试套件：用 [EXPORT_COMPLETE] 而不是 [SUITE_COMPLETE]，
	# 免得它被误加进 runner 的套件列表后冒充测试通过。
	print("[EXPORT_COMPLETE]")
	quit(0 if failed == 0 else 1)
