extends Node3D
## Builds the city in code and runs the roguelike: generated arenas, set-piece rooms, bosses, and the gates between them.

const SPAWN := [Vector3(0, 0.2, 7), Vector3(0, 0.2, -74), Vector3(0, 0.2, -128), Vector3(0, 4.2, -230), Vector3(0, 4.2, -290), Vector3(0, 10.2, -499), Vector3(0, 12.2, -732), Vector3(1000, 0.2, 6), Vector3(0, 300.2, -1572)]
const A1 := Vector3(0, 0, -98)
const A2 := Vector3(0, 4, -268)
const A3 := Vector3(0, 10, -470)
const A4 := Vector3(0, 12, -760)
const AE := Vector3(1000, 0, 0)
const AF := Vector3(0, 300, -1600)
const AR := Vector3(-1200, 0, 0)       # generated rooms
const HS := Vector3(600, 0, 600)       # hero select stage
const G_DATA := preload("res://scripts/weapons.gd").DATA
const SKIES := {   # top, mid, low, cloud, sun energy, stars, aurora
	morning = [Color("2f8cff"), Color("8fd4ff"), Color("ffe2b8"), Color("ffffff"), 1.25, 0.0, 0.0],
	coral = [Color("3f7bff"), Color("ff9fb8"), Color("ffd08a"), Color("fff2ee"), 1.25, 0.0, 0.0],
	candy = [Color("6a4cff"), Color("ff7fc0"), Color("ffb36b"), Color("ffe3f1"), 1.15, 0.0, 0.0],
	dusk = [Color("3a1f9c"), Color("e0489c"), Color("ff8a4c"), Color("ff9ec9"), 1.0, 0.35, 0.0],
	night = [Color("150b4a"), Color("5b2aa8"), Color("c247a8"), Color("7a4bd0"), 0.85, 1.0, 0.7],
	throne = [Color("8d93b8"), Color("d5d8ea"), Color("f7f5ff"), Color("ffffff"), 0.95, 0.0, 0.0],
	finale = [Color("3b1fd0"), Color("ff4fa8"), Color("ffc24a"), Color("ffd9f2"), 1.25, 0.8, 1.3]}

var env: Environment
var sun: DirectionalLight3D
var sky: ShaderMaterial
var sky_now: Array = []
var mats := {}
var field_mat: ShaderMaterial
var kill_y := -30.0
var zone := ""            # kind of room we are in
var door := {}            # the gate that led here
var doors := []
var gate_n := []
var room: Node3D
var room_c := A1
var room_r := 28.0
var arena_name := ""
var sec := 1
var clock := -1.0
var stalls := []
var lineup := []
var select := false
var starter := false      # still owed the free upgrade that opens a run
var gen := 0
var wave_txt := ""
var twist := ""           # rule this fight carries, see Run.TWISTS
var theme := []           # special enemies this fight draws from
var last_obj := ""
var force_obj := ""
var zone_n: Node3D
var boss = null
var goal = null
var pads := []
var rings := []
var hints := []
var bridges := {}
var pickups := []
var barrier_n: Node3D
var peds := []
var scroll := []
var ascent := false
var menu_cam: Camera3D
var rail_c: Curve3D
var trees := []
var pillars := []
var _never := Signal()
signal never

func _ready() -> void:
	G.level = self; G.playing = false; Engine.time_scale = 1.0; Fx.reset()
	_environment(); _materials(); _build(); 
	add_child(load("res://scripts/shots.gd").new())
	add_child(load("res://scripts/hud.gd").new())
	menu_cam = Camera3D.new(); menu_cam.fov = 70; menu_cam.far = 1600; add_child(menu_cam); menu_cam.make_current()
	Sfx.music("calm"); _sky("coral", 0.0)
	Fx.free_wave(Vector3(-14, 0, -112), 26)
	for i in 14: Fx.splat(Vector3(randf_range(-24, 24), 0, randf_range(-120, -76)), G.RAINBOW[i % 7], randf_range(1.5, 3.5))
	var at := 0; var h := 0; var f := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--depth="): at = int(a.trim_prefix("--depth="))
		if a.begins_with("--hero="): h = int(a.trim_prefix("--hero="))
		if a.begins_with("--room="): var k := a.trim_prefix("--room="); f = {type = k, reward = "shards"}; if k in Run.MINIS: f = {type = "boss", boss = k, t = "???"}
		if a.begins_with("--obj="): force_obj = a.trim_prefix("--obj=")
		if a.begins_with("--twist="): f.type = "fight"; f.reward = "shards"; f.twist = a.trim_prefix("--twist=")
	if at > 0: start_run.call_deferred(h, at, f)
	elif G.again >= 0: start_run.call_deferred(G.again)
	G.again = -1
	if G.web and not G.warmed and not OS.get_cmdline_user_args().has("--nowarm"): G.warmed = true; add_child(load("res://scripts/warm.gd").new())
	var ua := OS.get_cmdline_user_args()
	if Array(ua).any(func(x): return x == "--keys" or x.begins_with("--tour=") or x.begins_with("--rooms=") or x.begins_with("--cast=") or x.begins_with("--armory=")): add_child(load("res://tools/tour.gd").new())
	elif G.bot or "--shots" in ua: add_child(load("res://tools/bot.gd").new())

# ------------------------------------------------------------------ look
func _environment() -> void:
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we)
	env.background_mode = Environment.BG_SKY; var s := Sky.new(); sky = ShaderMaterial.new(); sky.shader = load("res://shaders/sky.gdshader"); s.sky_material = sky; s.radiance_size = Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL; env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.62; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 5.0; env.tonemap_exposure = 0.92
	env.glow_enabled = true; env.glow_intensity = 0.7; env.glow_strength = 1.0; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.15; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = not G.web; env.ssao_radius = 1.6; env.ssao_intensity = 2.2; env.ssao_power = 1.4
	env.adjustment_enabled = true; env.adjustment_saturation = 1.22; env.adjustment_contrast = 1.04
	if G.web: env.ambient_light_energy = 0.85; env.tonemap_exposure = 0.72; env.adjustment_saturation = 1.2; env.adjustment_contrast = 1.0; env.glow_hdr_threshold = 0.95; env.glow_intensity = 0.95   # the browser renderer is harsher; this matches the desktop look
	env.fog_enabled = true; env.fog_density = 0.0016; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.5; env.fog_light_energy = 0.9
	sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.85, 0.55, 0); sun.light_energy = 1.25; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 95; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.shadow_blur = 1.3; sun.light_angular_distance = 0.0; add_child(sun)
	if G.web: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 60; sun.directional_shadow_fade_start = 0.7

func _sky(n: String, dur := 4.0) -> void:
	var to: Array = SKIES[n]; var from: Array = sky_now if sky_now else to; sky_now = to
	var f := func(k: float):
		var c := []; for i in 4: c.append(from[i].lerp(to[i], k))
		sky.set_shader_parameter("top", c[0]); sky.set_shader_parameter("mid", c[1]); sky.set_shader_parameter("low", c[2]); sky.set_shader_parameter("cloud", c[3])
		sky.set_shader_parameter("stars", lerpf(from[5], to[5], k)); sky.set_shader_parameter("aurora", lerpf(from[6], to[6], k))
		sun.light_energy = lerpf(from[4], to[4], k); sun.light_color = Color(1, 0.97, 0.92).lerp(c[2], 0.35); env.fog_light_color = c[1].lerp(c[3], 0.3)
		if G.web:
			var sc := sun.light_color * sun.light_energy * 0.9; var tp: Color = c[0].lerp(c[1], 0.3).srgb_to_linear() * 0.9; var lo: Color = c[1].lerp(c[3], 0.5).srgb_to_linear() * 0.55
			var soft := func(z: Color, e: float) -> Color: var g := z.get_luminance(); return z.lerp(Color(g, g, g), 0.55) * e
			sc = soft.call(sc, 0.85)
			RenderingServer.global_shader_parameter_set("g_sun", Vector3(sc.r, sc.g, sc.b)); RenderingServer.global_shader_parameter_set("g_top", Vector3(tp.r, tp.g, tp.b)); RenderingServer.global_shader_parameter_set("g_low", Vector3(lo.r, lo.g, lo.b))
	if dur <= 0: f.call(1.0)
	else: create_tween().tween_method(f, 0.0, 1.0, dur)

func _materials() -> void:
	var P := [[Color("2ec4ff"), Color("ffd23f"), Color("ff5d8f"), Color("00d9ff")], [Color("ff4f79"), Color("ffb52e"), Color("2ed3c6"), Color("ff3d8b")], [Color("ff8a1f"), Color("ff3d6e"), Color("ffe14d"), Color("ff9a1f")],
		[Color("35d07f"), Color("ff7ac6"), Color("ffd84d"), Color("59ff9c")], [Color("16c7b0"), Color("8a4dff"), Color("ff5fa2"), Color("28ffd0")], [Color("7a3dff"), Color("ff3dae"), Color("29b6ff"), Color("ff6ae6")]]
	for i in P.size():
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/world.gdshader"); m.set_shader_parameter("paint", Fx.paint_tex); m.set_shader_parameter("grid", Fx.grid_tex)
		m.set_shader_parameter("pal_a", P[i][0]); m.set_shader_parameter("pal_b", P[i][1]); m.set_shader_parameter("pal_c", P[i][2]); m.set_shader_parameter("trim", P[i][3]); mats[i] = m
	field_mat = ShaderMaterial.new(); field_mat.shader = load("res://shaders/field.gdshader")

