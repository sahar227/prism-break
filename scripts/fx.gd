extends Node3D
## All transient visuals. Particles go through three shared GPU systems; meshes are pooled and
## driven by per-instance shader parameters so no materials are created at runtime.

const BIG := 96
const SMALL := 64
var paint_img: Image
var paint_tex: ImageTexture
var grid_tex: ImageTexture
var _gdirty := false
var _dirty := true
var lite := false       # browser renderer: no GPU particle emission, so MultiMeshes carry the launch data instead
var _now := 0.0
var _splats := []       # index -> {pos, r, target, col}
var _bi := 0
var _si := 0
var _freed := []        # {pos, r, max, live}
var sparks
var chunks
var puffs
var _pool := {}
var _live := []
var _lights: Array[OmniLight3D] = []
var _li := 0
var _nums := []
var trauma := 0.0

func _ready() -> void:
	paint_img = Image.create(BIG + SMALL, 3, false, Image.FORMAT_RGBAF)
	paint_tex = ImageTexture.create_from_image(paint_img)
	grid_tex = ImageTexture.create_from_image(Image.create(64, 256, false, Image.FORMAT_RF))
	for i in BIG + SMALL: _splats.append(null)
	lite = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var q := QuadMesh.new(); q.size = Vector2(0.35, 1.6); q.material = _pmat(true, "spark")
	sparks = _system(q, 3000, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY)
	var b := BoxMesh.new(); b.size = Vector3(1, 1, 0.35); b.material = _pmat(false, "")
	chunks = _system(b, 2200, GPUParticles3D.TRANSFORM_ALIGN_DISABLED)
	var q2 := QuadMesh.new(); q2.size = Vector2(1, 1); q2.material = _pmat(true, "puff")
	puffs = _system(q2, 900, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	for i in 10:
		var l := OmniLight3D.new(); l.light_energy = 0; l.shadow_enabled = false; l.visible = false; add_child(l); _lights.append(l)

func _pmat(add: bool, tex: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var p := Vector2(x - 15.5, y - 15.5) / 15.5
				var a := clampf(1.0 - p.length(), 0, 1); a = pow(a, 0.7) if tex == "spark" else a * a
				im.set_pixel(x, y, Color(1, 1, 1, a))
		m.albedo_texture = ImageTexture.create_from_image(im)
	else:
		m.roughness = 0.35; m.emission_enabled = false
	return m

func _system(mesh: Mesh, n: int, align: int):
	if lite:
		var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/part_%s.gdshader" % ("chunk" if mesh is BoxMesh else "glow")); mt.set_shader_parameter("streak", align == GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY); mesh.material = mt
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = n / 2
		for i in mm.instance_count: mm.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3(-99, 0, 0), Vector3.ZERO, Vector3.ZERO))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
		return {mm = mm, mat = mt, i = 0, n = n / 2}
	var g := GPUParticles3D.new(); g.amount = n; g.lifetime = 6.0; g.local_coords = false; g.transform_align = align
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/part.gdshader"); g.process_material = m
	g.draw_pass_1 = mesh; g.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); g.emitting = false; g.fixed_fps = 0; g.interpolate = false
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g); return g

func _emit(sys, pos: Vector3, vel: Vector3, c: Color, size: float, life: float, grav: float, drag: float) -> void:
	if lite:
		var i: int = sys.i; sys.i = (i + 1) % sys.n; sys.mm.set_instance_transform(i, Transform3D(vel, Vector3(_now, randf() * 60.0, 0), Vector3.ZERO, pos)); sys.mm.set_instance_color(i, c); sys.mm.set_instance_custom_data(i, Color(size, life, grav, drag)); return
	sys.emit_particle(Transform3D(Basis().scaled(Vector3.ONE * size), pos), vel, c, Color(size, life, grav, drag), 31)

func _rv() -> Vector3:
	return Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()

func burst(pos: Vector3, col: Color, n := 14, speed := 12.0, size := 0.12, life := 0.45, dir := Vector3.ZERO, grav := 14.0) -> void:
	for i in n:
		var v := (_rv() + dir * 1.6).normalized() * speed * randf_range(0.3, 1.2)
		var c := col.lerp(Color.WHITE, randf() * 0.4) * 2.2; c.a = 1
		_emit(sparks, pos, v, c, size * randf_range(0.6, 1.4), life * randf_range(0.5, 1.3), grav, 2.0)

