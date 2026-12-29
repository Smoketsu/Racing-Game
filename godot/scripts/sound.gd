extends Node
## Synthesised effects and engine loops, plus a stereo score for the player's course.
const C = preload("res://scripts/config.gd")
const SONGS := {
	"countertop": "Countertop Rush",
	"riptide": "Riptide Relay",
	"sunbeam": "Sunbeam Sprint",
	"zoomies": "Midnight Zoomies",
}
const COURSES := {
	"kitchen": "countertop", "cafe": "countertop", "vet": "countertop",
	"bath": "riptide", "petstore": "riptide", "laundry": "riptide",
	"backyard": "sunbeam", "living": "sunbeam", "bedroom": "sunbeam",
	"alley": "zoomies", "attic": "zoomies", "salon": "zoomies",
}
const MUSIC_LEVELS := [-9.0, -16.0, -80.0]  # full, low, off

const RATE := 22050  ## samples per second of everything generated here

var muted := false:
	set(v):
		muted = v
		AudioServer.set_bus_mute(0, muted or site_muted)
var site_muted := false:  ## the hosting website wants silence, whatever the player chose in the game
	set(v):
		site_muted = v
		AudioServer.set_bus_mute(0, muted or site_muted)
var _effects := {}  ## effect name -> its AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []  ## a few players shared by the effects, used in turn
var _next := 0  ## which of them plays the next effect
var _engine: AudioStreamPlayer
var _engine_loops := {}
var _road: AudioStreamPlayer
var _jet: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _screech: AudioStreamPlayer
var _music: AudioStreamPlayer

var _song := ""
var _transition: Tween
var music_level := 0:
	set(value):
		music_level = clampi(value, 0, 2)
		if _music:
			if music_level == 2:
				stop_music()
			_music.volume_db = MUSIC_LEVELS[music_level]


func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# Each effect: a list of notes [from Hz, to Hz, seconds, wave, delay].
	var recipes := {
		"double": [[659,659,.11,"triangle",0],[988,988,.18,"sine",.09]],
		"triple": [[659,659,.10,"triangle",0],[988,988,.12,"triangle",.08],[1318,1318,.25,"sine",.16]],
		"skim": [[1200,340,.18,"triangle",0],[880,1320,.22,"sine",.07]],
		"ready": [[390,580,.11,"triangle",0]],
		"perfect": [[540,830,.1,"triangle",0],[820,1210,.15,"sine",.06]],
		"touchdown": [[96,45,.14,"sine",0],[830,830,.12,"sine",.02],[1244,1244,.18,"triangle",.09]],
		"count": [[440, 440, 0.15, "square", 0]],
		"go": [[880, 880, 0.45, "square", 0]],
		"grip": [[1380, 680, .09, "triangle", 0], [270, 840, .24, "saw", .045]],
		"boost": [[250, 900, 0.35, "saw", 0]],
		"hit": [[600, 70, 0.45, "square", 0], [650, 1050, 0.12, "triangle", 0.15], [1050, 520, 0.3, "triangle", 0.27]],  # spin-out, then an indignant mew
		"pickup": [[660, 660, 0.08, "triangle", 0], [990, 990, 0.14, "triangle", 0.08]],
		"use": [[520, 780, 0.12, "triangle", 0]],
		"blue": [[550, 660, .11, "triangle", 0]],
		"amber": [[660, 880, .13, "triangle", 0]],
		"violet": [[880, 1320, .16, "triangle", 0], [1320, 1320, .12, "triangle", .08]],
		"trick": [[420, 1220, .26, "sine", 0], [630, 1830, .25, "sine", .06]],
		"draft": [[196, 392, .27, "triangle", 0], [392, 784, .23, "triangle", .11]],
		"bump": [[150, 44, .145, "triangle", 0], [92, 62, .08, "sine", .01]],
		"pop": [[180, 1100, .18, "triangle", 0], [740, 1480, .14, "sine", .10]],
		"jump": [[300, 600, 0.2, "sine", 0]],
		"land": [[140, 60, 0.18, "sine", 0]],
		"fall": [[500, 90, 0.5, "saw", 0]],
		"launch": [[200, 1200, 0.4, "saw", 0], [300, 1500, 0.3, "square", 0.05]],
		"lap": [[784, 784, 0.1, "triangle", 0], [1047, 1047, 0.18, "triangle", 0.1]],
		"final_lap": [[659, 659, 0.12, "square", 0], [784, 784, 0.12, "square", 0.1], [659, 659, 0.12, "square", 0.2], [784, 784, 0.12, "square", 0.3], [1047, 1047, 0.12, "square", 0.4]],
		"finish": [[523, 523, 0.2, "triangle", 0], [659, 659, 0.2, "triangle", 0.12], [784, 784, 0.2, "triangle", 0.24], [1047, 1047, 0.2, "triangle", 0.36]],
	}
	for name in recipes:
		var length := 0.0
		for n in recipes[name]:
			length = maxf(length, n[4] + n[2])
		var buffer := PackedFloat32Array()
		buffer.resize(int(length * RATE) + 1)
		for n in recipes[name]:
			_note(buffer, n[0], n[1], n[2], n[3], n[4], 0.25)
		_effects[name] = _wav(buffer, false)

	# Engine: one second of a soft low buzz, looped; its pitch follows the kart's speed.
	var purr := PackedFloat32Array()
	purr.resize(RATE)
	for i in RATE:
		var t := float(i) / RATE
		purr[i] = (fmod(t * 55.0, 1.0) - 0.5) * 0.25 * (0.8 + 0.2 * sin(t * TAU * 24.0))
	_engine = _loop(_wav(purr, true), -80.0)
	_engine_loops[""] = _engine.stream
	# Screech: looped hiss, turned up while drifting.
	var hiss := PackedFloat32Array()
	hiss.resize(RATE)
	var last := 0.0
	for i in RATE:
		last = last * 0.6 + randf_range(-1.0, 1.0) * 0.4  # a little smoothing takes the harshest edge off
		hiss[i] = last * 0.5
	_screech = _loop(_wav(hiss, true), -80.0)
	# Broad, soft rush with no extra sample downloads. Filter the tyre
	# noise a second time and taper the ends to keep the loop seamless.
	var air := PackedFloat32Array()
	air.resize(RATE)
	var soft := 0.0
	for i in RATE:
		soft = lerpf(soft,hiss[i],.14)
		air[i] = soft * minf(1.0,mini(i,RATE-1-i)/120.0)
	_wind = _loop(_wav(air,true),-80.0)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_LEVELS[music_level]
	add_child(_music)