# ------------------------------------------------------------------ builders
func _static(mesh: Mesh, sh: Shape3D, c: Vector3, sec: int, par: Node, half := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = G.L_WORLD; b.collision_mask = 0; var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mats[sec]; b.add_child(m)
	var s := CollisionShape3D.new(); s.shape = sh; b.add_child(s); par.add_child(b); b.position = c
	if half != Vector3.ZERO: m.set_instance_shader_parameter("half_size", half)
	return b
## Box whose TOP surface centre is at `top`.
func box(top: Vector3, size: Vector3, sec: int, par: Node = self) -> StaticBody3D:
	var m := BoxMesh.new(); m.size = size; var s := BoxShape3D.new(); s.size = size; return _static(m, s, top - Vector3(0, size.y * 0.5, 0), sec, par, size * 0.5)
func ramp(a: Vector3, b: Vector3, w: float, sec: int, par: Node) -> void:
	var d := b - a; var m := BoxMesh.new(); m.size = Vector3(w, 0.5, d.length()); var s := BoxShape3D.new(); s.size = m.size; var r := _static(m, s, Vector3.ZERO, sec, par, m.size * 0.5); r.basis = Basis.looking_at(d.normalized(), Vector3.UP); r.position = (a + b) * 0.5 - r.basis.y * 0.25
func disk(top: Vector3, r: float, sec: int, par: Node, island := true) -> StaticBody3D:
	var m := CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = 1.6; m.radial_segments = 64; m.rings = 1; var s := CylinderShape3D.new(); s.radius = r; s.height = 1.6; var b := _static(m, s, top - Vector3(0, 0.8, 0), sec, par)
	var t := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = r - 0.35; tm.outer_radius = r - 0.15; tm.rings = 96; tm.ring_segments = 6; var c: Color = mats[sec].get_shader_parameter("trim"); tm.material = glow(c); t.mesh = tm; b.add_child(t); t.position.y = 0.8; t.scale.y = 0.4
	if island:
		var i := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r * 0.92; cm.bottom_radius = r * 0.12; cm.height = r * 0.9; cm.radial_segments = 10; cm.rings = 3; i.mesh = cm; i.material_override = mats[sec]; b.add_child(i); i.position.y = -0.8 - r * 0.45
	return b
## Flat ring with a real hole in it.
func annulus(top: Vector3, r0: float, r1: float, sec: int, par: Node) -> StaticBody3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 64
	for i in N:
		var a := _pol(1, i * TAU / N); var b := _pol(1, (i + 1) * TAU / N); var u := Vector3.UP * 0.8
		for q in [[a * r0 + u, a * r1 + u, b * r1 + u, b * r0 + u, Vector3.UP, Vector3.UP], [a * r1 + u, a * r1 - u, b * r1 - u, b * r1 + u, a, b], [b * r0 + u, b * r0 - u, a * r0 - u, a * r0 + u, -b, -a], [b * r0 - u, b * r1 - u, a * r1 - u, a * r0 - u, Vector3.DOWN, Vector3.DOWN]]:
			var ns := [q[4], q[4], q[5], q[5]]; for k in [0, 2, 1, 0, 3, 2]: st.set_normal(ns[k]); st.add_vertex(q[k])
	var m := st.commit(); var body := _static(m, m.create_trimesh_shape(), top - Vector3(0, 0.8, 0), sec, par); var c: Color = mats[sec].get_shader_parameter("trim")
	for r in [r0 + 0.25, r1 - 0.25]: var t := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = r - 0.1; tm.outer_radius = r + 0.1; tm.rings = 96; tm.ring_segments = 6; tm.material = glow(c); t.mesh = tm; body.add_child(t); t.position.y = 0.8; t.scale.y = 0.4
	return body
func glow(c: Color, e := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(c.r * e, c.g * e, c.b * e); return m
func prop(n: String, p: Vector3, s := 1.0, ry := 0.0, par: Node = self) -> Node3D:
	var m := G.model(n); par.add_child(m); m.position = p; m.scale = Vector3.ONE * s; m.rotation.y = ry; return m
func pad(p: Vector3, v: float, par: Node = self) -> void: pads.append({p = p, v = v, m = prop("jumppad", p, 1.0, 0, par), cd = 0.0})
func tree(p: Vector3, s := 1.0, par: Node = self) -> void: trees.append(prop("tree", p, s, randf() * TAU, par))
func anchor(p: Vector3, par: Node = self, far := false) -> void: var a := prop("anchor", p, 1.2, 0.0, par); a.add_to_group("anchor"); if far: a.set_meta("far", true)
func ringgate(p: Vector3, dir: Vector3, s := 1.0) -> void:
	var r := prop("ring", p, s); r.look_at_from_position(p, p + dir, Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT); r.scale = Vector3.ONE * s; rings.append({m = r, p = p, r = 5.0 * s, cd = 0.0})
func region() -> NavigationRegion3D:
	var r := NavigationRegion3D.new(); var nm := NavigationMesh.new(); nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS; nm.geometry_collision_mask = 1; nm.agent_radius = 0.75; nm.agent_height = 2.0; nm.agent_max_climb = 0.25; nm.agent_max_slope = 48; nm.cell_size = 0.25; nm.cell_height = 0.25; r.navigation_mesh = nm; add_child(r); return r
func hint(p: Vector3, r: float, txt: String, st: String) -> void: hints.append({p = p, r = r, t = txt, s = st, done = false})
func breakable(p: Vector3, sec: int, par: Node) -> void:
	var b := box(p + Vector3.UP * 7, Vector3(2.6, 7, 2.6), sec, par); b.add_to_group("breakable")

func _build() -> void:
	seed(7)
	# --- arrival
	box(Vector3(0, 0, 0), Vector3(24, 1.4, 24), 0); box(Vector3(0, 0, -25), Vector3(12, 1.4, 14), 0); box(Vector3(0, 2, -51), Vector3(14, 1.4, 26), 0)
	box(Vector3(0, 10, -55), Vector3(14, 6.75, 2.2), 0)
	for x in [-9.5, 9.5]: tree(Vector3(x, 0, 8)); tree(Vector3(x, 0, -8), 0.85)
	ringgate(Vector3(0, 2.4, -14.5), Vector3.FORWARD, 0.85); ringgate(Vector3(0, 5, -34.5), Vector3.FORWARD, 0.85)
	hint(Vector3(0, 0, 7), 6, "WASD to move   SPACE to jump, twice in mid-air   LEFT CLICK to fire", "arrival"); hint(Vector3(0, 0, -24), 6, "SHIFT to dash. You are invincible while dashing", "arrival"); hint(Vector3(0, 2, -48.5), 5, G.keys("Hold CTRL while running to slide under"), "arrival")
	# --- arena 1
	var a := region(); box(A1, Vector3(56, 2, 56), 1, a); box(A1 + Vector3(0, 1.5, 0), Vector3(12, 1.5, 12), 1, a)
	for s in [-1, 1]:
		ramp(A1 + Vector3(0, 0, s * 11), A1 + Vector3(0, 1.5, s * 6), 5, 1, a); box(A1 + Vector3(s * 22, 4.5, 0), Vector3(10, 1, 24), 1, a)
		ramp(A1 + Vector3(s * 22, 0, 23), A1 + Vector3(s * 22, 4.5, 12), 6, 1, a); ramp(A1 + Vector3(s * 22, 0, -23), A1 + Vector3(s * 22, 4.5, -12), 6, 1, a)
		for z in [-1, 1]: box(A1 + Vector3(s * 11.5, 9, z * 13), Vector3(2.6, 9, 2.6), 1, a); tree(A1 + Vector3(s * 14.5, 0, z * 24), 1.1); box(A1 + Vector3(s * 18, 3.6, z * 9), Vector3(1.2, 3.6, 1.2), 1, a)
		pad(A1 + Vector3(s * 11.5, 0, 0), 19)
	anchor(A1 + Vector3(0, 9, 0)); a.bake_navigation_mesh(true)
	bridge(1, [box(Vector3(0, 0, -131), Vector3(8, 1, 10), 2)])
	# --- windwalk
	box(Vector3(-5.5, 9, -156), Vector3(1, 11, 34), 2); box(Vector3(0, 0, -175.5), Vector3(8, 1, 6), 2); box(Vector3(5.5, 10, -194), Vector3(1, 11, 30), 2); anchor(Vector3(0, 14, -217), self, true); anchor(Vector3(0, 11, -156), self, true)
	ringgate(Vector3(-2.5, 4, -150), Vector3.FORWARD, 0.8); ringgate(Vector3(2.5, 5, -190), Vector3.FORWARD, 0.8); box(Vector3(0, 4, -227.5), Vector3(10, 1, 11), 2)
	hint(Vector3(0, 0, -134), 5, "Jump at the wall and keep moving to WALL-RUN. SPACE to leap off", "wind"); hint(Vector3(0, 0, -176), 5, "Look at a glowing anchor and press E to GRAPPLE", "wind")
	# --- rampart ring
	var b := region(); disk(A2, 36, 2, b); _pillars(); b.bake_navigation_mesh(true)
	for i in 6: tree(A2 + Vector3(sin(i * TAU / 6 + 0.5) * 32.5, 0, cos(i * TAU / 6 + 0.5) * 32.5), 0.9)
	# --- garden
	var c := region(); disk(A3, 34, 3, c)
	for x in [-1, 1]:
		for z in [-1, 1]: box(A3 + Vector3(x * 19, 6.5, z * 15), Vector3(10, 1, 10), 3, c); box(A3 + Vector3(x * 19, 5.5, z * 15), Vector3(2, 5.5, 2), 3, c); tree(A3 + Vector3(x * 27, 0, z * 9), 1.3); tree(A3 + Vector3(x * 21, 6.5, z * 17), 0.6)
		pad(A3 + Vector3(x * 11, 0, 0), 22.5, c); anchor(A3 + Vector3(x * 17, 11, 0)); box(A3 + Vector3(x * 7, 1.3, 14), Vector3(6, 1.3, 1.4), 3, c); box(A3 + Vector3(x * 7, 1.3, -14), Vector3(6, 1.3, 1.4), 3, c)
	disk(A3 + Vector3(0, 11, 0), 6, 3, c, true); anchor(A3 + Vector3(0, 15, 0)); c.bake_navigation_mesh(true)
	bridge(4, [box(A3 + Vector3(0, 0, -38), Vector3(7, 1, 10), 3)])
	# --- rail
	rail_c = Curve3D.new(); var pts := [Vector3(0, 10.6, -510), Vector3(6, 14, -530), Vector3(52, 24, -565), Vector3(40, 38, -612), Vector3(-20, 34, -626), Vector3(-58, 22, -660), Vector3(-36, 30, -704), Vector3(-6, 24, -716), Vector3(0, 17, -731)]
	for i in pts.size(): var tg: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) / 5.0; rail_c.add_point(pts[i], -tg, tg)
	_rail_mesh()
	for i in range(1, 8): var o := rail_c.get_baked_length() * i / 8.0; ringgate(rail_c.sample_baked(o) + Vector3.UP * 1.2, rail_c.sample_baked(o + 1) - rail_c.sample_baked(o), 0.9)
	# --- wyrm roost
	var d := region(); disk(A4, 34, 4, d)
	for i in 6: var an := i * TAU / 6 + 0.3; var bx := box(A4 + Vector3(sin(an) * 17, 2.4, cos(an) * 17), Vector3(7, 2.4, 1.6), 4, d); bx.rotation.y = an
	for i in 3: var an := i * TAU / 3 + 0.8; pad(A4 + Vector3(sin(an) * 9, 0, cos(an) * 9), 24, d); anchor(A4 + Vector3(sin(an + 1) * 24, 10, cos(an + 1) * 24)); tree(A4 + Vector3(sin(an + 0.5) * 30, 0, cos(an + 0.5) * 30), 1.1)
	d.bake_navigation_mesh(true)
	# --- ascent
	var e := region(); disk(AE, 14, 5, e, false); for i in 4: var an := i * TAU / 4 + 0.78; box(AE + Vector3(sin(an) * 9, 1.4, cos(an) * 9), Vector3(3, 1.4, 1), 5, e)
	e.bake_navigation_mesh(true)
	for i in 14: var r := prop("ring", AE + Vector3(0, i * 26 - 60, 0), 5.2); r.rotation.x = PI / 2; scroll.append(r)
	for i in 16: var an := i * TAU / 16; var tw := prop(["tower_a", "tower_b"][i % 2], AE + Vector3(sin(an) * randf_range(48, 110), randf_range(-150, 200), cos(an) * randf_range(48, 110)), 0.8, randf() * TAU); _tower_mat(tw, 5); scroll.append(tw)
	# --- throne
	var f := region(); disk(AF, 37, 5, f); for i in 6: var an := i * TAU / 6; box(AF + Vector3(sin(an) * 21, 2.2, cos(an) * 21), Vector3(3.2, 2.2, 3.2), 5, f)
	for x in [-1, 1]: pad(AF + Vector3(x * 29, 0, 4), 21, f)
	f.bake_navigation_mesh(true)
	# --- skyline
	for i in 46:
		var z := 60.0 - i * 21.0; var x := randf_range(62, 190) * (1 if i % 2 == 0 else -1); var tw := prop(["tower_a", "tower_b"][randi() % 2], Vector3(x, randf_range(-75, -20), z + randf_range(-9, 9)), randf_range(0.8, 1.35), randf() * TAU); _tower_mat(tw, i % 6)
	for i in 20: var an := i * TAU / 20; var rr := randf_range(80, 210); var tw := prop(["tower_a", "tower_b"][i % 2], AF + Vector3(sin(an) * rr, randf_range(-95, -45), cos(an) * rr), randf_range(0.8, 1.3), randf() * TAU); _tower_mat(tw, i % 6)
	for i in 26: var an := i * TAU / 26; var rr := randf_range(70, 200); var tw := prop(["tower_a", "tower_b"][i % 2], AR + Vector3(sin(an) * rr, randf_range(-85, -30), cos(an) * rr), randf_range(0.8, 1.35), randf() * TAU); _tower_mat(tw, i % 6)
	for i in 12: var an := PI + (i - 5.5) * 0.2; var rr := randf_range(60, 130); var tw := prop(["tower_a", "tower_b"][i % 2], HS + Vector3(sin(an) * rr, randf_range(-60, -30), cos(an) * rr), randf_range(0.8, 1.2), randf() * TAU); _tower_mat(tw, i % 6)
	randomize()

func _pillars() -> void:
	for p in pillars: if is_instance_valid(p): p.queue_free()
	pillars.clear()
	for i in 6: var an := i * TAU / 6; var p := box(A2 + Vector3(sin(an) * 19, 7, cos(an) * 19), Vector3(2.8, 7, 2.8), 2); p.add_to_group("breakable"); pillars.append(p)

func _tower_mat(t: Node3D, sec: int) -> void:
	for m in G.meshes(t):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; if G.web: m.visibility_range_end = 480.0
		if m.mesh.surface_get_material(0).resource_name == "white": m.material_override = mats[sec]

func _rail_mesh() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var L := rail_c.get_baked_length(); var N := int(L / 1.2); var S := 8
	for i in N + 1:
		var o := L * i / N; var p := rail_c.sample_baked(o, true); var d := (rail_c.sample_baked(minf(o + 0.5, L), true) - rail_c.sample_baked(maxf(o - 0.5, 0), true)).normalized(); var x := d.cross(Vector3.UP).normalized(); var y := x.cross(d)
		for k in S + 1: var a := TAU * k / S; var nn := x * cos(a) + y * sin(a); st.set_normal(nn); st.set_uv(Vector2(float(k) / S, o)); st.add_vertex(p + nn * 0.16)
	for i in N:
		for k in S: var q := i * (S + 1) + k; for v in [q, q + S + 1, q + 1, q + 1, q + S + 1, q + S + 2]: st.add_index(v)
	var m := MeshInstance3D.new(); m.mesh = st.commit(); var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/rail.gdshader"); m.material_override = mt; add_child(m)

func bridge(st: int, nodes: Array) -> void: bridges[st] = nodes; _bridge(st, false)
func _bridge(st: int, on: bool, anim := false) -> void:
	var i := 0
	for n in bridges.get(st, []):
		n.visible = on; n.collision_layer = 1 if on else 0
		if on and anim:
			n.scale = Vector3(0.01, 0.01, 0.01); var tw := create_tween(); tw.tween_interval(0.5 + i * 0.35); tw.tween_property(n, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT); Sfx.at("combine", n.global_position, 4)
		else: n.scale = Vector3.ONE
		i += 1

func barrier(c: Vector3, r: float, sides: int, col: Color) -> void:
	drop_barrier(); barrier_n = Node3D.new(); add_child(barrier_n); barrier_n.global_position = c
	var off := PI / sides if sides == 4 else 0.0
	for i in sides:
		var an := i * TAU / sides + off + (PI / 4 if sides == 4 else 0.0); var ap := r * cos(PI / sides); var b := StaticBody3D.new(); b.collision_layer = G.L_FIELD; b.collision_mask = 0; var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(2 * r * sin(PI / sides) + 1.0, 70, 1); cs.shape = s; b.add_child(cs); barrier_n.add_child(b); b.position = Vector3(sin(an) * (ap + 0.5), 20, cos(an) * (ap + 0.5)); b.rotation.y = an
	var m := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = r; cy.bottom_radius = r; cy.height = 24; cy.radial_segments = sides; cy.cap_top = false; cy.cap_bottom = false; m.mesh = cy; field_mat.set_shader_parameter("col", col); field_mat.set_shader_parameter("power", 1.0); m.material_override = field_mat; m.position.y = 12; m.rotation.y = PI / 4 if sides == 4 else PI / sides; barrier_n.add_child(m)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func drop_barrier() -> void:
	if barrier_n: barrier_n.queue_free(); barrier_n = null

func shatter(p: Node3D) -> void:
	var c := p.global_position; p.remove_from_group("breakable"); p.queue_free(); Sfx.at("crack", c, 4)
	for i in 5: Fx.confetti(c + Vector3.UP * (i - 2), G.RAINBOW[i], 22, 14, 0.5, true)

# ------------------------------------------------------------------ flow helpers
func until(f: Callable) -> void:
	var g := gen
	while not f.call():
		await get_tree().physics_frame
		if g != gen: await never
	if g != gen: await never
func wait(t: float) -> void:
	var left := [t]; await until(func(): left[0] -= get_physics_process_delta_time(); return left[0] <= 0)
func near(p: Vector3, r: float) -> bool: var d: Vector3 = G.player.global_position - p; return Vector2(d.x, d.z).length() < r and absf(d.y) < 7

func alive_count() -> int: return get_tree().get_nodes_in_group("enemy").filter(func(e): return e.has_method("init")).size()
func attackers() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemy"): if e.has_method("init") and e.state in ["aim", "wind"]: n += 1
	return n
func spawn(k: String, p: Vector3, mod := "") -> Node3D:
	var e = load("res://scripts/enemy.gd").new(); e.init(k); e.mod = mod; e.position = p; add_child(e); return e
func spot(c: Vector3, r: float, air := false) -> Vector3:
	for i in 24:
		var a := randf() * TAU; var q := c + Vector3(sin(a), 0, cos(a)) * r * sqrt(randf_range(0.15, 1.0)); if q.distance_to(G.player.global_position) < 9: continue
		if air: return q + Vector3.UP * randf_range(3, 5)
		var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * (12 if randf() < 0.4 else 3), q + Vector3.DOWN * 3, 1))
		if h and h.normal.y > 0.9: return h.position + Vector3.UP * 0.1
	return c + Vector3.UP * 2
