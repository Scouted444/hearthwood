extends Node
## Tiny synthesizer: all sound effects and the music-box soundtrack are generated in code.

const RATE := 22050
const MRATE := 16000
var sounds := {}
var pool: Array = []
var music: AudioStreamPlayer
var _thread: Thread
var _music_stream: AudioStreamWAV
var ambient := {}
var _amb_target := {}

func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	music = AudioStreamPlayer.new()
	add_child(music)
	sounds["pop"] = _wav(_sweep(520.0, 1100.0, 0.11, 0.5))
	sounds["click"] = _wav(_bell(1400.0, 0.05, 0.25))
	sounds["chop"] = _wav(_mix(_noise(0.14, 0.55, 0.35), _sweep(160.0, 90.0, 0.14, 0.6)))
	sounds["mine"] = _wav(_mix(_bell(1900.0, 0.12, 0.35), _noise(0.08, 0.4, 0.8)))
	sounds["splash"] = _wav(_noise(0.45, 0.45, 0.15))
	sounds["cast"] = _wav(_noise(0.25, 0.25, 0.6))
	sounds["bite"] = _wav(_seq([[988.0, 0.0], [1318.0, 0.08]], 0.35, 0.45))
	sounds["catch"] = _wav(_seq([[523.0, 0.0], [659.0, 0.09], [784.0, 0.18], [1046.0, 0.27]], 0.9, 0.4))
	sounds["task"] = _wav(_seq([[784.0, 0.0], [988.0, 0.1], [1174.0, 0.2], [1568.0, 0.32]], 1.1, 0.4))
	sounds["place"] = _wav(_mix(_sweep(220.0, 150.0, 0.12, 0.6), _noise(0.06, 0.3, 0.5)))
	sounds["craft"] = _wav(_seq([[659.0, 0.0], [880.0, 0.1]], 0.5, 0.4))
	sounds["eat"] = _wav(_mix(_noise(0.07, 0.35, 0.3), _shift(_noise(0.07, 0.35, 0.3), 0.14)))
	sounds["fail"] = _wav(_sweep(400.0, 220.0, 0.3, 0.4))
	sounds["chat"] = _wav(_bell(1320.0, 0.15, 0.25))
	sounds["step"] = _wav(_mix(_noise(0.07, 0.22, 0.25), _sweep(130.0, 80.0, 0.07, 0.22)))
	for i in 4:
		sounds["chirp%d" % i] = _wav(_chirp(i))
	for n in ["crickets", "rain", "water", "fire", "wind"]:
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -80.0
		add_child(ap)
		ambient[n] = ap
		_amb_target[n] = 0.0
	apply_volume()
	if not OS.has_feature("headless") and DisplayServer.get_name() != "headless":
		_thread = Thread.new()
		_thread.start(_build_music)

func _build_music() -> void:
	var loops := {"crickets": _crickets(), "rain": _rain_loop(), "water": _water_loop(), "fire": _fire_loop(), "wind": _wind_loop()}
	call_deferred("_ambient_ready", loops)
	var s := _make_music()
	call_deferred("_music_ready", s)

func _ambient_ready(loops: Dictionary) -> void:
	for n in loops.keys():
		var ap: AudioStreamPlayer = ambient[n]
		ap.stream = _wav(loops[n], true)
		ap.play()

func _music_ready(samples: PackedFloat32Array) -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	_music_stream = _wav(samples, true, MRATE)
	music.stream = _music_stream
	music.play()

func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()

func apply_volume() -> void:
	var sv := float(Game.settings.get("sfx", 0.8))
	for p in pool:
		p.volume_db = linear_to_db(max(sv, 0.001))
	music.volume_db = linear_to_db(max(float(Game.settings.get("music", 0.5)) * 0.6, 0.001))