## Mixes one note into a buffer: it slides from one pitch to another and fades out.
func _note(buffer: PackedFloat32Array, from: float, to: float, seconds: float, wave: String, delay: float, volume: float) -> void:
	var start := int(delay * RATE)
	var count := mini(int(seconds * RATE), buffer.size() - start)
	var phase := 0.0
	for i in count:
		var u := float(i) / count
		phase += from * pow(to / from, u) / RATE
		var x := fmod(phase, 1.0)
		var v := 0.0
		match wave:
			"square": v = 1.0 if x < 0.5 else -1.0
			"saw": v = 2.0 * x - 1.0
			"triangle": v = 4.0 * absf(x - 0.5) - 1.0
			_: v = sin(x * TAU)
		buffer[start + i] += v * volume * pow(1.0 - u, 2.0)


## Turns samples (-1 to 1) into a playable sound.
func _wav(buffer: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buffer.size() * 2)
	for i in buffer.size():
		bytes.encode_s16(i * 2, int(clampf(buffer[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = buffer.size()
	return wav


func _loop(stream: AudioStreamWAV, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.play()
	return p


## Plays an effect by name (see the recipes in _ready).
func play(name: String) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _effects[name]
	p.play()


## Bake each kart loop on first selection. Whole Hz components
## keep the one-second loop continuous. Reuse the normal engine player.
func select_engine(engine_id: String) -> void:
	if not _engine_loops.has(engine_id):
		var pcm := PackedFloat32Array()
		pcm.resize(RATE)
		for i in RATE:
			var t := TAU*i/RATE
			match engine_id:
				"can": # Metallic buzz over an uneven low chug.
					pcm[i] = (.065*sin(55*t)+.047*sin(110*t)+.024*sin(275*t))*(.82+.18*sin(17*t))
				"scratcher": # Lighter motor with a smooth rising whistle.
					pcm[i] = .061*sin(66*t)+.040*sin(132*t+.34*sin(11*t))+.017*sin(330*t)
				"litter": # Short, paired pulses through a low exhaust note.
					pcm[i] = (.084*sin(49*t)+.050*sin(147*t)+.024*sin(196*t))*(.72+.20*cos(16*t)+.08*cos(32*t))
		_engine_loops[engine_id] = _wav(pcm,true)
	if _engine.stream != _engine_loops[engine_id]:
		_engine.stream = _engine_loops[engine_id]
		_engine.play()


## Sets the purr from the kart's pace: 0 = stopped, 1 = top speed, above 1 = boosting. Pass -1 for silence.
func set_engine(pace: float, surge := 0.0, airborne := 0.0, feedback = null) -> void:
	if pace < 0:
		_engine.volume_db = -80
		_wind.volume_db = -80
		return
	var rpm := clampf(pace,0.0,1.45)
	_engine.pitch_scale = .8 + rpm*1.52 + .24*surge + .09*airborne
	_engine.volume_db = -14.0 + rpm*3.6 - airborne*3.0
	var rush := clampf(smoothstep(.46,1.32,rpm)+.37*surge+.34*airborne,0.0,1.0)
	_wind.volume_db = linear_to_db(maxf(.0001,rush*.32))
	_wind.pitch_scale = .65+.58*rush
	if feedback:
		_engine.pitch_scale *= feedback.voice
		_wind.pitch_scale += .18*feedback.flow + .16*feedback.kick
		_wind.volume_db += 2.8*feedback.flow + 2.0*feedback.kick


## Layer the tyre rhythm and boost harmonics over the existing engine.
## Build these two loops only when the player starts a race.
func speed_sound(k, dt: float) -> void:
	if not k:
		if _road and _road.playing:
			_road.stop()
			_jet.stop()
		return
	if not _road:
		var tyre := PackedFloat32Array()
		var turbine := PackedFloat32Array()
		tyre.resize(RATE)
		turbine.resize(RATE)
		for i in RATE:
			var t := float(i)/RATE
			var strike := fmod(8.0*t,1.0)
			tyre[i] = exp(-9*strike)*(.36*sin(TAU*176*t)+.12*sin(TAU*424*t))
			turbine[i] = .24*sin(TAU*164*t)+.14*sin(TAU*246*t)+.06*sin(TAU*492*t)
		_road = _loop(_wav(tyre,true),-80.0)
		_jet = _loop(_wav(turbine,true),-80.0)
	if not _road.playing:
		_road.play()
		_jet.play()
	var pace := clampf(k.speed/C.MAX_SPEED,0.0,1.4)
	var road: int = k.feedback.road
	var ease := 1.0-exp(-14*dt)
	var intensity: float = [0.0,.105,.25,.20,.16,.36,.075,.17][road]
	var pitch: float = [1.0,C.MAX_SPEED/48.0,.66,.81,1.55,.48,.51,.39][road]
	# Eight tyre strikes per loop, one for each six-metre tile seam.
	_road.pitch_scale = maxf(.2,pitch*pace)
	_road.volume_linear = lerpf(_road.volume_linear,pace*intensity,ease)
	_jet.pitch_scale = lerpf(_jet.pitch_scale,(.92+pace*.33+.70*k.feedback.pull)*k.feedback.voice,ease)
	_jet.volume_linear = lerpf(_jet.volume_linear,k.feedback.pull*.38,ease)


## Turns the drift screech up (0-1) or off (0).
func set_screech(amount: float) -> void:
	_screech.volume_db = -80.0 if amount <= 0.0 else -26.0 + amount * 10.0


## Load only the selected song. The import settings loop at the bar boundary.
func select_music(course: String) -> void:
	var song: String = COURSES.get(course, "countertop")
	if song == _song:
		return
	stop_music()
	_song = song
	_music.stream = load("res://music/%s.ogg" % song)


func song_title() -> String:
	return SONGS.get(_song, "")


func start_music(final_lap := false) -> void:
	if muted or music_level == 2 or not _music.stream or _music.playing:
		return
	_music.pitch_scale = C.MUSIC_FAST if final_lap else 1.0
	_music.volume_db = MUSIC_LEVELS[music_level]
	_music.play()


func stop_music() -> void:
	if _transition:
		_transition.kill()
	_music.stop()


## Make room for the lap chime, then accelerate in place without restarting the song.
func lap_cue(final_lap: bool) -> void:
	play("final_lap" if final_lap else "lap")
	if not _music.playing:
		return
	if _transition:
		_transition.kill()
	var volume: float = MUSIC_LEVELS[music_level]
	_transition = create_tween()
	_transition.tween_property(_music, "volume_db", volume - 4.0, .045)
	if final_lap:
		_transition.tween_property(_music, "pitch_scale", C.MUSIC_FAST, .52)
	_transition.tween_property(_music, "volume_db", volume, .35)