## The floor below p (or the arena's own height over a gap).
func ground(p: Vector3) -> Vector3:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3, p + Vector3.DOWN * 20, 1)); return h.position if h else Vector3(p.x, room_c.y, p.z)
## list: [kind, count, ...]; returns when at most `leave` are left.
func wave(txt: String, list: Array, c: Vector3, r: float, leave := 0, elites := 0) -> void:
	wave_txt = txt; var ks := []
	for i in range(0, list.size(), 2): for j in list[i + 1]: ks.append(list[i])
	ks.shuffle()   # late rooms promote a few of the crowd to elites
	for k in ks:
		var md := ""; if elites > 0 and k not in ["skitter", "brute"]: elites -= 1; md = ["SWIFT", "VOLATILE", "WARDED", "HYDRA"].pick_random()
		spawn(k, spot(c, r, k == "wisp"), md); await wait(0.16)
	await until(func(): return alive_count() <= leave)

func _clear_peds() -> void:
	for x in peds: x.n.queue_free()
	peds.clear(); for x in stalls: x.n.queue_free()
	stalls.clear()

func drop(p: Vector3, n: int) -> void:
	for i in n:
		var m := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.42, 0.42, 0.42); pm.material = _heal_mat(); m.mesh = pm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); m.global_position = p
		pickups.append({m = m, v = Vector3(randf_range(-5, 5), randf_range(5, 10), randf_range(-5, 5)), t = 0.0})
