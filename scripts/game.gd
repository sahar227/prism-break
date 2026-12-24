extends Node
## Global state: settings, stats, style meter, time control, model loading.

const RAINBOW: Array[Color] = [Color(1, 0.16, 0.42), Color(1, 0.5, 0.05), Color(1, 0.86, 0.1), Color(0.15, 0.9, 0.42), Color(0.1, 0.7, 1), Color(0.55, 0.25, 1), Color(1, 0.3, 0.85)]
const RANKS := ["PALE", "TINTED", "VIVID", "BLAZING", "PRISMATIC"]
const RANK_AT := [0.0, 60.0, 160.0, 300.0, 480.0]
const L_WORLD := 1
const L_PLAYER := 2
const L_ENEMY := 4
const L_FIELD := 8

var player: Node = null
var level: Node = null
var hud: Node = null
var shots: Node = null
var playing := false

var sens := 0.22
var fov := 100.0
var vol := 0.8
var music_vol := 0.7
var shake_on := true
var fullscreen := false

var time := 0.0
var kills := 0
var deaths := 0
var fired := 0
var landed := 0
var style := 0.0
var rank := 0
var best_rank := 0
var score := 0
var _last_kill := -10.0
var _multi := 0
var _last_weapon := -1
var _said := {}

var _stop_until := 0
var _slow_until := 0
var _slow := 1.0
var _models := {}
var warmed := false
var keep := []
var web := OS.has_feature("web") or "--web" in OS.get_cmdline_user_args()   # browser build (or --web to preview it on the desktop)
var quality := 0            # browser only. 0 auto, 1 low, 2 medium, 3 high
var res := 1.0              # current 3D resolution scale
var _qt := 0.0
var _qn := 0
var _good := 0.0
var _cap := 1.0
var bot := false
var again := -1             # restart straight into a run with this hero
var test := false           # --keys: input test, headless, saves nothing
var test_step := 0
var frozen := 0.0          # Still Life: enemies and their bullets hold still

signal styled(label: String, pts: int)
signal ranked(rank: int)

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_load()
	_bind()
	bot = "--bot" in OS.get_cmdline_user_args()
	if web: Engine.physics_ticks_per_second = 60; _res_start.call_deferred()

func _bind() -> void:
	var keys := {fwd = [KEY_W, KEY_UP], back = [KEY_S, KEY_DOWN], left = [KEY_A, KEY_LEFT], right = [KEY_D, KEY_RIGHT], jump = [KEY_SPACE],
		dash = [KEY_SHIFT], slide = [KEY_C] if web else [KEY_CTRL, KEY_C], grapple = [KEY_E], over = [KEY_Q], kick = [KEY_F], reload = [KEY_R], w1 = [KEY_1], w2 = [KEY_2], w3 = [KEY_3], w4 = [KEY_4], w5 = [KEY_5], w6 = [KEY_6], w7 = [KEY_7], w8 = [KEY_8], w9 = [KEY_9]}
	for k in keys:
		InputMap.add_action(k)
		for c in keys[k]:
			var e := InputEventKey.new(); e.physical_keycode = c; InputMap.action_add_event(k, e)
	for m in [["fire", MOUSE_BUTTON_LEFT], ["alt", MOUSE_BUTTON_RIGHT], ["next", MOUSE_BUTTON_WHEEL_DOWN], ["prev", MOUSE_BUTTON_WHEEL_UP]]:
		InputMap.add_action(m[0])
		var e := InputEventMouseButton.new(); e.button_index = m[1]; InputMap.action_add_event(m[0], e)

func keys(t: String) -> String: return t.replace("CTRL", "C") if web else t   # Ctrl+W would close the browser tab

# --- browser quality: 3D resolution follows the frame rate, the HUD always stays sharp
func _res_start() -> void:
	var px: Vector2 = get_viewport().get_visible_rect().size if DisplayServer.get_name() == "headless" else Vector2(DisplayServer.window_get_size())
	_cap = clampf(sqrt(2100000.0 / maxf(px.x * px.y, 1.0)), 0.5, 1.0); _set_res([_cap, 0.55, 0.75, 1.0][quality])
func _set_res(v: float) -> void:
	res = clampf(v, 0.5, 1.0); get_viewport().scaling_3d_scale = res; _qt = 0.0; _qn = 0
	if level and level.sun: level.sun.shadow_enabled = quality != 1; level.env.glow_enabled = not (quality == 0 and res <= 0.5)
func _auto(rd: float) -> void:
	if rd > 0.25: return         # loading or a hidden tab
	_qt += rd; _qn += 1
	if _qt < 1.5: return
	var ms := _qt / _qn * 1000.0; _good = _good + _qt if ms < 18.5 else 0.0; _qt = 0.0; _qn = 0
	if ms > 21.0 and res > 0.5: _cap = maxf(0.5, res - 0.05); _set_res(res - (0.2 if ms > 30.0 else 0.1))
	elif _good > 12.0 and res < _cap - 0.01: _good = 0.0; _set_res(minf(_cap, res + 0.05))

func reset_run() -> void:
	time = 0.0; kills = 0; deaths = 0; fired = 0; landed = 0; style = 0.0; rank = 0; best_rank = 0; score = 0; _said.clear(); frozen = 0.0

func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	var ts := 1.0
	if now < _slow_until: ts = _slow
	if now < _stop_until: ts = 0.04
	Engine.time_scale = ts
	if web and quality == 0 and playing and not get_tree().paused: _auto(_rd())
	if playing and not get_tree().paused:
		time += _d
		style = maxf(0.0, style - _d * (7.0 + rank * 7.0))
		var r := 0
		for i in RANK_AT.size():
			if style >= RANK_AT[i]: r = i
		if r != rank:
			if r > rank:
				ranked.emit(r)
				Sfx.play("combo", -4, 1.0 + r * 0.08)
				if r >= 2 and not _said.has(r):
					_said[r] = true; Sfx.say(["", "", "v_vivid", "v_blazing", "v_prismatic"][r])
			rank = r; best_rank = maxi(best_rank, r)

