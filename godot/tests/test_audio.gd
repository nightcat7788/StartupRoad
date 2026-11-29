extends SceneTree

const AudioFeedback = preload("res://scripts/audio_feedback.gd")
const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _valid_stream(stream: AudioStreamWAV, looping: bool = false) -> bool:
	if stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.mix_rate != 22050 or stream.stereo:
		return false
	if stream.data.is_empty() or stream.data.size() % 2 != 0:
		return false
	if looping:
		if stream.loop_mode != AudioStreamWAV.LOOP_FORWARD or stream.loop_begin != 0:
			return false
		if stream.loop_end != stream.data.size() / 2:
			return false
	var peak := 0
	var nonzero := 0
	for offset in range(0, stream.data.size(), 2):
		var encoded := stream.data.decode_u16(offset)
		var sample := encoded - 65536 if encoded > 32767 else encoded
		peak = maxi(peak, absi(sample))
		if sample != 0:
			nonzero += 1
	return peak > 1000 and peak <= 32767 and nonzero > stream.data.size() / 4

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 30.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Audio test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var audio = AudioFeedback.new()
	root.add_child(audio)
	var cues: Array[String] = ["click", "success", "warning", "month", "achievement"]
	assert(audio.players.size() == 6)
	for cue in cues:
		assert(audio.streams.has(cue))
		assert(_valid_stream(audio.streams[cue]))

	audio.last_played.clear()
	audio.play("click")
	assert(audio.last_played.has("click"))
	var first_tick: int = audio.last_played["click"]
	audio.play("click")
	assert(audio.last_played["click"] == first_tick)
	audio.set_enabled(false)
	audio.last_played.clear()
	audio.play("click")
	assert(audio.last_played.is_empty())
	audio.set_enabled(true)
	audio.play("unknown")
	assert(audio.last_played.is_empty())
	audio.set_volume(2.0)
	assert(audio.volume == 1.0)
	audio.set_volume(-1.0)
	assert(audio.volume == 0.0)
	audio.set_volume(0.7)
	assert(is_equal_approx(audio.volume, 0.7))

	var previous_music := PackedByteArray()
	for era in range(7):
		audio.sync_music(era)
		assert(audio.current_music_era == era)
		assert(audio.music_streams.size() == era + 1)
		var music: AudioStreamWAV = audio.music_streams[era]
		assert(_valid_stream(music, true))
		assert(music.data != previous_music)
		assert(audio.music_player.stream == music)
		previous_music = music.data
	audio.sync_music(6)
	assert(audio.music_streams.size() == 7)
	audio.set_music_volume(2.0)
	assert(audio.music_volume == 1.0)
	audio.set_music_volume(-1.0)
	assert(audio.music_volume == 0.0)
	audio.set_music_volume(0.35)
	assert(is_equal_approx(audio.music_volume, 0.35))
	audio.set_enabled(false)
	assert(audio.music_player.playing)
	audio.set_enabled(true)
	audio.set_music_enabled(false)
	assert(not audio.music_player.playing)
	assert(audio.enabled)
	audio.set_music_enabled(true)
	assert(audio.music_player.playing)

	var sim = Sim.new()
	sim.new_game()
	assert(sim.state.settings.sound_enabled)
	assert(is_equal_approx(sim.state.settings.sound_volume, 0.7))
	assert(sim.state.settings.music_enabled)
	assert(is_equal_approx(sim.state.settings.music_volume, 0.35))
	sim.set_setting("sound_enabled", false)
	assert(not sim.state.settings.sound_enabled)
	sim.set_sound_volume(1.5)
	assert(sim.state.settings.sound_volume == 1.0)
	sim.set_sound_volume(-0.5)
	assert(sim.state.settings.sound_volume == 0.0)
	sim.set_setting("music_enabled", false)
	assert(not sim.state.settings.music_enabled)
	sim.set_music_volume(1.5)
	assert(sim.state.settings.music_volume == 1.0)
	sim.set_music_volume(-0.5)
	assert(sim.state.settings.music_volume == 0.0)
	var era_years: Array[int] = [1984, 1992, 1998, 2005, 2013, 2018, 2024]
	for era in range(era_years.size()):
		sim.state.year = era_years[era]
		assert(sim.era_index() == era)
	var legacy = Sim.new()
	legacy.new_game()
	legacy.state.settings.erase("music_enabled")
	legacy.state.settings.erase("music_volume")
	legacy.migrate_state()
	assert(legacy.state.settings.music_enabled)
	assert(is_equal_approx(legacy.state.settings.music_volume, 0.35))

	print("AUDIO PASS · 5 cues / 7 unique era loops / PCM16 22050 Hz / loop bounds / throttle / independent mute / volume clamps / migration")
	audio.set_enabled(false)
	audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	for player in audio.players:
		player.stream = null
	audio.music_player.stream = null
	audio.free()
	watchdog.free()
	sim = null
	legacy = null
	quit(0)