var _hm: StandardMaterial3D
func _heal_mat() -> StandardMaterial3D:
	if _hm == null: _hm = glow(Color(0.1, 0.95, 0.35), 1.3)
	return _hm

func arena_clear(c: Vector3, r := 125.0) -> void:
	wave_txt = ""; drop_barrier(); G.shots.clear(true); Sfx.music("calm"); Sfx.play("wave_clear", 3); Sfx.say("v_clear"); G.slowmo(0.3, 700); Fx.free_wave(c, r); Fx.shake(0.5); G.hud.ripple(); G.hud.card("COLOR RESTORED", arena_name if zone != "boss" else Run.MINIS[door.boss] + " DOWN"); if Run.s.noheal <= 0: G.player.heal(10 + Run.s.mend)
	if Run.s.interest > 0: var pay: float = minf(25.0, Run.shards * 0.1) * Run.s.interest * (2.0 if Run.has("hedge") else 1.0); if pay >= 1.0: Run.add_shards(pay); G.hud.toast("SAVINGS  +%d SHARDS" % int(ceil(pay * Run.s.greed)), 2.5)
	G.player.guns.refill(1)
	for i in 7: Fx.ring(c + Vector3.UP * 0.4, G.RAINBOW[i], 14 + i * 7, 0.7 + i * 0.13)
	for i in 10: Fx.confetti(c + Vector3(randf_range(-20, 20), 14, randf_range(-20, 20)), Color.WHITE, 24, 7, 0.24, true)
	for t in trees:
		var tw := create_tween(); var s: Vector3 = t.scale; tw.tween_interval(t.global_position.distance_to(c) * 0.02); tw.tween_property(t, "scale", s * 1.25, 0.12); tw.tween_property(t, "scale", s, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await wait(1.7)

func boss_run(b, name_: String) -> void: boss = b; G.hud.boss_name = name_; await until(func(): return not is_instance_valid(boss) or boss.is_queued_for_deletion()); boss = null

# ------------------------------------------------------------------ rooms
## Builds a fresh arena at AR: a centre piece, a middle ring and an outer ring, all with the same rotational symmetry.
func make_room(small := false) -> void:
	free_room(); room = region(); var r := room; sec = randi() % 6; var c := AR; room_c = c
	if small:
		room_r = 17.0; disk(c, 17, sec, r); for i in 4: var a := i * TAU / 4 + 0.785; tree(c + _pol(14, a), 0.9, r); 
		r.bake_navigation_mesh(true); return
	var k: int = [2, 3, 4, 4, 6].pick_random(); var shape: String = ["disk", "disk", "square", "ring", "cross", "isles"].pick_random() if last_shape != "" else "disk"
	if shape == last_shape and shape != "disk": shape = ["disk", "square", "ring", "cross", "isles"].pick_random()
	last_shape = shape; var R := 28.0 if shape == "square" else randf_range(31, 35)
	if shape in ["square", "cross"] and k in [3, 6]: k = 4
	match shape:
		"square": box(c, Vector3(R * 2, 2, R * 2), sec, r)
		"disk": disk(c, R, sec, r)
		"ring":
			annulus(c, 12.5, R, sec, r); disk(c + Vector3.UP * 0.02, 6.5, sec, r); var y := randf() * PI
			for i in 2: _yaw(box(c + _pol(9.5, y + i * PI) - Vector3.UP * 0.02, Vector3(5, 0.8, 10.0), sec, r), y + i * PI)
		"cross":
			box(c, Vector3(R * 2, 2, 24), sec, r); for z in [-1, 1]: box(c + Vector3(0, 0, z * (R + 12) * 0.5), Vector3(24, 2, R - 12), sec, r)
			for i in 4: var h: float = [0.0, 2.5][randi() % 2]; var q := c + _pol(26.5, i * PI / 2 + PI / 4) + Vector3.UP * h; disk(q, 6.0, sec, r, true); tree(q + _pol(3, i), 0.9, r)
		"isles":
			R = 37.0; disk(c, 15.5, sec, r); var y: float = [0.0, 3.0].pick_random()
			for i in 4:
				var a := i * PI / 2; var h := y if i % 2 else 0.0; disk(c + _pol(28, a) + Vector3.UP * h, 9, sec, r)
				if h > 0: ramp(c + _pol(11.5, a), c + _pol(20.0, a) + Vector3.UP * h, 5, sec, r)
				else: _yaw(box(c + _pol(17.3, a) - Vector3.UP * 0.02, Vector3(5, 1, 6), sec, r), a)
				_yaw(box(c + _pol(29, a + 0.14) + Vector3.UP * (h + 1.3), Vector3(5, 1.3, 1.3), sec, r), a + 0.5); tree(c + _pol(34, a - 0.12) + Vector3.UP * h, 1.0, r); anchor(c + _pol(25, a + PI / 4) + Vector3.UP * 8, r)
				if randf() < 0.6: disk(c + _pol(27, a + PI / 4) + Vector3.UP * randf_range(1.5, 4.0), 3.6, sec, r, true)
	room_r = R
	var off := PI / 6 if k == 3 else PI / k; var mo := 0.0 if k != 3 else PI / 2; var ro := R - 7.0
	match randi() % 5 if shape != "ring" else 9:
		9: pad(c, 22, r); anchor(c + Vector3.UP * 11, r)
		0: box(c + Vector3.UP * 1.5, Vector3(12, 1.5, 12), sec, r); ramp(c + Vector3(0, 0, 11), c + Vector3(0, 1.5, 6), 5, sec, r); ramp(c + Vector3(0, 0, -11), c + Vector3(0, 1.5, -6), 5, sec, r); anchor(c + Vector3.UP * 9, r)
		1: disk(c + Vector3.UP * 9.5, 5.5, sec, r, true); anchor(c + Vector3.UP * 14, r); for s in [-1, 1]: pad(c + Vector3(s * 8.5, 0, 0), 22, r)
		2: for i in 3: var a := i * TAU / 3 + 0.5; box(c + _pol(4.5, a) + Vector3.UP * (3 + i * 2.5), Vector3(4.2, 3 + i * 2.5, 4.2), sec, r)
		3: pad(c, 25, r); anchor(c + Vector3.UP * 11, r); for i in 4: _yaw(box(c + _pol(7, i * TAU / 4 + 0.785) + Vector3.UP * 1.3, Vector3(5, 1.3, 1.3), sec, r), i * TAU / 4 + 0.785)
		4: box(c + Vector3.UP * 10, Vector3(5, 10, 5), sec, r); for s in [-1, 1]: box(c + Vector3(s * 5.2, 3.5, 0), Vector3(5.4, 0.8, 5), sec, r); pad(c + Vector3(s * 5.2, 0, 7), 17, r)
	if shape == "isles": r.bake_navigation_mesh(true); return
	var mid := randi() % 5; var out := randi() % 4
	for i in k:
		var a := i * TAU / k + mo; var p := c + _pol(16.5, a)
		match mid:
			0: box(p + Vector3.UP * 9, Vector3(2.6, 9, 2.6), sec, r)
			1: _yaw(box(p + Vector3.UP * 1.4, Vector3(7, 1.4, 1.4), sec, r), a)
			2: _yaw(box(p + Vector3.UP * 7.5, Vector3(11, 7.5, 1.0), sec, r), a + 0.35)
			3: for j in 3: _yaw(box(p + _pol(1, a + PI / 2) * (j - 1) * 3.4 + Vector3.UP * (1.1 + j * 1.3), Vector3(3.4, 1.1 + j * 1.3, 3.6), sec, r), a)
			4: disk(p + Vector3.UP * 7.5, 3.4, sec, r, true); pad(p + _pol(5.2, a + PI / 2), 19.5, r)
		if shape == "cross": continue
		var b := i * TAU / k + off; var q := c + _pol(ro, b); var tg := _pol(1, b + PI / 2)
		match out:
			0: _yaw(box(q + Vector3.UP * 4.5, Vector3(9, 1, 8), sec, r), b); ramp(q + tg * 15, q + Vector3.UP * 4.5 + tg * 4.5, 5, sec, r)
			1: _yaw(box(q + Vector3.UP * 6.5, Vector3(10, 1, 7), sec, r), b); box(q + Vector3.UP * 5.5, Vector3(2, 5.5, 2), sec, r); pad(q - tg * 8.5, 18.5, r); anchor(q + Vector3.UP * 11, r)
			2: _yaw(box(q + Vector3.UP * 5.5, Vector3(4, 5.5, 4), sec, r), b); _yaw(box(q + tg * 6 + Vector3.UP * 2.4, Vector3(5, 2.4, 3), sec, r), b)
			3: _yaw(box(q + Vector3.UP * 1.3, Vector3(6, 1.3, 1.3), sec, r), b); tree(q + tg * 7, 1.25, r); anchor(q + Vector3.UP * 9, r)
		tree(c + _pol(R - 3.2, b - 0.2 - 0.12 * k / 6.0), randf_range(0.8, 1.15), r)
	r.bake_navigation_mesh(true)
var last_shape := ""
func _pol(r: float, a: float) -> Vector3: return Vector3(sin(a) * r, 0, cos(a) * r)
func _yaw(b: Node3D, a: float) -> void: b.rotation.y = a
func free_room() -> void:
	if room == null: return
	pads = pads.filter(func(x): return not room.is_ancestor_of(x.m)); trees = trees.filter(func(x): return not room.is_ancestor_of(x)); room.queue_free(); room = null

func _clean() -> void:
	gen += 1; wave_txt = ""; goal = null; boss = null; ascent = false; clock = -1.0; _twist(""); if is_instance_valid(zone_n): zone_n.queue_free()
	drop_barrier(); _clear_peds(); Sfx.loop("rail", false); G.frozen = 0.0
	for e in get_tree().get_nodes_in_group("enemy"): e.queue_free()
	for e in get_children(): if e.has_method("take_hit"): e.queue_free()
	for p in pickups: p.m.queue_free()
	pickups.clear(); G.shots.clear(); free_room(); _close_gates(); for b in bridges: _bridge(b, false)
	Fx.clear_paint()
func _place(p: Vector3, yaw := 0.0, floor_y := -22.0) -> void:
	var q = G.player; q.dead = false; q.locked = false; q.safe = p; kill_y = p.y - 32; q.floor_y = p.y + floor_y; q.shield = Run.s.guard; if q.over_t <= 0.0: q.charge = maxf(q.charge, Run.s.prep)
	q.yaw = yaw; q.pitch = 0; q.inv = 1.2; q.dashes = Run.dashes(); q.respawn_at(p); q.cam.make_current()

## A run starts here. `at` is the first room (tests jump ahead).
func start_run(h: int, at := 1, force := {}) -> void:
	if G.player: return
	Run.begin(h); starter = at == 1; G.reset_run(); Fx.clear_paint(); G.playing = true
	for x in lineup: x.queue_free()
	lineup.clear(); add_child(load("res://scripts/player.gd").new())
	if not G.bot: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	G.hud.start(); Sfx.say("v_welcome")
	if not "--nobuild" in OS.get_cmdline_user_args(): for i in at - 1: Run.take(_smart(Run.offer(3)))
	if at == 1 and Run.runs == 1 and force.is_empty() and not G.bot: _arrival(); return
	if force.get("type", "") == "arrival": _arrival(); return
	Run.depth = at - 1
	var d := force if force else {type = "fight", reward = "heal"}
	if force.is_empty() and at > 1: d = Run.doors(at)[0]
	enter(d)

## What a sensible player would take (for tests that start late): fusion pieces, then deeper copies, then rarity.
func _smart(ids: Array) -> String:
	var v := func(k: String) -> float: return (3.0 if Run.UP.has(k) and Run._piece(k) else 0.0) + (1.0 if Run.got.has(k) else 0.0) + Run.info(k).r * 0.5 + randf()
	var best_ := ""; var bv := -1.0
	for k in ids: var x: float = v.call(k); if x > bv: bv = x; best_ = k
	return best_
func enter(d: Dictionary) -> void:
	_clean(); Sfx.next_tune(); door = d; Run.depth += 1; zone = d.type; Run.used[d.type] = true; G.hud.flash_white(0.55); Sfx.play("combine", 0)
	match d.type:
		"fight", "elite": _fight()
		"shop": _shop()
		"rail": _rail_room()
		"wind": _wind()
		"boss": _boss_room()
		"mystery": _mystery()
		"gauntlet": _gauntlet()
		"ascent": _ascent()
		"final": _final()
func _title(a: String) -> void: G.hud.card(a, "ROOM %d OF %d" % [Run.depth, Run.ROOMS])

func _pick_arena() -> void:
	var d := Run.depth; var x := randf()
	if d == 1 or x < 0.12 and not Run.used.has("a1"): Run.used.a1 = true; room_c = A1; room_r = 28; sec = 1; _place(A1 + Vector3(0, 0.2, 24)); arena_name = "THE ATRIUM"; return
	if x < 0.26 and not Run.used.has("a3"): Run.used.a3 = true; room_c = A3; room_r = 34; sec = 3; _place(A3 + Vector3(0, 0.2, -29), PI); arena_name = "SKY GARDEN"; return
	make_room(); arena_name = "%s %s" % [["CORAL", "CANDY", "NEON", "MINT", "VELVET", "SUGAR", "LEMON", "ULTRA"].pick_random(), ["YARD", "TERRACE", "PLAZA", "COURT", "STEPS", "DECK", "CROWN", "WELL"].pick_random()]
	_place(AR + Vector3(0, 0.2, room_r - 5.5))
func _ring_in(col: Color) -> void:
	if room_r == 28.0: barrier(room_c, 28 * sqrt(2.0), 4, col)
	else: barrier(room_c, room_r - 0.4, 24, col)

const COST := {skitter = 1, trooper = 2, wisp = 2, lancer = 3, lobber = 3, roller = 3, warden = 3, brute = 6}
const CAP := {wisp = 2, warden = 1, lobber = 2, roller = 2, lancer = 3}
func _open() -> Array: var d := Run.depth; return Run.cast.slice(0, clampi(d / 2, 0, 5))   # a new kind every other room
func _mix(budget: float) -> Array:
	var d := Run.depth; var ks := ["skitter", "skitter", "trooper", "trooper"]; for q in theme: ks += [q, q]
	budget *= {giants = 0.6, swarm = 1.7}.get(twist, 1.0)
	var n := {}; if d > 2 and budget > 13 and randf() < 0.5: n.brute = 1 + int(d > 6) + int(d > 10); budget -= 6 * n.brute
	while budget > 0:
		var k: String = ks.pick_random(); if n.get(k, 0) >= CAP.get(k, 99) + int(d > 6) + int(d > 10): k = "skitter"
		n[k] = n.get(k, 0) + 1; budget -= COST[k]
	var out := []; for k in n: out += [k, n[k]]
	return out

## Turns a fight rule on (or everything off).
func _twist(t: String) -> void:
	var was := twist; twist = t; if G.player: G.player.gravk = 0.5 if t == "lowg" else 1.0
	if t == "dark" or was == "dark": env.ambient_light_energy = (0.85 if G.web else 0.62) * (0.3 if t == "dark" else 1.0); sun.light_energy = 0.12 if t == "dark" else sky_now[4]
	if t == "rain": _rain()
const TIPS := {lowg = "Low gravity: everyone hangs longer", giants = "Giants: fewer of them, much tougher", swarm = "Swarm: a crowd, but fragile", volatile = "Everything explodes when it dies. Stand back", dark = "Someone turned the lights off", rain = "Paint is falling. Keep moving", frenzy = "Double time: they move and shoot faster"}
func _rain() -> void:
	await wait(3.0)
	while twist == "rain": var p: Vector3 = G.player.global_position; G.shots.mortar(p + Vector3(randf_range(-3, 3), 22, 2), ground(p + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)) * float(randi() % 3 > 0)), G.RAINBOW[randi() % 7], 11, 2.6, 1.25); await wait(randf_range(0.7, 1.5))