func confetti(pos: Vector3, col: Color, n := 14, speed := 9.0, size := 0.16, multi := false, dir := Vector3.UP) -> void:
	for i in n:
		var c := G.RAINBOW[randi() % 7] if multi else col.lerp(G.RAINBOW[randi() % 7], 0.25 * randf())
		_emit(chunks, pos + _rv() * 0.4, (_rv() + dir * 0.7) * speed * randf_range(0.4, 1.3), c, size * randf_range(0.5, 1.5), randf_range(0.7, 1.7), 20.0, 0.8)

func smoke(pos: Vector3, col: Color, n := 6, size := 1.6, speed := 3.0) -> void:
	for i in n:
		var c := col * randf_range(0.35, 0.7); c.a = 1
		_emit(puffs, pos + _rv() * size * 0.3, _rv() * speed, c, size * randf_range(0.7, 1.4), randf_range(0.35, 0.8), -1.5, 2.5)

# ---- pooled meshes -------------------------------------------------------
func _take(kind: String) -> MeshInstance3D:
	if not _pool.has(kind): _pool[kind] = []
	if _pool[kind].size() > 0:
		var r: MeshInstance3D = _pool[kind].pop_back(); r.visible = true; return r
	var m := MeshInstance3D.new(); var mesh: PrimitiveMesh; var sh := kind
	match kind:
		"ring", "marker": mesh = PlaneMesh.new(); mesh.size = Vector2(2, 2)
		"flash": mesh = SphereMesh.new(); mesh.radius = 1; mesh.height = 2; mesh.radial_segments = 24; mesh.rings = 14
		"beam": mesh = CylinderMesh.new(); mesh.top_radius = 1; mesh.bottom_radius = 1; mesh.height = 1; mesh.radial_segments = 12; mesh.rings = 1; mesh.cap_top = false; mesh.cap_bottom = false
		"pillar": mesh = CylinderMesh.new(); mesh.top_radius = 1; mesh.bottom_radius = 1; mesh.height = 1; mesh.radial_segments = 20; mesh.rings = 1; mesh.cap_top = false; mesh.cap_bottom = false
	var key := "_mat_" + kind
	if not _pool.has(key):
		var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/%s.gdshader" % sh); _pool[key] = mt
	mesh.material = _pool[key]; m.mesh = mesh; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m); return m

func give(kind: String, m: MeshInstance3D) -> void:
	m.visible = false; _pool[kind].append(m)

func ring(pos: Vector3, col: Color, radius := 4.0, dur := 0.4, normal := Vector3.UP) -> void:
	var m := _take("ring"); var up := normal.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	m.global_transform = Transform3D(Basis(x, up, x.cross(up)), pos)
	m.set_instance_shader_parameter("col", col); _live.append({k = "ring", m = m, t = 0.0, d = dur, r = radius, b = m.global_basis})

func flash(pos: Vector3, col: Color, radius := 1.0, dur := 0.25, light := true) -> void:
	var m := _take("flash"); m.global_transform = Transform3D(Basis(), pos)
	m.set_instance_shader_parameter("col", col); _live.append({k = "flash", m = m, t = 0.0, d = dur, r = radius, b = Basis(_rv(), randf() * TAU)})
	if light: glow(pos, col, radius * 5.0 + 3.0, 5.0, dur * 1.4)

func beam(a: Vector3, b: Vector3, col: Color, w := 0.06, dur := 0.12) -> void:
	var v := b - a; var l := v.length()
	if l < 0.05: return
	var m := _take("beam"); m.global_transform = Transform3D(_along(v / l), (a + b) * 0.5)
	m.set_instance_shader_parameter("col", col); _live.append({k = "beam", m = m, t = 0.0, d = dur, r = w, l = l, b = m.global_basis})

func pillar(pos: Vector3, col: Color, r := 1.0, h := 18.0, dur := 0.7) -> void:
	var m := _take("pillar"); m.global_transform = Transform3D(Basis(), pos + Vector3.UP * h * 0.5)
	m.set_instance_shader_parameter("col", col); _live.append({k = "pillar", m = m, t = 0.0, d = dur, r = r, l = h, b = Basis()})

