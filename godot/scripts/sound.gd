extends Node
## All sound, synthesised when the game starts, so there are no audio files: effects, the engine purr,
## the drift screech and a looping tune.

const RATE := 22050  ## samples per second of everything generated here

var muted := false:
	set(v):
		muted = v
		AudioServer.set_bus_mute(0, v)
var _effects := {}  ## effect name -> its AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []  ## a few players shared by the effects, used in turn
var _next := 0  ## which of them plays the next effect
var _engine: AudioStreamPlayer
var _screech: AudioStreamPlayer
var _music: AudioStreamPlayer

# The tune: one entry per half beat, a step of a five-note scale (0 = key note, 5 = an octave up) or -1 for a rest.
const SCALE := [0, 2, 4, 7, 9]
const LEAD := [0, -1, 2, 3, 4, -1, 3, 2, 0, -1, 2, 4, 5, 4, 3, -1, 2, -1, 3, 4, 5, -1, 4, 3, 2, 3, 2, 0, 1, -1, 0, -1]
const BASS := [0, -1, 0, -1, 3, -1, 3, -1, 0, -1, 0, -1, 4, -1, 4, -1, 2, -1, 2, -1, 3, -1, 3, -1, 0, -1, 3, -1, 4, -1, 4, -1]
const HALF_BEAT := 0.227  ## seconds per half beat at normal speed (132 beats per minute)


func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# Each effect: a list of notes [from Hz, to Hz, seconds, wave, delay].
	var recipes := {
		"count": [[440, 440, 0.15, "square", 0]],
		"go": [[880, 880, 0.45, "square", 0]],
		"boost": [[250, 900, 0.35, "saw", 0]],
		"hit": [[600, 70, 0.45, "square", 0], [650, 1050, 0.12, "triangle", 0.15], [1050, 520, 0.3, "triangle", 0.27]],  # spin-out, then an indignant mew
		"pickup": [[660, 660, 0.08, "triangle", 0], [990, 990, 0.14, "triangle", 0.08]],
		"use": [[520, 780, 0.12, "triangle", 0]],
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
	# Screech: looped hiss, turned up while drifting.
	var hiss := PackedFloat32Array()
	hiss.resize(RATE)
	var last := 0.0
	for i in RATE:
		last = last * 0.6 + randf_range(-1.0, 1.0) * 0.4  # a little smoothing takes the harshest edge off
		hiss[i] = last * 0.5
	_screech = _loop(_wav(hiss, true), -80.0)
	# Music: the whole tune rendered once; playing it faster or slower changes its key.
	var tune := PackedFloat32Array()
	tune.resize(int(LEAD.size() * HALF_BEAT * RATE))
	for i in LEAD.size():
		if LEAD[i] >= 0:
			_note(tune, _pitch(LEAD[i], 2.0), _pitch(LEAD[i], 2.0), HALF_BEAT * 0.9, "square", i * HALF_BEAT, 0.09)
		if BASS[i] >= 0:
			_note(tune, _pitch(BASS[i], 0.5), _pitch(BASS[i], 0.5), HALF_BEAT * 1.6, "triangle", i * HALF_BEAT, 0.2)
	_music = AudioStreamPlayer.new()
	_music.stream = _wav(tune, true)
	_music.volume_db = -8.0
	add_child(_music)


## The pitch of a step of the scale, in an octave (1 = the octave of middle C).
func _pitch(step: int, octave: float) -> float:
	return 261.6 * octave * pow(2.0, (SCALE[step % 5] + 12 * (step / 5)) / 12.0)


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


## Sets the purr from the kart's pace: 0 = stopped, 1 = top speed, above 1 = boosting. Pass -1 for silence.
func set_engine(pace: float) -> void:
	_engine.pitch_scale = 0.8 + maxf(0.0, pace) * 1.6
	_engine.volume_db = -80.0 if pace < 0.0 else -14.0 + pace * 4.0


## Turns the drift screech up (0-1) or off (0).
func set_screech(amount: float) -> void:
	_screech.volume_db = -80.0 if amount <= 0.0 else -26.0 + amount * 10.0


## Starts the music at a pitch (see MUSIC_KEYS in config.gd), or stops it with 0.
func music(pitch: float) -> void:
	if pitch <= 0.0:
		_music.stop()
		return
	_music.pitch_scale = pitch
	if not _music.playing:
		_music.play()