func _fight() -> void:
	_pick_arena(); var d := Run.depth; var el: bool = door.type == "elite"; var tw: String = door.get("twist", ""); _sky(["morning", "coral", "candy", "dusk", "night"][clampi((d - 1) / 3 + randi() % 2, 0, 4)] if tw != "dark" else "night", 0.0); _title(arena_name); Sfx.music("hot")
	var o := _open(); o.shuffle(); theme = o.slice(0, 2); _twist(tw)
	await _starter(); await wait(1.1); if tw: G.hud.card(Run.TWISTS[tw], "+30 SHARDS"); G.hud.toast(TIPS[tw], 4)
	_ring_in(Color(1, 0.3, 0.55) if not el else Color(1, 0.6, 0.1))
	var R := room_r - 4.0
	if el:
		G.hud.toast("Elites carry a modifier. Watch the halo", 3.5); await _elites(2)
	else:
		var ob := "waves"
		if d > 1: var l := ["waves", "survive", "hold", "reactor"]; l.erase(last_obj); ob = l.pick_random()
		if force_obj: ob = force_obj
		last_obj = ob; fed = 0
		match ob:
			"survive":
				G.hud.toast("Survive until the clock runs out", 3.5); clock = 32.0; while clock > 0.0: wave_txt = "SURVIVE  %d" % int(ceil(clock)); await _feed()
				clock = -1.0; await _mop()
			"hold": await _hold()
			"reactor": await _reactors()
			_:
				var n := 2 if d == 1 else 3
				for i in n:
					await wave("WAVE %d / %d" % [i + 1, n], _mix(5 + d * 1.7 + i * 3), room_c, R, 1 if i < n - 1 else 0, clampi((d - 4) / 3 + i - 1, 0, 3))
					if Run.runs <= 2 and i < 2: G.hud.toast(["F to KICK. Kick bullets to send them back", G.keys("CTRL in mid-air to SLAM")][(i + d) % 2], 3.5)
	if tw: Run.add_shards(30)
	_twist(""); await arena_clear(room_c); var rw: String = door.get("reward", ""); await reward("hero" if rw == "hero" else "upgrade", 1 if el else 0); if rw != "hero": await reward(rw)
	if d > 3: await _lucky(0.04)
	gates(room_c, room_r, 1.0 if room_c == A3 else -1.0)
## Keeps a trickle of drones coming while an objective runs.
## After a fair number of spawns they thin out, so an objective cannot be farmed for shards.
var fed := 0
func _feed(cap := 6) -> void:
	if alive_count() < (cap + Run.depth / 2 if fed < 26 + Run.depth * 2 else 2) and fed < 60: fed += 1; var l := _mix(2); for i in range(0, l.size(), 2): spawn(l[i], spot(room_c, room_r - 4, l[i] == "wisp"))
	await wait(0.45)
func _elites(rounds: int) -> void:
	var d := Run.depth; var ms := ["SWIFT", "VOLATILE", "WARDED", "HYDRA"]; ms.shuffle()
	for w in rounds:
		for i in 1 + int(d > 5) + int(d > 10):
			var pool: Array = ["trooper"] + (["brute"] if d > 2 else []) + _open(); var md: String = ms[(w * 2 + i) % 4]; if md == "HYDRA": pool.erase("brute")
			spawn(pool.pick_random(), spot(room_c, room_r - 4), md); await wait(0.3)
		await wave("ELITE  %d / %d" % [w + 1, rounds], _mix(5 + d * 1.2 + w * 2), room_c, room_r - 4)