## Ground telegraph that fills over `dur`.
func marker(pos: Vector3, col: Color, radius: float, dur: float) -> void:
	var m := _take("marker"); m.global_transform = Transform3D(Basis().scaled(Vector3(radius, 1, radius)), pos + Vector3.UP * 0.07)
	m.set_instance_shader_parameter("col", col); _live.append({k = "marker", m = m, t = 0.0, d = dur, r = radius, b = Basis()})

func _along(y: Vector3) -> Basis:
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

func glow(pos: Vector3, col: Color, rng := 8.0, energy := 4.0, dur := 0.25) -> void:
	var l := _lights[_li]; _li = (_li + 1) % _lights.size()
	l.global_position = pos; l.light_color = col; l.omni_range = rng; l.light_energy = energy; l.visible = true
	l.set_meta("e", energy); l.set_meta("d", dur); l.set_meta("t", 0.0)

func explosion(pos: Vector3, col: Color, r := 4.0, big := false) -> void:
	flash(pos, col, r * 0.75, 0.4 if not big else 0.8); flash(pos, Color.WHITE, r * 0.4, 0.18, false)
	ring(pos, col, r * 1.5, 0.45 if not big else 0.9)
	burst(pos, col, 26 if not big else 70, r * 5.0, 0.16, 0.6); smoke(pos, col, 7 if not big else 16, r * 0.7, r)
	confetti(pos, col, 12 if not big else 60, r * 2.6, 0.2, big)
	shake(0.35 if not big else 0.9, pos)

func number(pos: Vector3, amount: float, col: Color, crit := false) -> void:
	var l: Label3D
	if _nums.size() < 40:
		l = Label3D.new(); l.font = load("res://assets/fonts/ChakraPetch-Bold.ttf"); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
		l.fixed_size = true; l.outline_size = 14; l.font_size = 48; l.render_priority = 5; add_child(l)
	else: l = _nums.pop_front().l
	l.visible = true; l.text = str(int(ceil(amount))); l.modulate = col; l.outline_modulate = Color(0.09, 0.07, 0.17, 0.9)
	var s := 0.00075 if not crit else 0.00115
	_nums.append({l = l, t = 0.0, s = s, v = Vector3(randf_range(-1.6, 1.6), 3.6, randf_range(-1.6, 1.6))}); l.global_position = pos + _rv() * 0.3; l.pixel_size = s * 1.8

# ---- paint ---------------------------------------------------------------
func splat(pos: Vector3, col: Color, r := 2.2) -> void:
	_splats[_bi] = {pos = pos, r = 0.05, target = r, col = col}; _put(_bi); _gdirty = true; _bi = (_bi + 1) % BIG
func dab(pos: Vector3, col: Color, r := 0.35) -> void:
	var i := BIG + _si; _splats[i] = {pos = pos, r = r * 0.5, target = r, col = col}; _put(i); _gdirty = true; _si = (_si + 1) % SMALL
func _put(i: int) -> void:
	var s = _splats[i]
	paint_img.set_pixel(i, 0, Color(s.pos.x, s.pos.y, s.pos.z, s.r)); paint_img.set_pixel(i, 1, s.col.srgb_to_linear()); _dirty = true

## Throw paint from a kill onto nearby surfaces.
func paint_kill(pos: Vector3, col: Color, r := 2.6) -> void:
	var sp := get_world_3d().direct_space_state; var n := 0
	for d in [Vector3.DOWN, _rv() + Vector3.DOWN * 0.2, _rv(), _rv()]:
		var q := PhysicsRayQueryParameters3D.create(pos, pos + d.normalized() * 7.0, G.L_WORLD); var h := sp.intersect_ray(q)
		if h and n < 2: splat(h.position, col, r * randf_range(0.8, 1.25) * (1.0 if n == 0 else 0.7)); n += 1

