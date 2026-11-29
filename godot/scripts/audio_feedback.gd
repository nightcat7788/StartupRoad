extends Node

const SAMPLE_RATE := 22050
const MUSIC_DURATION := 4.0
const MUSIC_STEP := 0.5
const MUSIC_ROOTS: Array[float] = [130.81, 146.83, 164.81, 174.61, 196.0, 220.0, 246.94]
const MUSIC_RATIOS: Array[float] = [1.0, 1.2599, 1.4983, 2.0, 1.4983, 1.2599, 1.1225, 1.4983]
var enabled := true
var volume := 0.7
var music_enabled := true
var music_volume := 0.35
var streams: Dictionary = {}
var music_streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var music_player: AudioStreamPlayer
var current_music_era := -1
var last_played: Dictionary = {}

func _ready() -> void:
	streams["click"] = _make_sequence([880.0], 0.07)
	streams["success"] = _make_sequence([660.0, 880.0], 0.18)
	streams["warning"] = _make_sequence([240.0, 180.0], 0.28)
	streams["month"] = _make_sequence([440.0, 554.37, 659.25], 0.27)
	streams["achievement"] = _make_sequence([523.25, 659.25, 783.99, 1046.5], 0.46)
	for index in range(6):
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)

func _make_sequence(frequencies: Array, duration: float) -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for index in range(sample_count):
		var time := float(index) / SAMPLE_RATE
		var progress := time / duration
		var segment: int = mini(frequencies.size() - 1, int(progress * frequencies.size()))
		var frequency := float(frequencies[segment])
		var attack: float = minf(1.0, time * 120.0)
		var release: float = pow(maxf(0.0, 1.0 - progress), 1.6)
		var envelope: float = attack * release
		var sample := int(clampf(sin(TAU * frequency * time) * envelope * 0.34, -0.95, 0.95) * 32767.0)
		data.encode_u16(index * 2, sample & 0xffff)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream

func _make_music(era_index: int) -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * MUSIC_DURATION)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var root_frequency: float = MUSIC_ROOTS[era_index]
	for index in range(sample_count):
		var time := float(index) / SAMPLE_RATE
		var step: int = mini(MUSIC_RATIOS.size() - 1, int(time / MUSIC_STEP))
		var ratio: float = MUSIC_RATIOS[(step + era_index * 3) % MUSIC_RATIOS.size()]
		var frequency := root_frequency * ratio
		var local_time := fmod(time, MUSIC_STEP)
		var attack: float = minf(1.0, local_time * 18.0)
		var release: float = minf(1.0, (MUSIC_STEP - local_time) * 12.0)
		var envelope: float = attack * release
		var loop_fade: float = minf(1.0, minf(time, MUSIC_DURATION - time) * 8.0)
		var melody := sin(TAU * frequency * time) * 0.55 + sin(TAU * frequency * 2.0 * time) * 0.12
		var pad := sin(TAU * root_frequency * 0.5 * time) * 0.18 + sin(TAU * root_frequency * 0.7492 * time) * 0.12
		var mixed := (melody * envelope + pad * loop_fade) * 0.28
		var sample := int(clampf(mixed, -0.95, 0.95) * 32767.0)
		data.encode_u16(index * 2, sample & 0xffff)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

func sync_music(era_value: int) -> void:
	var era_index := clampi(era_value, 0, MUSIC_ROOTS.size() - 1)
	if not music_streams.has(era_index):
		music_streams[era_index] = _make_music(era_index)
	if current_music_era != era_index:
		current_music_era = era_index
		music_player.stop()
		music_player.stream = music_streams[era_index]
	_sync_music_playback()

func set_music_enabled(value: bool) -> void:
	music_enabled = value
	_sync_music_playback()

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_sync_music_playback()

func _sync_music_playback() -> void:
	if not is_instance_valid(music_player):
		return
	music_player.volume_db = linear_to_db(max(0.001, music_volume * 0.35))
	if music_enabled and current_music_era >= 0:
		if not music_player.playing:
			music_player.play()
	else:
		music_player.stop()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		for player in players:
			player.stop()

func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)

func play(cue: String) -> void:
	if not enabled or not streams.has(cue):
		return
	var now := Time.get_ticks_msec()
	if now - int(last_played.get(cue, -1000)) < 70:
		return
	last_played[cue] = now
	var selected: AudioStreamPlayer = players[0]
	for player in players:
		if not player.playing:
			selected = player
			break
	selected.stop()
	selected.stream = streams[cue]
	selected.volume_db = linear_to_db(max(0.001, volume * 0.55))
	selected.play()

func _exit_tree() -> void:
	for player in players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(music_player):
		music_player.stop()
		music_player.stream = null