## Stand in the ring until it fills.
func _hold() -> void:
	var c := ground(room_c + _pol(randf_range(0, 9), randf() * TAU) + Vector3.UP * 0.5); if absf(c.y - room_c.y) > 4: c = room_c
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 2, c + Vector3.DOWN * 3, 1)); if hit.is_empty(): c = ground(room_c + Vector3.UP)
	zone_n = Node3D.new(); add_child(zone_n); zone_n.global_position = c; var col := Color(1, 0.86, 0.1)
	for h in [0.1, 1.3, 2.5]: var t := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 6.9; tm.outer_radius = 7.1; tm.rings = 64; tm.ring_segments = 6; tm.material = glow(col, 1.4); t.mesh = tm; zone_n.add_child(t); t.position.y = h; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	G.hud.toast("Stand in the yellow ring until it is full", 4); var k := 0.0; goal = c + Vector3.UP * 1.5
	while k < 1.0:
		var inn := near(c, 7.1); goal = null if inn else c + Vector3.UP * 1.5; if inn: k += 0.45 / 20.0; Fx.ring(c + Vector3.UP * 0.2, G.rainbow(k), 7, 0.4)
		wave_txt = "HOLD THE RING  %d%%" % int(minf(1, k) * 100); await _feed(5)
	goal = null; zone_n.queue_free(); Fx.explosion(c + Vector3.UP, col, 7, true); await _mop()
func _reactors() -> void:
	G.hud.toast("Break the reactors. They keep calling drones", 4); var n := 3 if Run.depth < 6 else 4; var a0 := randf() * TAU
	for i in n:
		var q := room_c; for r in [13.0, 16.0, 20.0, 9.5]:
			var p := room_c + _pol(r, a0 + i * TAU / n); var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 14, p + Vector3.DOWN * 3, 1)); if h and h.normal.y > 0.95: q = h.position; break
		if q == room_c: q = ground(room_c + _pol(3.0, a0 + i * TAU / n))
		var x = load("res://scripts/pylon.gd").new(); x.position = q; add_child(x); await wait(0.2)
	var left := func(): return get_tree().get_nodes_in_group("enemy").filter(func(e): return e.kind == "pylon").size()
	while left.call() > 0: wave_txt = "REACTORS  %d / %d" % [n - left.call(), n]; await _feed(3)
	await _mop()
## Someone else's gun, once in a blue moon.
func _lucky(chance: float) -> void:
	var g := Run.gun_drop(chance); if g: Fx.explosion(room_c + Vector3.UP * 2, Color(1, 0.6, 0.1), 5, true); await pick("LEGENDARY FIND", [g])

## Every run opens with a free pick of three, before anything spawns.
func _starter() -> void:
	if not starter: return
	starter = false; await wait(0.7); await pick("%s STARTS WITH..." % Run.hero.name, Run.offer(3, 0, "hero"))

func reward(kind: String, minr := 0) -> void:
	match kind:
		"upgrade": await pick("PICK AN UPGRADE", Run.offer(3, minr))
		"hero": await pick("%s UPGRADE" % Run.hero.name, Run.offer(3, 0, "hero"))
		"shards": Run.add_shards(60); Sfx.play("pickup", 4); G.hud.toast("+%d SHARDS" % int(60 * Run.s.greed), 2.5)
		"heart": Run.s.hp += 15.0; G.player.maxhp = Run.maxhp(); G.player.heal(15); Sfx.play("pickup", 4); G.hud.toast("+15 MAX HEALTH", 2.5)
		"heal": G.player.heal(25); Sfx.play("pickup", 4); G.hud.toast("+25 HEALTH", 2.5)
		"reroll": Run.rerolls += 2; Sfx.play("pickup", 4); G.hud.toast("+2 REROLLS", 2.5)
func pick(t: String, ids: Array) -> void:
	if ids.is_empty(): return
	G.hud.pick(t, ids); await until(func(): return not G.hud.picking); got(G.hud.picked)
func got(id: String) -> void:
	if id == "": return
	if id.begins_with("ev:"): _event(id.substr(3)); return
	Run.take(id); var p = G.player; var c: Color = Run.info(id).col; Fx.ring(p.global_position + Vector3.UP * 0.3, c, 6, 0.5); Fx.confetti(p.global_position + p.look() * 3 + Vector3.UP * 2, c, 30, 9, 0.18, true); Sfx.play("weapon_get", 1)
	if id.begins_with("gun:"): var i := int(id.substr(4)); G.hud.weapon_card(i); if i > 0: Sfx.say(p.guns.VOICE[i])

## A quiet room with a strange offer: three pacts, or three odd deals.
func _mystery() -> void:
	make_room(true); _place(AR + Vector3(0, 0.2, 12)); _sky("night", 0.0); Sfx.music("calm"); _title("MYSTERY"); Fx.free_wave(AR, 125); var x := prop("pylon", AR, 1.4, 0, room); Fx.pillar(AR, Color(1, 0.2, 0.3), 1.0, 20, 1.2); x.set_meta("x", 1); goal = AR + Vector3.UP * 2
	await until(func(): return near(AR, 5)); goal = null; Sfx.play("ebeam_charge", 0, 0.6); await wait(0.5)
	if randf() < 0.5: await pick("SIGN SOMETHING", Run.pacts())
	else: var l := Run.EVENTS.keys(); l.erase("dupe" if Run.got.is_empty() else ""); l.shuffle(); await pick("MAKE A DEAL", l.slice(0, 3).map(func(k): return "ev:" + k))
	gates(AR, 17)
func _event(k: String) -> void:
	var p = G.player; Sfx.play("weapon_get", 1)
	match k:
		"gamble": var win := randf() < 0.5; Run.shards = Run.shards * 2 if win else 0; Sfx.play("wave_clear" if win else "empty", 4); G.hud.card("HEADS" if win else "TAILS", "SHARDS DOUBLED" if win else "ALL GONE")
		"bleed": p.hp = maxf(1.0, p.hp - 30); p.hurt(0.0, p.global_position); await pick("WORTH IT", Run.offer(3, 2))
		"trade": var l := Run.got.keys().filter(func(q): return Run.UP[q].r == 0 and q in Run.order); var q: String = l.pick_random() if l else ""; if q: Run.drop(q); G.hud.toast("Gave up " + Run.UP[q].n, 3)
		"dupe": var l := Run.got.keys().filter(func(q): return not Run.UP[q].has("pact")); if l: var q: String = l.pick_random(); Run.take(q); G.hud.card(Run.UP[q].n, "COUNTS ONCE MORE")
		"crate": 
			var g := Run.gun_drop(0.25)
			if g: got(g)
			else: Run.add_shards(50); G.hud.toast("Just shards. +50", 3)
	if k == "trade": for i in 2: Run.take(Run.offer(1, 1)[0]); G.hud.toast("Traded up for two rare upgrades", 3)

## Three elite rounds back to back instead of the lift.
func _gauntlet() -> void:
	make_room(); arena_name = "THE GAUNTLET"; _place(AR + Vector3(0, 0.2, room_r - 5.5)); _sky("night", 0.0); _title(arena_name); Sfx.music("hot"); theme = Run.cast.slice(0, 3); await wait(1.4); _ring_in(Color(0.7, 0.4, 1)); await _elites(3)
	await arena_clear(room_c); await reward("upgrade", 1); await reward("heal"); gates(room_c, room_r)