## Lists the splats that can reach each 4 m cell (wrapping every 256 m), so a pixel only looks at its own few.
func _grid() -> void:
	var cells := {}
	for i in _splats.size():
		var s = _splats[i]
		if s == null: continue
		var r: float = s.target * 1.62; var x0 := floori((s.pos.x - r) * 0.25); var z0 := floori((s.pos.z - r) * 0.25)
		for z in range(z0, mini(floori((s.pos.z + r) * 0.25), z0 + 63) + 1):
			for x in range(x0, mini(floori((s.pos.x + r) * 0.25), x0 + 63) + 1):
				var c := (z & 63) * 64 + (x & 63)
				if cells.has(c): cells[c].append(i)
				else: cells[c] = [i]
	var a := PackedFloat32Array(); a.resize(64 * 256); var o := 0
	for c in cells:
		var q: Array = cells[c]
		if o + q.size() > 64 * 192: break
		a[c] = o * 256 + q.size()
		for i in q: a[4096 + o] = i; o += 1
	grid_tex.update(Image.create_from_data(64, 256, false, Image.FORMAT_RF, a.to_byte_array()))

func free_wave(pos: Vector3, maxr := 130.0) -> void:
	if _freed.size() >= 8: _freed.pop_front()
	_freed.append({pos = pos, r = 0.1, max = maxr, live = 1.0})

func clear_paint() -> void:
	paint_img.fill(Color(0, 0, 0, 0)); _dirty = true; _gdirty = true; _freed.clear()
	for i in _splats.size(): _splats[i] = null

func shake(a: float, pos = null) -> void:
	if pos != null and G.player: a *= clampf(1.3 - G.player.global_position.distance_to(pos) / 32.0, 0.0, 1.0)
	trauma = clampf(trauma + a, 0.0, 1.0)

func _process(d: float) -> void:
	trauma = maxf(0.0, trauma - d * 1.7)
	for i in _splats.size():
		var s = _splats[i]
		if s != null and s.r < s.target: s.r = minf(s.target, s.r + (s.target - s.r + 0.1) * d * 14.0); _put(i)
	for i in _freed.size():
		var f = _freed[i]
		if f.r < f.max: f.r = minf(f.max, f.r + d * (14.0 + f.r * 0.9)); _dirty = true
		elif f.live > 0.0: f.live = maxf(0.0, f.live - d); _dirty = true
		if _dirty: paint_img.set_pixel(i, 2, Color(f.pos.x, f.pos.y, f.pos.z, f.r)); paint_img.set_pixel(i + 8, 2, Color(f.live, 0, 0, 0))
	if _dirty: paint_tex.update(paint_img); _dirty = false
	if _gdirty: _grid(); _gdirty = false
	if lite:
		_now += d
		for s in [sparks, chunks, puffs]: s.mat.set_shader_parameter("now", _now)
	for i in range(_live.size() - 1, -1, -1):
		var e = _live[i]; e.t += d; var k: float = e.t / e.d
		if k >= 1.0: give(e.k, e.m); _live.remove_at(i); continue
		var m: MeshInstance3D = e.m; m.set_instance_shader_parameter("k", k)
		match e.k:
			"ring": m.global_basis = e.b.scaled_local(Vector3.ONE * maxf(0.01, e.r * (1.0 - pow(1.0 - k, 3.0))))
			"flash": m.global_basis = e.b.scaled(Vector3.ONE * maxf(0.01, e.r * (0.35 + 0.65 * (1.0 - pow(1.0 - k, 4.0)))))
			"beam": m.global_basis = e.b.scaled_local(Vector3(e.r * (1.0 - k * 0.7), e.l, e.r * (1.0 - k * 0.7)))
			"pillar": m.global_basis = Basis().scaled(Vector3(e.r * (1.0 - k * k), e.l, e.r * (1.0 - k * k)))
	for l in _lights:
		if l.visible:
			var t: float = l.get_meta("t") + d; l.set_meta("t", t); var k: float = t / l.get_meta("d")
			if k >= 1.0: l.visible = false
			else: l.light_energy = l.get_meta("e") * (1.0 - k)
	for i in range(_nums.size()):
		var n = _nums[i]
		if not n.l.visible: continue
		n.t += d; n.v.y -= d * 9.0; n.l.global_position += n.v * d; n.l.pixel_size = n.s * (1.0 + 0.8 * maxf(0.0, 1.0 - n.t * 8.0))
		n.l.modulate.a = clampf((0.75 - n.t) * 4.0, 0, 1); n.l.outline_modulate.a = n.l.modulate.a * 0.9
		if n.t > 0.75: n.l.visible = false

func reset() -> void:
	for e in _live: give(e.k, e.m)
	_live.clear(); trauma = 0.0; clear_paint()
