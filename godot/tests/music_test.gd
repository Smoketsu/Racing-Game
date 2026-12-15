extends SceneTree
## Run with godot --headless --path godot -s res://tests/music_test.gd
const Main = preload("res://scripts/main.gd")
const Sound = preload("res://scripts/sound.gd")
const C = preload("res://scripts/config.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _init() -> void:
	run.call_deferred()


func run() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	var songs := {}
	for course in Main.track_ids():
		check(Sound.COURSES.has(course), course + " missing soundtrack")
		sound.select_music(course)
		var song: AudioStreamOggVorbis = sound._music.stream
		check(song != null and song.loop, course + " needs a looping Ogg file")
		if song == null:
			continue
		check(absf(song.get_length() * song.bpm / 60.0 - 128.0) < .05, course + " loop length")
		songs[sound.song_title()] = true
		sound.start_music()
		check(sound._music.playing, course + " playback")
		sound.stop_music()
	check(songs.size() == 4, "Expected all four songs")
	sound.start_music()
	sound.lap_cue(true)
	await create_timer(1.2).timeout
	check(is_equal_approx(sound._music.pitch_scale, C.MUSIC_FAST), "Final lap speed")
	check(is_equal_approx(sound._music.volume_db, Sound.MUSIC_LEVELS[0]), "Restore volume")
	sound.stop_music()
	sound.music_level = 1
	sound.start_music()
	check(sound._music.pitch_scale == 1.0, "Restart resets tempo")
	check(sound._music.volume_db < Sound.MUSIC_LEVELS[0], "Low music setting")
	sound.music_level = 2
	sound.start_music()
	check(not sound._music.playing and not sound.muted, "Music off keeps effects enabled")
	sound.queue_free()
	await create_timer(.25).timeout
	print("Tested %d songs, %d music failures" % [songs.size(), failures])
	quit(1 if failures else 0)