# gates to the next room -------------------------------------------------
func gates(c: Vector3, r: float, dir := -1.0, ground := false) -> void:
	var list: Array = Run.doors(Run.depth + 1); var base := c
	if not ground:
		var br := [box(c + Vector3(0, 0, dir * (r + 1.2)), Vector3(9, 1, 3.6), sec, self), box(c + Vector3(0, 0, dir * (r + 7.5)), Vector3(27, 1, 9), sec, self)]
		gate_n = br; base = c + Vector3(0, 0, dir * (r + 8.5)); for i in 2: var b: Node3D = br[i]; b.scale = Vector3.ONE * 0.01; var tw := create_tween(); tw.tween_interval(i * 0.3); tw.tween_property(b, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	for i in list.size():
		var d: Dictionary = list[i]; var p := base + Vector3((i - (list.size() - 1) * 0.5) * 8.6, 2.7, 0); var n := Node3D.new(); add_child(n); n.global_position = p; var m := prop("ring", Vector3.ZERO, 0.56, 0.0, n); m.name = "m"
		var q := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 2.35; cy.bottom_radius = 2.35; cy.height = 0.05; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.albedo_color = Color(d.col.darkened(0.25), 0.82); cy.material = mt; q.mesh = cy; q.rotation.x = PI / 2; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(q)
		var t := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 2.3; tm.outer_radius = 2.5; tm.material = glow(d.col, 1.6); t.mesh = tm; t.rotation.x = PI / 2; n.add_child(t)
		for l in [[d.t, 62, 0.35, Color.WHITE], [d.sub, 36, -0.45, Color.WHITE]]: var lb := Label3D.new(); lb.text = l[0]; lb.font = G.hud.disp if l[1] > 40 else G.hud.fnum; lb.font_size = l[1]; lb.pixel_size = minf(0.0098, 0.072 / l[0].length()) if l[1] > 40 else 0.0085; lb.outline_size = 16; lb.outline_modulate = Color(0.075, 0.055, 0.16); lb.modulate = l[3]; lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; lb.render_priority = 3; lb.outline_render_priority = 2; n.add_child(lb); lb.position = Vector3(0, l[2], -dir * 0.5)
		n.scale = Vector3.ONE * 0.01; var tw := create_tween(); tw.tween_interval(0.5 + i * 0.18); tw.tween_callback(func(): Sfx.at("combine", p, 2, 1.0 + i * 0.15); Fx.ring(p, d.col, 5, 0.4, Vector3.BACK)); tw.tween_property(n, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		doors.append({n = n, d = d, p = p, arm = 1.3})
	if list.size() == 1: goal = doors[0].p
func _close_gates() -> void:
	for x in doors: x.n.queue_free()
	for b in gate_n: b.queue_free()
	doors.clear(); gate_n = []

# other rooms --------------------------------------------------------------
func _arrival() -> void:
	_clean(); zone = "arrival"; _place(SPAWN[0]); G.hud.card("ARRIVAL", "THE CITY NEEDS ITS COLOR BACK"); _sky("morning", 0.0); Sfx.music("calm"); goal = Vector3(0, 3, -46); await _starter()
	await until(func(): return G.player.global_position.z < -36 and G.player.global_position.y > 1.5)
	goal = null; G.hud.toast("Drones. Every kill paints the city.  R to reload", 4); Sfx.music("hot")
	for i in 4: spawn("skitter", Vector3(-4.5 + i * 3, 2.1, -50.5 - (i % 2))); await wait(0.15)
	await until(func(): return alive_count() == 0)
	Sfx.music("calm"); goal = Vector3(0, 1.5, -76); G.player.heal(100); await until(func(): return G.player.global_position.z < -71 and G.player.is_on_floor()); enter({type = "fight", reward = "heal"})

func _wind() -> void:
	_place(SPAWN[2]); _bridge(1, true); sec = 2; _sky("coral", 0.0); Sfx.music("hot"); _title("WINDWALK"); clock = 26.0; goal = Vector3(0, 3, -175); G.hud.toast("Beat the clock for double shards", 3)
	var tick := func(): while zone == "wind" and clock > 0 and goal != null: wave_txt = "%.1f" % clock; await get_tree().process_frame
	tick.call(); await until(func(): return G.player.global_position.z < -173 and G.player.is_on_floor()); goal = Vector3(0, 6, -227); for p in [Vector3(-8, 9, -205), Vector3(9, 10, -212), Vector3(0, 8, -200)]: spawn("wisp", p)
	await until(func(): return G.player.global_position.z < -223 and G.player.is_on_floor()); var ok := clock > 0; clock = -1; goal = null; wave_txt = ""; await _mop(); Run.add_shards(70 if ok else 35); G.hud.card("IN TIME" if ok else "TOO SLOW", "+%d SHARDS" % int((70 if ok else 35) * Run.s.greed)); Sfx.play("wave_clear")
	Fx.free_wave(Vector3(0, 4, -228), 90); await reward("upgrade"); gates(A2 + Vector3(0, 0, 27), 0, 1.0, true)

func _rail_room() -> void:
	_place(Vector3(0, 10.2, -504.5)); _bridge(4, true); sec = 4; _sky("dusk", 0.0); Sfx.music("calm"); _title("THE RAIL"); var st := Vector3(0, 10, -509.5); goal = st + Vector3.UP * 1.5; await until(func(): return near(st, 2.4))
	goal = null; Sfx.music("hot"); G.player.ride(rail_c, Transform3D(), 25.0); G.hud.toast("Wisps drop shards. Shoot fast", 3); var s0 := Run.shards
	for i in 9:
		var o := rail_c.get_baked_length() * (0.14 + i * 0.085); var e = spawn("wisp", rail_c.sample_baked(o) + Vector3(randf_range(-7, 7), randf_range(3, 6), 0)); e.atk = 1.4 + i * 0.6; e.hp *= 0.6; await wait(0.65)
	await until(func(): return G.player.rail == null and G.player.is_on_floor()); G.player.safe = A4 + Vector3(0, 0.2, 28); G.player.floor_y = A4.y - 22; kill_y = A4.y - 30; await _mop(); Run.add_shards(20); G.hud.card("END OF THE LINE", "+%d SHARDS" % (Run.shards - s0)); Fx.free_wave(A4, 125); await reward("upgrade"); gates(A4 + Vector3(0, 0, 24), 0, 1.0, true)

func _shop() -> void:
	make_room(true); _place(AR + Vector3(0, 0.2, 12)); _sky("candy", 0.0); Sfx.music("calm"); _title("MARKET"); Fx.free_wave(AR, 125); G.hud.toast("Walk up to an item and press E to buy", 4)
	var ids: Array = Run.offer(3) + Run.offer(1, 2); var l := []; for i in ids: if not i in l.map(func(q): return q.id): l.append({id = i, cost = Run.price(i)})
	var g := Run.gun_drop(0.55); if g: l.append({id = g, cost = Run.price(g)})
	l.append({id = "heal", cost = 35})
	for i in l.size():
		var x: Dictionary = l[i]; var a := lerpf(-1.0, 1.0, float(i) / maxi(1, l.size() - 1)); var p := AR + Vector3(a * 10.5, 0, -2.5 - 4.5 * cos(a * 1.4)); var f: Dictionary = {n = "PAINT KIT", d = "Heal 35", col = Color(0.2, 0.95, 0.5)} if x.id == "heal" else Run.info(x.id); x.col = f.col
		var n := Node3D.new(); add_child(n); n.global_position = p; x.n = n; var cy := CylinderMesh.new(); cy.top_radius = 0.75; cy.bottom_radius = 0.95; cy.height = 0.9; var m := MeshInstance3D.new(); m.mesh = cy; m.material_override = mats[sec]; n.add_child(m); m.position.y = 0.45
		var it: Node3D
		if x.id.begins_with("gun:"): it = load("res://scripts/weapons.gd").world_copy(G.model(G.player.guns.DATA[int(x.id.substr(4))].model)); it.scale = Vector3.ONE * 2.0
		else: it = MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.75, 0.75, 0.75); pm.material = glow(f.col, 1.2); it.mesh = pm
		n.add_child(it); it.position.y = 1.6; x.it = it; x.p = p; x.sold = false; x.name = f.n; x.desc = f.d; stalls.append(x)
		var t := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.95; tm.outer_radius = 1.05; tm.material = glow(f.col); t.mesh = tm; n.add_child(t); t.position.y = 0.06
		var lb := Label3D.new(); lb.text = "%s\n%d" % [f.n, x.cost]; lb.font = G.hud.fnum; lb.font_size = 44; lb.pixel_size = 0.007; lb.outline_size = 14; lb.outline_modulate = Color(0.075, 0.055, 0.16); lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; n.add_child(lb); lb.position.y = 2.75; x.lb = lb
	await wait(0.6); gates(AR, 17)
func stall():
	for x in stalls: if not x.sold and near(x.p, 2.6): return x
	return null
## E near a stall buys instead of grappling.
func use() -> bool:
	var x = stall(); if x == null: return false
	if Run.shards < x.cost: Sfx.play("empty"); G.hud.toast("Need %d more shards" % (x.cost - Run.shards), 1.6); return true
	Run.shards -= x.cost; x.sold = true; x.it.visible = false; x.lb.text = "SOLD"; Fx.explosion(x.p + Vector3.UP * 1.5, x.col, 2)
	if x.id == "heal": G.player.heal(35); Sfx.play("pickup", 4)
	else: got(x.id); if not x.id.begins_with("gun:"): G.hud.toast(x.name + ": " + x.desc, 3)
	return true

## Arena, colour, voice, tip, helpers and entrance of each mini boss.
const BOSS := {
	rampart = [A2, 36.0, "coral", Color(1, 0.55, 0.15), "v_rampart", "Its plate is armored. Bait the charge into a pillar", ["skitter", "trooper"], Vector3(0, 45, -14)],
	wyrm = [A4, 34.0, "dusk", Color(0.2, 1, 0.8), "v_wyrm", "Hit any segment. The head takes extra", ["skitter", "trooper"], Vector3(30, -40, 0)],
	brood = [A4, 34.0, "candy", Color(1, 0.2, 0.55), "v_brood", "The glowing sac on her back takes nearly double", [], Vector3(0, 30, -14)],
	whirl = [A2, 36.0, "morning", Color(1, 0.8, 0.12), "v_whirl", "Its blades deflect shots while it bounces. Wait until it is dizzy", ["skitter", "trooper"], Vector3(0, 40, -14)],
	double = [A3, 34.0, "throne", Color(0.9, 0.92, 1), "v_double", "It dodges like you. Punish it when it slumps", [], Vector3(0, 1, 14)]}
func _boss_room() -> void:
	var B: Array = BOSS[door.boss]; var c: Vector3 = B[0]; var gd: bool = c == A3; sec = {A2: 2, A3: 3, A4: 4}[c]; room_c = c; room_r = B[1]; _pillars(); _place(c + Vector3(0, 0.2, 29 if not gd else -29), PI if gd else 0.0); _sky(B[2], 0.0); Sfx.music("none"); G.player.guns.refill(1); _title("MINI BOSS"); await wait(1.8)
	barrier(c, room_r - 0.5, 24, B[3]); Sfx.say(B[4]); Sfx.music("boss"); var b = load("res://scripts/%s.gd" % door.boss).new(); b.origin = c; b.position = c + B[7]; add_child(b); var nm: String = Run.MINIS[door.boss]; G.hud.card(nm, "MINI BOSS")
	G.hud.toast(B[5], 4); if B[6]: _adds(b, B[6], c, 26, 13.0)
	await boss_run(b, nm); await _mop()
	Run.add_shards(50); await arena_clear(c); await reward("hero"); G.player.heal(20); await _lucky(0.08); gates(c, room_r, 1.0 if gd else -1.0)

func _ascent() -> void:
	G.hud.flash_white(1.2); _place(AE + Vector3(0, 0.2, 6), 0.0, -14.0); sec = 5; room_c = AE; room_r = 14; kill_y = -20; _sky("night", 0); ascent = true; Sfx.music("hot"); _title("ASCENT"); barrier(AE, 13.6, 24, Color(0.7, 0.4, 1)); Sfx.play("explode_big", -4, 0.7); Fx.shake(0.6)
	var T := [0.0]; var total := 38.0
	var ck := func(): while is_inside_tree() and ascent: T[0] += get_process_delta_time(); wave_txt = "ASCENT  %d%%" % int(minf(1, T[0] / total) * 100); await get_tree().process_frame
	ck.call(); await wait(1.6)
	for w in [[Run.cast[0], 2, "skitter", 3], ["trooper", 3, "skitter", 4], [Run.cast[1], 2, Run.cast[2], 1, "skitter", 2], ["brute", 1, "skitter", 5]]:
		for i in range(0, w.size(), 2): for j in w[i + 1]: spawn(w[i], spot(AE, 11, w[i] == "wisp")); await wait(0.18)
		var t0: float = T[0]; await until(func(): return alive_count() <= 1 and T[0] - t0 > 4 or T[0] - t0 > 12)
	await until(func(): return alive_count() == 0 and T[0] > total); ascent = false; wave_txt = ""; Fx.free_wave(AE, 60); G.player.heal(25); await wait(0.8); await reward("upgrade", 1); G.hud.flash_white(1.4); enter(Run.doors(Run.ROOMS)[0])

func _final() -> void:
	_place(AF + Vector3(0, 0.2, 28)); sec = 5; room_c = AF; room_r = 37; _sky("throne", 0); Sfx.music("none"); G.player.guns.refill(1); goal = AF + Vector3.UP * 2; await until(func(): return near(AF, 22) or G.player.global_position.z < AF.z + 22); goal = null
	barrier(AF, 36.5, 24, Color(1, 1, 1)); await wait(0.8); var ecl: bool = Run.final_boss == "eclipse"; Sfx.say("v_eclipse" if ecl else "v_boss"); Sfx.music("boss"); var b = load("res://scripts/%s.gd" % Run.final_boss).new(); b.origin = AF; add_child(b); var nm: String = Run.FINALS[Run.final_boss]; G.hud.card(nm, "IT SWALLOWED THE SUN. CRACK IT OPEN" if ecl else "IT TOOK THE COLOR. TAKE IT BACK"); b.intro(); G.hud.boss_name = nm; boss = b
	await wait(4.0); if not ecl: G.hud.toast("Break its hands. The gems take extra damage", 4)
	heal_drip(b); var ok := [false]; b.died.connect(func(): ok[0] = true); await until(func(): return ok[0])
	# --- finale
	boss = null; G.playing = false; var p = G.player; p.inv = 999; p.over_t = 0.01; G.hud.toast_txt = ""; Sfx.music("none"); G.slowmo(0.12, 1700); Sfx.play("crack", 6); G.hud.flash_white(0.25); b.boom(); Sfx.play("explode_big", 6, 0.7); Fx.shake(1)
	for e in get_tree().get_nodes_in_group("enemy"): e.queue_free()
	drop_barrier(); await wait(0.5); Sfx.play("wave_clear", 6); Fx.free_wave(AF, 260); _sky("finale", 5); Sfx.say("v_win"); Sfx.music("calm"); G.hud.ripple(); G.hud.card("PRISM BROKEN", "THE CITY IS FREE")
	for i in 34:
		var q := AF + Vector3(randf_range(-32, 32), randf_range(9, 24), randf_range(-60, 20)); var c: Color = G.RAINBOW[i % 7]; Fx.explosion(q, c, 5); Fx.confetti(q, c, 50, 16, 0.3, true); Sfx.at("explode", q, 2, randf_range(0.9, 1.5)); Fx.splat(Vector3(q.x, AF.y, clampf(q.z, AF.z - 30, AF.z + 30)), c, 5); await wait(0.17)
	await wait(0.5); G.hud.results(true)

func died() -> void:
	G.playing = false; gen += 1; G.hud.death(); Sfx.music("none"); await get_tree().create_timer(2.3, true, false, true).timeout; if is_inside_tree(): G.hud.results(false)
func _adds(b, kinds: Array, c: Vector3, r: float, every: float) -> void:
	while is_instance_valid(b) and b.alive:
		await wait(every)
		if is_instance_valid(b) and b.alive and alive_count() < 3: for i in 3: spawn(kinds[i % kinds.size()], spot(c, r, kinds[i % kinds.size()] == "wisp")); await wait(0.2)
func _mop() -> void:
	for e in get_tree().get_nodes_in_group("enemy"): if e.has_method("init") and e.alive: e.mod = ""; e.hp = 0; e._die(Vector3.UP, {pop = true})
	await wait(1.4)
func finale_color() -> void: _sky("finale", 3); Fx.free_wave(AF, 90); Sfx.play("wave_clear", 4)
func heal_drip(b) -> void:
	while is_instance_valid(b) and b.alive:
		await wait(9.0)
		if G.player.hp < G.player.maxhp * 0.65: drop(AF + Vector3(randf_range(-15, 15), 6, randf_range(-10, 20)), 3)

# hero select stage -----------------------------------------------------------
func show_heroes(on: bool) -> void:
	select = on
	if not on or lineup: return
	for i in Run.HEROES.size():
		var h: Dictionary = Run.HEROES[i]; var n := Node3D.new(); add_child(n); n.position = HS + Vector3((i - 1.5) * 1.95, 0, 0); var m := G.model(h.model); n.add_child(m); m.rotation.y = PI
		var g: Node3D = load("res://scripts/weapons.gd").world_copy(G.model(G_DATA[h.gun].model)); m.add_child(g); g.position = [Vector3(0.265, 1.15, -0.33), Vector3(0.45, 1.13, -0.62), Vector3(0.24, 1.22, -0.36), Vector3(0.3, 0.86, -0.42)][i]; g.scale = Vector3.ONE * 1.25
		var d := disk(Vector3.ZERO, 1.05, i, n, false); d.collision_layer = 0; d.position.y = -0.8; lineup.append(n)
	Fx.free_wave(HS, 60)

# ------------------------------------------------------------------ tick
func _physics_process(dt: float) -> void:
	var p = G.player
	if ascent: for s in scroll: s.position.y -= 34 * dt; if s.position.y < AE.y - (190 if s.scale.x < 2 else 70): s.position.y += 370 if s.scale.x < 2 else 364
	if p == null or p.dead: return
	field_mat.set_shader_parameter("player_pos", p.center()); if clock > 0.0: clock = maxf(0.0, clock - dt)
	for x in doors:
		x.arm -= dt
		if x.arm <= 0 and p.center().distance_to(x.p) < 2.0: enter(x.d); return
	for x in pads:
		x.cd -= dt; var d: Vector3 = p.global_position - x.p
		if x.cd <= 0 and d.y < 0.9 and d.y > -0.3 and Vector2(d.x, d.z).length() < 1.7: x.cd = 0.4; p.hop(x.v); Fx.ring(x.p + Vector3.UP * 0.4, Color(0.3, 1, 1), 4, 0.4); Fx.burst(x.p, Color(0.3, 1, 1), 20, 14, 0.14, 0.5, Vector3.UP)
	for r in rings:
		r.cd -= dt
		if r.cd <= 0 and p.center().distance_to(r.p) < r.r: r.cd = 5; Sfx.play("ring", -3, 1.0 + randf() * 0.2); Fx.burst(r.p, G.rainbow(randf()), 26, 16, 0.15, 0.5); Fx.ring(r.p, G.rainbow(randf()), r.r * 1.6, 0.5, -r.m.global_basis.z); p.fovk = maxf(p.fovk, 0.8); G.add_style("RING", 5); var tw := create_tween(); var s: Vector3 = r.m.scale; tw.tween_property(r.m, "scale", s * 1.25, 0.08); tw.tween_property(r.m, "scale", s, 0.4)
	for h in hints: if not h.done and h.s == zone and near(h.p, h.r): h.done = true; G.hud.toast(h.t, 5.0)
	for i in range(pickups.size() - 1, -1, -1):
		var o: Dictionary = pickups[i]; o.t += dt; var d: Vector3 = p.center() - o.m.global_position
		if o.t > 0.5 and (d.length() < 16 or o.t > 6): o.v = o.v.lerp(d.normalized() * 34, 1 - exp(-dt * 7))
		else:
			o.v.y -= 22 * dt; var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o.m.global_position, o.m.global_position + o.v * dt + Vector3.DOWN * 0.3, 1)); if h: o.v = o.v.bounce(h.normal) * 0.5
		o.m.global_position += o.v * dt; o.m.rotate_y(dt * 5)
		if o.t > 0.35 and d.length() < 1.3: p.heal(4 * (1.0 + Run.s.snack)); p.gain(1.0 + 3.0 * Run.s.snack); Sfx.play("pickup", -9, 1.0 + randf() * 0.3); Fx.burst(o.m.global_position, Color(0.3, 1, 0.5), 5, 5, 0.09); o.m.queue_free(); pickups.remove_at(i)
		elif o.t > 25: o.m.queue_free(); pickups.remove_at(i)