func play(name: String, pitch: float = 1.0, vol: float = 1.0) -> void:
	if not sounds.has(name):
		return
	var sv := float(Game.settings.get("sfx", 0.8))
	for p in pool:
		if not p.playing:
			p.stream = sounds[name]
			p.pitch_scale = pitch * randf_range(0.95, 1.05)
			p.volume_db = linear_to_db(maxf(sv * vol, 0.001))
			p.play()
			return

## Set how loud an ambient loop should be (0..1); it fades smoothly.
func set_ambient(name: String, v: float) -> void:
	_amb_target[name] = clampf(v, 0.0, 1.0)

func _process(delta: float) -> void:
	var sv := float(Game.settings.get("sfx", 0.8))
	for n in ambient.keys():
		var ap: AudioStreamPlayer = ambient[n]
		var cur := db_to_linear(ap.volume_db)
		var tgt := float(_amb_target[n]) * sv
		cur = move_toward(cur, tgt, delta * 0.5)
		ap.volume_db = linear_to_db(maxf(cur, 0.0001))

# ---------------------------------------------------------------- ambience synthesis
func _chirp(v: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + v
	var out := PackedFloat32Array()
	out.resize(int(0.7 * RATE))
	var t0 := 0.0
	for k in rng.randi_range(2, 5):
		var dur := rng.randf_range(0.04, 0.09)
		var f0 := rng.randf_range(2600.0, 3400.0)
		var f1 := f0 + rng.randf_range(-900.0, 1400.0)
		var n := int(dur * RATE)
		var ph := 0.0
		var off := int(t0 * RATE)
		for i in n:
			var t := float(i) / n
			ph += TAU * lerpf(f0, f1, t) / RATE
			if off + i < out.size():
				out[off + i] += sin(ph) * sin(t * PI) * 0.35
		t0 += dur + rng.randf_range(0.02, 0.08)
	return out

func _crickets() -> PackedFloat32Array:
	var n := int(4.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for c in 3:
		var f := 4300.0 + c * 450.0
		var period := 0.55 + c * 0.17
		var t0 := rng.randf() * period
		while t0 < 4.0 - 0.2:
			var off := int(t0 * RATE)
			var len2 := int(0.12 * RATE)
			for i in len2:
				var t := float(i) / RATE
				var gate := 0.5 + 0.5 * sin(TAU * 32.0 * t)
				if off + i < n:
					out[off + i] += sin(TAU * f * t) * gate * sin(float(i) / len2 * PI) * 0.12
			t0 += period
	return out

func _rain_loop() -> PackedFloat32Array:
	var n := int(3.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)
		lp2 = lerpf(lp2, lp, 0.5)
		var drop := 0.0
		if randf() < 0.002:
			drop = randf_range(0.3, 0.6)
		out[i] = lp2 * 0.35 + drop
	return out

func _water_loop() -> PackedFloat32Array:
	var n := int(5.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.04)
		var swell := 0.5 + 0.5 * sin(TAU * t / 2.5)
		out[i] = lp * 1.6 * swell
	return out

func _fire_loop() -> PackedFloat32Array:
	var n := int(3.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var crack := 0.0
	for i in n:
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.03)
		if randf() < 0.0012:
			crack = randf_range(0.4, 0.9)
		crack *= 0.985
		out[i] = lp * 0.9 + randf_range(-1.0, 1.0) * crack * 0.5
	return out

func _wind_loop() -> PackedFloat32Array:
	var n := int(6.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.02)
		out[i] = lp * 1.4 * (0.6 + 0.4 * sin(TAU * t / 6.0))
	return out

# ---------------------------------------------------------------- synthesis helpers
func _wav(samples: PackedFloat32Array, loop: bool = false, rate: int = RATE) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in samples.size():
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func _sweep(f0: float, f1: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		ph += TAU * lerpf(f0, f1, t) / RATE
		out[i] = sin(ph) * vol * pow(1.0 - t, 2.0) * minf(1.0, i / 60.0)
	return out

func _bell(f: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 6.0 / dur) * minf(1.0, i / 40.0)
		out[i] = (sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.0 * t) + 0.15 * sin(TAU * f * 3.01 * t)) * env * vol
	return out

func _noise(dur: float, vol: float, bright: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		lp = lerpf(lp, randf_range(-1.0, 1.0), bright)
		out[i] = lp * vol * pow(1.0 - t, 2.0)
	return out

func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var n := maxi(a.size(), b.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var v := 0.0
		if i < a.size():
			v += a[i]
		if i < b.size():
			v += b[i]
		out[i] = v
	return out

func _shift(a: PackedFloat32Array, secs: float) -> PackedFloat32Array:
	var pad := int(secs * RATE)
	var out := PackedFloat32Array()
	out.resize(pad + a.size())
	for i in a.size():
		out[pad + i] = a[i]
	return out

func _seq(notes: Array, dur: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	for nt in notes:
		var b := _bell(float(nt[0]), dur * 0.6, vol)
		var off := int(float(nt[1]) * RATE)
		for i in b.size():
			if off + i < out.size():
				out[off + i] += b[i]
	return out

# ---------------------------------------------------------------- music box soundtrack
func _note_freq(semi: int) -> float:
	return 261.63 * pow(2.0, semi / 12.0)

func _add_tone(buf: PackedFloat32Array, start: float, dur: float, freq: float, vol: float, kind: int) -> void:
	var s0 := int(start * MRATE)
	var n := int(dur * MRATE)
	for i in n:
		var idx := s0 + i
		if idx >= buf.size():
			idx -= buf.size()
		var t := float(i) / MRATE
		var v := 0.0
		if kind == 0:
			var env := exp(-t * 3.2) * minf(1.0, i / 30.0)
			v = (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 2.0 * t) + 0.08 * sin(TAU * freq * 4.0 * t)) * env
		elif kind == 1:
			var env2 := minf(1.0, t * 2.5) * minf(1.0, (dur - t) * 2.0)
			v = (sin(TAU * freq * t) + 0.2 * sin(TAU * freq * 1.003 * t)) * env2
		else:
			var env3 := exp(-t * 2.0) * minf(1.0, i / 60.0)
			v = sin(TAU * freq * t) * env3
		buf[idx] += v * vol

func _make_music() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var beat := 60.0 / 76.0
	var bars := 16
	var total := bars * 4 * beat
	var buf := PackedFloat32Array()
	buf.resize(int(total * MRATE))
	# C - Am - F - G   (semitones from C4)
	var chords := [[0, 4, 7], [-3, 0, 4], [-7, -3, 0], [-5, -1, 2]]
	var penta := [0, 2, 4, 7, 9, 12, 14, 16]
	var last := 4
	for bar in bars:
		var ch: Array = chords[bar % 4]
		var t0 := bar * 4 * beat
		for c in ch:
			_add_tone(buf, t0, 4 * beat, _note_freq(int(c) - 12), 0.06, 1)
		_add_tone(buf, t0, 2 * beat, _note_freq(int(ch[0]) - 24), 0.12, 2)
		_add_tone(buf, t0 + 2 * beat, 2 * beat, _note_freq(int(ch[0]) - 24 + 7), 0.09, 2)
		var steps := [0.0, 1.0, 1.5, 2.0, 3.0] if bar % 2 == 0 else [0.0, 0.5, 1.0, 2.0, 2.5, 3.0]
		for st in steps:
			if rng.randf() < 0.18 and st > 0.0:
				continue
			var note: int
			if st == 0.0:
				note = int(ch[rng.randi() % 3]) + 12
				if note < 7:
					note += 12
			else:
				var idx := clampi(penta.find(last) + rng.randi_range(-2, 2), 0, penta.size() - 1)
				note = int(penta[idx]) + 7
			last = clampi(note - 7, 0, 16)
			if penta.find(last) < 0:
				last = 4
			_add_tone(buf, t0 + float(st) * beat, beat * 1.6, _note_freq(note), 0.16, 0)
	for i in buf.size():
		buf[i] = clampf(buf[i], -1.0, 1.0)
	return buf
