class_name AudioSynth
extends Node

# 零外部音频文件依赖的轻量程序化商业大亨交互音效引擎
var muted: bool = false
var _player: AudioStreamPlayer = null
var _gen: AudioStreamGenerator = null
var _playback: AudioStreamGeneratorPlayback = null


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


func toggle_mute() -> bool:
	muted = not muted
	return muted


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