func _process(dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for x in peds: if x.n.get_child_count() > 0 and x.n.scale.x < 1.1: x.n.get_child(0).rotation.y = t * 1.6; x.n.get_child(0).position.y = 1.5 + sin(t * 2) * 0.15
	for a in get_tree().get_nodes_in_group("anchor"): a.rotation = Vector3(t * 0.7, t, 0)
	for x in stalls: x.it.rotation.y = t * 1.5; x.it.position.y = 1.65 + sin(t * 2 + x.p.x) * 0.1
	for x in doors: x.n.get_node("m").rotation.z = t * 0.6
	if G.player == null and select:
		menu_cam.h_offset = 0; menu_cam.fov = 42; var hi: int = G.hud.sel; menu_cam.look_at_from_position(HS + Vector3(-1.5, 1.7, 11.6), HS + Vector3(-2.1, 0.85, 0))
		for i in lineup.size(): lineup[i].position.z = lerpf(lineup[i].position.z, HS.z + (1.9 if i == hi else 0.0), 1 - exp(-dt * 9)); lineup[i].rotation.y = lerp_angle(lineup[i].rotation.y, sin(t * 0.9) * 0.45 if i == hi else -0.12, 1 - exp(-dt * 7))
	elif G.player == null: menu_cam.fov = 70; var a := t * 0.07; menu_cam.look_at_from_position(A1 + Vector3(sin(a) * 40, 15 + sin(t * 0.2) * 3, cos(a) * 40), A1 + Vector3(0, 4, 0)); menu_cam.h_offset = -7
