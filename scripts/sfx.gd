extends Node
## Small procedural sound effects, synthesized at startup. Autoloaded as `Sfx`.
## No audio files are used, so there is nothing with third-party copyright.
##
## Sounds: click (UI), pick (crate opened: wood knock + marble rattle),
## drop (glass plink into a tray), complete (tray filled chime),
## win (level complete jingle), error (soft bonk), fail (conveyor jammed).

const MIX_RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()
var _music: AudioStreamPlayer


func _ready() -> void:
	_rng.seed = 7
	_streams["click"] = _make(_click())
	_streams["pick"] = _make(_pick())
	_streams["drop"] = _make(_plink(1568.0, 0.5))
	_streams["complete"] = _make(_chime([1318.5, 1975.5], 0.09, 0.55, 0.30))
	_streams["win"] = _make(_chime([1046.5, 1318.5, 1568.0, 2093.0], 0.10, 0.9, 0.28))
	_streams["error"] = _make(_bonk(240.0, 150.0, 0.16, 0.35))
	_streams["fail"] = _make(_fail())
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# background music: an original loop made by tools/make_music.gd
	_music = AudioStreamPlayer.new()
	_music.volume_db = -11.0
	var song := load("res://assets/audio/music.wav") as AudioStreamWAV
	if song:
		song.loop_mode = AudioStreamWAV.LOOP_FORWARD
		song.loop_begin = 0
		song.loop_end = int(song.get_length() * song.mix_rate)
		_music.stream = song
	add_child(_music)
	update_music()


## Starts or stops the music to match the setting.
func update_music() -> void:
	if _music.stream == null:
		return
	if GameData.music_on and not _music.playing:
		_music.play()
	elif not GameData.music_on and _music.playing:
		_music.stop()


func play(sound: String, pitch: float = 1.0) -> void:
	if not GameData.sound_on or not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.play()


# ---------------------------------------------------------------- voices

## Bell-like glass tone: inharmonic partials with exponential decay.
func _bell(buf: PackedFloat32Array, start: float, freq: float, dur: float, vol: float) -> void:
	var partials := [[1.0, 1.0, 1.0], [2.76, 0.35, 2.2], [5.4, 0.12, 3.5]]  # ratio, gain, decay speed
	var s0 := int(start * MIX_RATE)
	var n := mini(int(dur * MIX_RATE), buf.size() - s0)
	for i in n:
		var t := float(i) / MIX_RATE
		var attack := minf(1.0, t / 0.002)
		var v := 0.0
		for p in partials:
			v += sin(TAU * freq * p[0] * t) * p[1] * exp(-t * p[2] * 6.0 / dur)
		buf[s0 + i] += v * attack * vol * 0.6


## Short filtered noise burst (wood / impact texture).
func _knock(buf: PackedFloat32Array, start: float, freq: float, dur: float, vol: float) -> void:
	var s0 := int(start * MIX_RATE)
	var n := mini(int(dur * MIX_RATE), buf.size() - s0)
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var env := exp(-t * 7.0 / dur)
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var body := sin(TAU * freq * t) * exp(-t * 5.0 / dur)
		buf[s0 + i] += (lp * 0.6 + body) * env * vol


func _buffer(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * MIX_RATE))
	return b


# ---------------------------------------------------------------- sounds

func _click() -> PackedFloat32Array:
	var b := _buffer(0.06)
	_bell(b, 0.0, 2200.0, 0.05, 0.4)
	return b


func _pick() -> PackedFloat32Array:
	var b := _buffer(0.32)
	_knock(b, 0.0, 190.0, 0.09, 0.32)  # crate lid
	var t := 0.035
	for k in 4:  # marbles rattling out
		_bell(b, t, _rng.randf_range(2300.0, 3100.0), 0.06, 0.16)
		t += _rng.randf_range(0.03, 0.05)
	return b


func _plink(freq: float, vol: float) -> PackedFloat32Array:
	var b := _buffer(0.22)
	_knock(b, 0.0, freq * 0.5, 0.015, 0.12)
	_bell(b, 0.0, freq, 0.2, vol)
	return b


func _chime(freqs: Array, step: float, note_len: float, vol: float) -> PackedFloat32Array:
	var b := _buffer(step * (freqs.size() - 1) + note_len)
	for k in freqs.size():
		_bell(b, k * step, freqs[k], note_len, vol)
	return b


func _bonk(f0: float, f1: float, dur: float, vol: float) -> PackedFloat32Array:
	var b := _buffer(dur)
	var phase := 0.0
	for i in b.size():
		var x := float(i) / b.size()
		phase += TAU * lerpf(f0, f1, x) / MIX_RATE
		b[i] = (sin(phase) + 0.2 * sin(phase * 2.0)) * minf(1.0, x * 60.0) * pow(1.0 - x, 2.0) * vol
	return b


func _fail() -> PackedFloat32Array:
	var b := _buffer(0.75)
	var notes := [659.25, 554.37, 440.0]
	for k in notes.size():
		_bell(b, k * 0.16, notes[k], 0.45, 0.30)
	return b


func _make(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.0
	for v in samples:
		peak = maxf(peak, absf(v))
	var gain := 1.0 if peak <= 0.95 else 0.95 / peak  # avoid clipping
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = MIX_RATE
	s.stereo = false
	s.data = data
	return s
