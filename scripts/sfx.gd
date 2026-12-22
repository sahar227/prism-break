extends Node
## Pooled audio with rate limiting, plus layered music that crossfades calm <-> combat <-> boss.

var _s := {}
var _p2: Array[AudioStreamPlayer] = []
var _p3: Array[AudioStreamPlayer3D] = []
var _i2 := 0
var _i3 := 0
var _last := {}
var _voice: AudioStreamPlayer
var _mus := {}
var _want := {mus_a_calm = 0.0, mus_a_hot = 0.0, mus_b_calm = 0.0, mus_b_hot = 0.0, mus_boss = 0.0}
var tune := "a"          # which of the two songs is playing
var _mode := ""
var _loops := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX", "Voice"]:
		AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 700
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), lp); AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 0, false)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in 22:
		var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); _p2.append(p)
	for i in 26:
		var p := AudioStreamPlayer3D.new(); p.bus = "SFX"; p.unit_size = 14; p.max_distance = 140; p.attenuation_filter_cutoff_hz = 12000; add_child(p); _p3.append(p)
	_voice = AudioStreamPlayer.new(); _voice.bus = "Voice"; add_child(_voice)
	for n in _want:
		var st := _snd(n)
		if st is AudioStreamOggVorbis: st.loop = true; AudioServer.register_stream_as_sample(st)
		elif st: st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_begin = 0; st.loop_end = int(st.get_length() * st.mix_rate)
		var p := AudioStreamPlayer.new(); p.stream = st; p.bus = "Music"; p.volume_db = -70; add_child(p); _mus[n] = p

func _snd(n: String) -> AudioStream:
	if not _s.has(n):
		var path := "res://assets/audio/%s.wav" % n
		if G.web and n.begins_with("mus_"): path = "res://assets/audio/web/%s.ogg" % n
		_s[n] = load(path) if ResourceLoader.exists(path) else null
		if _s[n] == null: push_warning("missing sound " + n)
	return _s[n]

func _gate(n: String, ms: int) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last.get(n, -1000) < ms: return false
	_last[n] = now; return true

func play(n: String, db := 0.0, pitch := 1.0, vary := 0.05) -> void:
	if not _gate(n, 28): return
	var st := _snd(n)
	if st == null: return
	var p := _p2[_i2]; _i2 = (_i2 + 1) % _p2.size()
	p.stream = st; p.volume_db = db - 4; p.pitch_scale = maxf(0.1, pitch * randf_range(1 - vary, 1 + vary)); p.play()

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0, vary := 0.08) -> void:
	if not _gate(n, 35): return
	var st := _snd(n)
	if st == null: return
	var p := _p3[_i3]; _i3 = (_i3 + 1) % _p3.size()
	p.stream = st; p.global_position = pos; p.volume_db = db; p.pitch_scale = maxf(0.1, pitch * randf_range(1 - vary, 1 + vary)); p.play()

func say(n: String) -> void:
	var st := _snd(n)
	if st: _voice.stream = st; _voice.volume_db = 1.0; _voice.play()

func loop(n: String, on: bool, db := -6.0, pitch := 1.0) -> void:
	if not _loops.has(n):
		if not on: return
		var st: AudioStreamWAV = _snd(n).duplicate(); st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = int(st.get_length() * st.mix_rate)
		var p := AudioStreamPlayer.new(); p.stream = st; p.bus = "SFX"; add_child(p); _loops[n] = p
	var q: AudioStreamPlayer = _loops[n]
	q.volume_db = db; q.pitch_scale = pitch
	if on and not q.playing: q.play()
	elif not on and q.playing: q.stop()

func music(mode: String) -> void:
	_mode = mode
	for n in _want: _want[n] = 0.0
	match mode:
		"calm": _want["mus_%s_calm" % tune] = 0.9
		"hot": _want["mus_%s_calm" % tune] = 0.5; _want["mus_%s_hot" % tune] = 0.9
		"boss": _want.mus_boss = 1.0
	if mode == "boss": _mus.mus_boss.play()
	elif mode != "none" and not _mus["mus_%s_calm" % tune].playing: _mus["mus_%s_calm" % tune].play(); _mus["mus_%s_hot" % tune].play()   # both layers start together and stay in step
## The next room gets the other song.
func next_tune() -> void: tune = "b" if tune == "a" else "a"

var _muf := 1.0
func muffle(on: bool) -> void:
	_muf = 0.4 if on and G.web else 1.0   # browsers play samples without bus effects
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 0, on)

func _process(d: float) -> void:
	var rd := d / maxf(Engine.time_scale, 0.01)
	for n in _mus:
		var p: AudioStreamPlayer = _mus[n]
		var cur := db_to_linear(p.volume_db)
		cur = move_toward(cur, _want[n] * _muf, rd * 0.9)
		p.volume_db = linear_to_db(maxf(cur, 0.0003))
		if cur <= 0.0005 and _want[n] == 0.0 and p.playing and (_mode in ["boss", "none"] or not n.begins_with("mus_" + tune)): p.stop()
	if Engine.time_scale < 0.6 and Engine.time_scale > 0.1:
		for n in _mus: _mus[n].pitch_scale = move_toward(_mus[n].pitch_scale, 0.72, rd * 2)
	else:
		for n in _mus: _mus[n].pitch_scale = move_toward(_mus[n].pitch_scale, 1.0, rd * 2)