var _lt := 0
func _rd() -> float: var n := Time.get_ticks_usec(); var r := (n - _lt) / 1e6; _lt = n; return r
func grabbed() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or test and not get_tree().paused
func hitstop(ms: int) -> void: _stop_until = maxi(_stop_until, Time.get_ticks_msec() + ms)
func slowmo(scale: float, ms: int) -> void: _slow = scale; _slow_until = Time.get_ticks_msec() + ms

func add_style(label: String, pts: int) -> void:
	style = minf(style + pts, 620.0); score += pts * 10 * (rank + 1)
	styled.emit(label, pts)

func on_kill(kind: String, info: Dictionary) -> void:
	kills += 1
	var pts: int = {skitter = 18, trooper = 28, wisp = 24, lancer = 34, lobber = 32, roller = 32, warden = 38, brute = 60}.get(kind, 25)
	var label: String = kind.to_upper()
	add_style(label, pts)
	var now := time
	_multi = _multi + 1 if now - _last_kill < 1.6 else 1
	_last_kill = now
	if _multi >= 2: add_style(["", "", "DOUBLE", "TRIPLE", "QUAD", "CHROMA STORM"][mini(_multi, 5)], 12 * _multi)
	if player:
		if player.wallrunning: add_style("WALLRUN KILL", 30)
		elif not player.is_on_floor(): add_style("AIRBORNE", 14)
		elif player.sliding: add_style("SLIDE KILL", 14)
		var w: int = info.get("weapon", -1)
		if w >= 0 and w != _last_weapon and _last_weapon >= 0: add_style("FRESH COLOR", 12)
		if w >= 0: _last_weapon = w
	if info.get("tag", "") != "": add_style(info.tag, 25)

func model(n: String) -> Node3D:
	if not _models.has(n): _models[n] = load("res://assets/models/%s.glb" % n)
	var s: Node3D = _models[n].instantiate()
	for m in meshes(s):
		for i in m.mesh.get_surface_count():
			var mat: Material = m.mesh.surface_get_material(i)
			if web and mat is StandardMaterial3D and mat.has_meta("toon"): m.mesh.surface_set_material(i, mat.get_meta("toon")); continue   # several meshes share one material
			if mat is StandardMaterial3D and not mat.has_meta("tuned"):
				mat.set_meta("tuned", true)
				mat.vertex_color_use_as_albedo = false
				var nm: String = mat.resource_name
				if nm.begins_with("glow"):
					mat.emission_enabled = true; mat.emission = mat.albedo_color; mat.emission_energy_multiplier = 1.5
				elif nm == "dark":
					mat.albedo_color = Color(0.1, 0.09, 0.17); mat.metallic = 0.35; mat.rim_enabled = true; mat.rim = 0.9; mat.rim_tint = 0.15
				elif nm == "gold": mat.metallic = 0.7
				elif nm.begins_with("glass") and n.begins_with("hero"): mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.albedo_color.a = 0.2
				if web: var tn := _toon(mat); mat.set_meta("toon", tn); m.mesh.surface_set_material(i, tn)
	return s

## Browser: swap the general lit material for our light one before it ever gets compiled.
func _toon(m: StandardMaterial3D) -> ShaderMaterial:
	var t := ShaderMaterial.new(); t.shader = load("res://shaders/toon_%s.gdshader" % ("glass" if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else "solid")); t.resource_name = m.resource_name; t.set_meta("tuned", true)
	t.set_shader_parameter("metal", m.metallic); t.set_shader_parameter("rough", m.roughness); t.set_shader_parameter("rim", m.rim if m.rim_enabled else 0.0)
	tint(t, m.albedo_color, m.emission if m.emission_enabled else Color.BLACK)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; return t
func tint(m: Material, c: Color, e := Color.BLACK) -> void:
	if m is StandardMaterial3D: m.albedo_color = c; if e != Color.BLACK: m.emission = e
	if m is ShaderMaterial: m.set_shader_parameter("albedo", c); m.set_shader_parameter("emi", e); m.set_shader_parameter("emi_e", 1.5)
func in_hand(m: Material, on: bool) -> void:
	if m is ShaderMaterial: m.set_shader_parameter("view", on); return
	m.set("use_z_clip_scale", on); m.set("use_fov_override", on)
	if on: m.set("z_clip_scale", 0.35); m.set("fov_override", 68.0)

func meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and n.mesh: out.append(n)
	for c in n.get_children(): out.append_array(meshes(c))
	return out

func rainbow(t: float) -> Color: return Color.from_hsv(fposmod(t, 1.0), 0.82, 1.0)

func save_settings() -> void:
	if test: return
	var c := ConfigFile.new()
	for k in ["sens", "fov", "vol", "music_vol", "shake_on", "fullscreen", "quality"]: c.set_value("s", k, get(k))
	c.save("user://settings.cfg"); apply()

func _load() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		for k in ["sens", "fov", "vol", "music_vol", "shake_on", "fullscreen", "quality"]: set(k, c.get_value("s", k, get(k)))
	if web: fullscreen = false     # a browser only allows it from a click
	apply.call_deferred()

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	var mb := AudioServer.get_bus_index("Music")
	if mb >= 0: AudioServer.set_bus_volume_db(mb, linear_to_db(maxf(music_vol, 0.0001)) - 2.0)
	if DisplayServer.get_name() != "headless" and not bot:
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want: DisplayServer.window_set_mode(want)
