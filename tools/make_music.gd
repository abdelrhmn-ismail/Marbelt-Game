extends SceneTree
## Composes the background music loop and saves it to assets/audio/music.wav.
## Everything is synthesized here (original, no samples), so there is no third-party copyright.
## Usage: godot --headless --path . -s tools/make_music.gd
##
## 90 BPM, 16 bars in C major: Fmaj7 | Em7 | Dm7 | Cmaj9, two bars each, played twice
## (the second time with a different melody). Soft pad + round bass + marimba-like melody
## + a very light shaker. Note tails wrap around the end, so the loop is seamless.

const OUT := "res://assets/audio/music.wav"
const RATE := 22050
const BPM := 90.0
const BARS := 16

const CHORDS := [  # MIDI notes: pad voicing, bass root
	[[53, 57, 60, 64], 41],  # Fmaj7
	[[52, 55, 59, 62], 40],  # Em7
	[[50, 53, 57, 60], 38],  # Dm7
	[[48, 52, 55, 59, 62], 36],  # Cmaj9
]
const SCALE := [60, 62, 64, 67, 69, 72, 74, 76, 79]  # C pentatonic, melody range

var buf := PackedFloat32Array()
var total := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	var beat := 60.0 / BPM
	var bar := beat * 4.0
	total = int(BARS * bar * RATE)
	buf.resize(total)
	rng.seed = 2026

	for b in BARS:
		var chord: Array = CHORDS[(b / 2) % CHORDS.size()]
		var t0 := b * bar
		# pad: one long swell per two bars
		if b % 2 == 0:
			for n in chord[0]:
				_pad(t0, bar * 2.0, _hz(n), 0.045)
		# bass on beats 1 and 3 (and a pickup on the "and" of 4 every other bar)
		_bass(t0, _hz(chord[1]), 0.20)
		_bass(t0 + beat * 2.0, _hz(chord[1] + (7 if b % 2 == 1 else 0)), 0.15)
		if b % 2 == 1:
			_bass(t0 + beat * 3.5, _hz(chord[1] + 12), 0.10)
		# shaker on the off-beats
		for e in 4:
			_shaker(t0 + beat * (e + 0.5), 0.022)
	_melody(beat)

	var peak := 0.0
	for v in buf:
		peak = maxf(peak, absf(v))
	var gain := 0.8 / maxf(peak, 0.001)
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		data.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/audio"))
	s.save_to_wav(OUT)
	print("wrote %s  (%.1f s)" % [OUT, total / float(RATE)])
	quit()


func _melody(beat: float) -> void:
	var idx := 4
	for b in BARS:
		var chord: Array = CHORDS[(b / 2) % CHORDS.size()]
		if b % 8 == 7:
			continue  # breathe at the end of each phrase
		for e in 8:
			var on_beat := e % 2 == 0
			var p := 0.85 if e == 0 else (0.5 if on_beat else 0.28)
			if b >= 8:
				p *= 0.9
			if rng.randf() > p:
				continue
			idx = clampi(idx + [-2, -1, -1, 0, 1, 1, 2][rng.randi() % 7], 0, SCALE.size() - 1)
			var note: int = SCALE[idx]
			# on strong beats, snap to the nearest chord tone so it always sounds consonant
			if on_beat:
				note = _nearest_chord_tone(note, chord[0])
			_marimba(b * beat * 4.0 + e * beat * 0.5, _hz(note), 0.16 if on_beat else 0.11)


func _nearest_chord_tone(note: int, tones: Array) -> int:
	var best := note
	var dist := 99
	for t in tones:
		for o in [12, 24]:
			var d := absi(note - (t + o))
			if d < dist:
				dist = d
				best = t + o
	return best


func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


func _add(i: int, v: float) -> void:
	buf[i % total] += v


func _pad(t0: float, dur: float, f: float, vol: float) -> void:
	var s0 := int(t0 * RATE)
	var n := int((dur + 0.8) * RATE)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.6) * (1.0 if t < dur else maxf(0.0, 1.0 - (t - dur) / 0.8))
		var v := sin(TAU * f * t) + sin(TAU * f * 1.003 * t) * 0.7 + sin(TAU * f * 2.0 * t) * 0.15
		_add(s0 + i, v * env * vol)


func _bass(t0: float, f: float, vol: float) -> void:
	var s0 := int(t0 * RATE)
	var n := int(1.0 * RATE)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.01) * exp(-t * 3.2)
		_add(s0 + i, (sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t)) * env * vol)


func _marimba(t0: float, f: float, vol: float) -> void:
	var s0 := int(t0 * RATE)
	var n := int(0.9 * RATE)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.003)
		var v := sin(TAU * f * t) * exp(-t * 5.0) + 0.25 * sin(TAU * f * 3.9 * t) * exp(-t * 22.0)
		_add(s0 + i, v * env * vol)


func _shaker(t0: float, vol: float) -> void:
	var s0 := int(t0 * RATE)
	var n := int(0.05 * RATE)
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		var hp := x - prev  # crude high-pass: brighter "tss"
		prev = x
		_add(s0 + i, hp * exp(-t * 70.0) * vol)
