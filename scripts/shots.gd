extends Node3D
## Every projectile and floor shockwave in the game, simulated in one place.

var list := []
var waves := []
var _pool: Array[MeshInstance3D] = []
var _mesh: SphereMesh
var _mat: ShaderMaterial

func _ready() -> void:
	G.shots = self
	_mesh = SphereMesh.new(); _mesh.radius = 1; _mesh.height = 2; _mesh.radial_segments = 14; _mesh.rings = 7
	_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/orb.gdshader"); _mesh.material = _mat

func _take(col: Color) -> MeshInstance3D:
	var m: MeshInstance3D
	if _pool.is_empty():
		m = MeshInstance3D.new(); m.mesh = _mesh; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	else: m = _pool.pop_back(); m.visible = true
	m.set_instance_shader_parameter("col", col); return m

## o: dmg, r, life, enemy(bool), grav, bounce, home(Node), boom, weapon, tag, kind, long
func fire(pos: Vector3, vel: Vector3, col: Color, o: Dictionary) -> Dictionary:
	var s := {pos = pos, vel = vel, col = col, dmg = 5.0, r = 0.12, life = 3.0, enemy = false, grav = 0.0, bounce = 0, home = null, boom = 0.0, weapon = -1, tag = "", kind = "", long = 1.0, t = 0.0, pulse = 0.0}
	s.merge(o, true); s.m = _take(col)
	if s.has("mdl"): s.nd = G.model(s.mdl); add_child(s.nd); s.m.visible = false
	list.append(s); _place(s); return s

func eshot(pos: Vector3, dir: Vector3, speed: float, col: Color, dmg := 8.0, r := 0.26, o := {}) -> void:
	var p := {dmg = dmg, r = r, enemy = true, life = 6.0}; p.merge(o, true)
	fire(pos, dir.normalized() * speed * Run.foe_shot(), col, p)

func _place(s: Dictionary) -> void:
	var l: float = clampf(s.vel.length() * 0.012 * s.long, 1.0, 9.0) if not s.enemy else 1.0
	var b := Basis()
	if s.has("nd"):
		var f := Vector3(s.vel.x, 0, s.vel.z); s.nd.global_transform = Transform3D((Basis.looking_at(f) if f.length() > 0.5 else Basis()).scaled(Vector3.ONE * s.get("msc", 1.0)), s.pos - Vector3.UP * s.r); return
	if s.has("on"): var w: float = 1.0 + 0.1 * sin(s.t * 7.0); s.m.global_transform = Transform3D(Fx._along(s.on).scaled_local(Vector3(s.r * 1.5 * w, s.r * 0.65 / w, s.r * 1.5 * w)), s.pos); return
	if s.kind == "disc": s.m.global_transform = Transform3D(b.scaled(Vector3(s.r * 1.9, s.r * 0.3, s.r * 1.9)), s.pos); return
	if l > 1.2: b = Fx._along(s.vel.normalized())
	s.m.global_transform = Transform3D(b.scaled_local(Vector3(s.r, s.r * l, s.r)), s.pos)

func kill(i: int) -> void:
	if list[i].has("nd"): list[i].nd.queue_free()
	list[i].m.visible = false; _pool.append(list[i].m); list.remove_at(i)

func clear(only_enemy := false) -> void:
	for i in range(list.size() - 1, -1, -1):
		if list[i].enemy or not only_enemy:
			if only_enemy and i % 2 == 0: Fx.burst(list[i].pos, list[i].col, 3, 5)
			kill(i)
	for w in waves: w.m.queue_free()
	waves.clear()
	if not only_enemy:
		for x in screens: x.m.queue_free()
		screens.clear()

## Expanding floor ring the player has to jump.
func shockwave(pos: Vector3, col: Color, maxr := 26.0, speed := 15.0, dmg := 16.0) -> void:
	var m := MeshInstance3D.new(); var t := TorusMesh.new(); t.inner_radius = 0.92; t.outer_radius = 1.0; t.rings = 64; t.ring_segments = 8
	var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = col * 2.2; mt.albedo_color.a = 1; t.material = mt; m.mesh = t
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); m.global_position = pos + Vector3.UP * 0.35
	waves.append({m = m, r = 0.6, max = maxr, sp = speed, dmg = dmg, pos = pos, hit = false, col = col})

func reflect(pos: Vector3, dir: Vector3, range_ := 5.5) -> int:
	var n := 0
	for s in list:
		if s.enemy and s.pos.distance_to(pos) < range_ and (s.pos - pos).normalized().dot(dir) > 0.25:
			var tgt = G.player.aim_target(60.0, 0.8)
			var d: Vector3 = (tgt.center() - s.pos).normalized() if tgt else dir
			s.enemy = false; s.vel = d * 70.0; s.dmg = maxf(45.0, s.dmg * 6); s.col = Color(1, 0.9, 0.3); s.life = 3.0; s.grav = 0.0; s.home = tgt; s.tag = "RETURN TO SENDER"; s.boom = 2.5
			s.m.set_instance_shader_parameter("col", s.col); n += 1
	return n

func damage(col: Object, dmg: float, pos: Vector3, dir: Vector3, info := {}) -> bool:
	if col == null or not is_instance_valid(col): return false
	var own: Object = col.get_meta("own") if col.has_meta("own") else col
	if own == null or not is_instance_valid(own) or not own.has_method("take_hit"): return false
	info.collider = col
	if G.player and G.player.over_t > 0: dmg *= 1.4
	if info.get("dot", false): info.rc = false; return own.take_hit(dmg, pos, dir, info)
	dmg *= Run.hit_mult(own, info); var ok: bool = own.take_hit(dmg, pos, dir, info)
	if ok: Run.on_hit(own, dmg, pos, info)
	return ok

func blast(pos: Vector3, r: float, dmg: float, col: Color, info := {}, push := 13.0) -> void:
	r *= maxf(0.5, Run.s.boom); Fx.explosion(pos, col, r); Fx.splat(pos, col, r * 0.75); Sfx.at("explode", pos, 4)
	for e in get_tree().get_nodes_in_group("enemy"):
		var c: Vector3 = e.center(); var d: float = e.near(pos)
		if d < r:
			var i := info.duplicate(); i.push = push
			damage(e, dmg * (1.0 - 0.55 * d / r), c, (c - pos).normalized() + Vector3.UP * 0.4, i); if info.get("weapon", -1) == 5 and is_instance_valid(e): e.burn_t = 3.5; e.burn_d = maxf(e.burn_d, 12.0)

func _ric(s: Dictionary, col: Object, p: Vector3) -> void:
	var own = col.get_meta("own") if is_instance_valid(col) and col.has_meta("own") else col; var b = null; var bd := 16.0
	for e in get_tree().get_nodes_in_group("enemy"): var d: float = e.near(p); if e != own and d < bd: bd = d; b = e
	if b: var v: Vector3 = (b.center() - p).normalized(); fire(p + v * 1.6, v * 110, s.col, {dmg = s.dmg * 0.8, r = 0.055, weapon = 0, life = 0.5, long = 1.4, ric = true, home = b, turn = 14.0})
func _cluster(s: Dictionary, pos: Vector3) -> void:
	for i in int(s.get("clus", 0)): var a := randf() * TAU; fire(pos + Vector3.UP * 0.2, Vector3(cos(a) * 7, 9, sin(a) * 7), G.rainbow(randf()), {dmg = s.dmg * 0.45, r = 0.14, weapon = s.weapon, life = 1.3, grav = 24.0, bounce = 1, boom = 2.6})

	match s.get("sub", ""):
		"flak":
			for i in 12 + 4 * int(Run.s.con): G.player.guns.ars._shard(pos + Vector3.UP * 0.2, (Fx._rv() + Vector3.UP * 0.35).normalized() * randf_range(30, 55), 18.0)
		"goo":
			for i in 6: var a := i * TAU / 6 + randf(); fire(pos + Vector3.UP * 0.3, Vector3(cos(a) * 7, 8, sin(a) * 7), s.col, G.player.guns.ars._glob(30.0))

# ---- shots with a mind of their own (see arsenal.gd). Each returns true once it has been handled this step.
func _special(s: Dictionary, i: int, dt: float, sp: PhysicsDirectSpaceState3D) -> bool:
	var es := get_tree().get_nodes_in_group("enemy").filter(func(e): return e.get("state") != "spawn")   # nobody can be hurt while appearing
	match s.kind:
		"goo":
			if not s.has("on"): return false
			for e in es: if e.near(s.pos) < 1.3 + s.r: s.life = 0.0; break
			_place(s); return true
		"pulse":
			if randf() < dt * 30: Fx.burst(s.pos, s.col, 1, 4, 0.1, 0.35, Vector3.ZERO, 0)
		"rocket": Fx._emit(Fx.puffs, s.pos, -s.vel * 0.06 + Fx._rv(), Color(1, 0.5, 0.3) * 0.6, 0.35, 0.35, -1.0, 2.0)
		"nuke":
			var pl = G.player; var to: Vector3 = pl.guns._aim(160.0).position - s.pos; var v: float = minf(34.0, s.vel.length() + dt * 9.0)
			if to.length() > 1.0: s.vel = s.vel.lerp(to.normalized() * v, clampf(dt * 3.2, 0, 1)).normalized() * v
			Fx._emit(Fx.puffs, s.pos - s.vel.normalized() * 0.5, -s.vel * 0.1 + Fx._rv() * 1.5, G.rainbow(s.t) * 0.7, 0.8, 0.6, -1.0, 2.0); Fx.burst(s.pos, s.col, 1, 5, 0.12, 0.3, -s.vel.normalized())
		"disco":
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(s.pos, s.pos + s.vel * dt + s.vel.normalized() * s.r, G.L_WORLD | G.L_ENEMY))   # must reach past the plain hit test below, or that one eats the shell
			if h or s.life < 0.1: _disco(h.position + h.normal if h else s.pos); _drop(s, i); return true
		"zap":
			s.pulse -= dt; var a := s.pos as Vector3; var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + s.vel * dt + s.vel.normalized() * 0.5, G.L_WORLD)); if h: s.vel = Vector3.ZERO
			s.pos += s.vel * dt; s.m.global_transform = Transform3D(Basis().scaled(Vector3.ONE * s.r * randf_range(0.85, 1.2)), s.pos)
			if s.pulse <= 0.0:
				s.pulse = 0.22; var n := 0; es.sort_custom(func(x, y): return x.near(s.pos) < y.near(s.pos))
				for e in es:
					if n >= s.arcs or e.near(s.pos) > 8.5: break
					n += 1; G.player.guns.ars._bolt(s.pos, e.center(), s.col, 0.05); damage(e, s.dmg, e.center(), Vector3.UP, {weapon = 12, tag = "", push = 0.5}); if e.has_method("pull"): e.pull((s.pos - e.center()).normalized() * 1.5)
				if n > 0: Sfx.at("volt_ball", s.pos, -8, 1.6)
			return true
		"toy": _toy(s, i, dt, sp, es); return true
	return false

## Wind-ups run along the floor toward the closest enemy and hop over whatever is in the way.
func _toy(s: Dictionary, i: int, dt: float, sp: PhysicsDirectSpaceState3D, es: Array) -> void:
	var t = null; var bd := 60.0
	for e in es: if e.near(s.pos) < bd: bd = e.near(s.pos); t = e
	if t and bd < 0.9: blast(s.pos, s.boom, s.dmg, s.col, {weapon = s.weapon, tag = "WOUND UP"}); _drop(s, i); return
	if t and s.has("run"):
		var to: Vector3 = t.center() - s.pos; to.y = 0; var hv := Vector3(s.vel.x, 0, s.vel.z).lerp(to.normalized() * 15.0, 1.0 - exp(-dt * 7.0)); s.vel.x = hv.x; s.vel.z = hv.z
	s.vel.y -= 26.0 * dt; var a: Vector3 = s.pos; var b: Vector3 = a + s.vel * dt; var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b + s.vel.normalized() * s.r, G.L_WORLD))
	if h:
		b = h.position + h.normal * (s.r + 0.02); s.run = true; Sfx.at("toy_hop", b, -8)
		if h.normal.y > 0.5: s.vel.y = 11.0 if t and t.center().y > b.y + 1.8 and bd < 9.0 else 5.0
		else: s.vel = s.vel.bounce(h.normal) * 0.5; s.vel.y = 12.0
	s.pos = b; _place(s)

## Glass Wall: a pane that swallows enemy bullets from either side.
var screens := []
func screen(pos: Vector3, n: Vector3, r: float, t: float, col: Color) -> void:
	var m := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = r; cy.bottom_radius = r; cy.height = 0.04; cy.radial_segments = 6
	var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.albedo_color = Color(col, 0.22); cy.material = mt; m.mesh = cy
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); m.global_transform = Transform3D(Fx._along(n), pos); screens.append({m = m, pos = pos, n = n, r = r, t = t, mt = mt, col = col}); Fx.ring(pos, col, r * 1.4, 0.4, n)
func _screened(a: Vector3, b: Vector3) -> bool:
	for x in screens:
		var u: float = (a - x.pos).dot(x.n); var v: float = (b - x.pos).dot(x.n)
		if u * v <= 0.0 and a.lerp(b, u / (u - v) if u != v else 0.0).distance_to(x.pos) < x.r: Fx.ring(a, x.col, 0.9, 0.2, x.n); Sfx.at("shield", a, -8, 1.4); return true
	return false

## Everyone near a mirror ball drops what they are doing and dances. Bosses are too proud, so the light burns them instead.
var balls := 0           # disco balls opened so far
func _disco(pos: Vector3) -> void:
	balls += 1
	var gen: int = G.level.gen; var n := G.model("mirrorball"); add_child(n); n.global_position = pos; var up := sp_up(pos); var life: float = 4.5 + 2.0 * Run.s.gli; var acc := 0.0; var t := 0.0; Sfx.at("disco", pos, 6); G.hud.toast("DISCO", 1.0)
	while life > 0.0:
		await get_tree().physics_frame
		if not is_instance_valid(n): return
		if gen != G.level.gen or G.player == null: n.queue_free(); return
		var dt := get_physics_process_delta_time(); life -= dt; acc += dt; t += dt; n.global_position = pos.lerp(up, minf(1.0, t * 2.5)); n.rotate_y(dt * 4.0); n.scale = Vector3.ONE * minf(1.0, life * 5.0 + 0.05) * 1.3
		if acc < 0.2: continue
		acc = 0.0; if fmod(t, 0.8) < 0.2: Sfx.at("disco", n.global_position, 4)
		for i in 5: var q := n.global_position + (Fx._rv() + Vector3.DOWN * 0.7).normalized() * 11.0; Fx.beam(n.global_position, q, G.rainbow(randf()), 0.06, 0.24)
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.near(pos) > 12.0: continue
			if e.has_method("party"): e.party(0.6)
			else: damage(e, 11, e.center(), Vector3.UP, {weapon = 11, quiet = true})
	Fx.confetti(n.global_position, Color.WHITE, 40, 10, 0.2, true); Sfx.at("crack", n.global_position, 0, 1.5); n.queue_free()
func sp_up(p: Vector3) -> Vector3: var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 4.0, G.L_WORLD)); return h.position + Vector3.DOWN * 0.8 if h else p + Vector3.UP * 3.0

func _drop(s: Dictionary, i: int) -> void:
	if i < list.size() and is_same(list[i], s): kill(i); return
	for k in list.size(): if is_same(list[k], s): kill(k); return

func _physics_process(dt: float) -> void:
	var sp := get_world_3d().direct_space_state
	var pl = G.player
	for i in range(list.size() - 1, -1, -1):
		if i >= list.size(): continue
		if i >= list.size(): continue   # a hit can clear the list (ultimate, second life, new room)
		var s: Dictionary = list[i]
		if s.enemy and G.frozen > 0.0:
			if pl and s.pos.distance_to(pl.center()) < 1.0: Fx.burst(s.pos, s.col, 4, 5); _drop(s, i)
			continue
		s.t += dt; s.life -= dt
		if s.life <= 0.0:
			if s.boom > 0 and not s.enemy: blast(s.pos, s.boom, s.dmg, s.col, {weapon = s.weapon, tag = s.tag}); _cluster(s, s.pos)
			_drop(s, i); continue
		if s.kind == "disc" and _disc(s, i, dt, sp, pl): continue
		if s.kind != "" and pl and _special(s, i, dt, sp): continue
		if s.home != null and is_instance_valid(s.home) and not s.home.is_queued_for_deletion():
			var tp: Vector3 = s.home.center(); var v: float = s.vel.length()
			s.vel = s.vel.lerp((tp - s.pos).normalized() * v, clampf(dt * s.get("turn", 9.0), 0, 1)).normalized() * v
		s.vel.y -= s.grav * dt
		var a: Vector3 = s.pos; var b: Vector3 = a + s.vel * dt
		var q := PhysicsRayQueryParameters3D.create(a, b + s.vel.normalized() * s.r * 0.5, G.L_WORLD if s.enemy else G.L_WORLD | G.L_ENEMY)
		var h := sp.intersect_ray(q)
		if s.enemy and screens and _screened(a, b): _drop(s, i); continue
		if s.enemy and pl and not pl.dead:
			var pc: Vector3 = pl.global_position; pc.y = clampf(b.y, pc.y + 0.3, pc.y + pl.height() - 0.2)
			var cl := Geometry3D.get_closest_point_to_segment(pc, a, b)
			if cl.distance_to(pc) < s.r + 0.38:
				if pl.hurt(s.dmg, a - s.vel): Fx.burst(cl, s.col, 8, 7)
				_drop(s, i); continue
		if h:
			var hitcol: Object = h.collider
			var is_en: bool = not s.enemy and (hitcol.collision_layer & G.L_ENEMY) != 0
			if s.kind == "hole" and not is_en or s.kind == "hole":
				_hole(h.position + h.normal * 1.2, s); _drop(s, i); continue
			if s.bounce > 0 and not is_en:
				s.bounce -= 1; s.dmg *= 1.0 + s.get("bk", 0.0); s.vel = s.vel.bounce(h.normal) * 0.78; s.pos = h.position + h.normal * (s.r + 0.03)
				if not s.enemy: Sfx.at("gum_bounce", s.pos, -4); Fx.dab(h.position, s.col, 0.6); Fx.burst(s.pos, s.col, 5, 5)
				_place(s); continue
			if s.kind == "goo" and not is_en and s.r < 0.4:
				s.on = h.normal; s.pos = h.position + h.normal * s.r * 0.3; s.vel = Vector3.ZERO; s.life = s.hold; Sfx.at("goo_stick", s.pos, -4); Fx.dab(h.position, s.col, 0.6); _place(s); continue
			if s.boom > 0.0 and not s.enemy: blast(h.position, s.boom, s.dmg, s.col, {weapon = s.weapon, tag = s.tag}); _cluster(s, h.position + h.normal * 0.4)
			else:
				if is_en: damage(hitcol, s.dmg, h.position, s.vel.normalized(), {weapon = s.weapon, tag = s.tag, push = 1.2}); if s.weapon == 0 and Run.s.n_ric > 0 and not s.has("ric") and randf() < Run.s.n_ric: _ric(s, hitcol, h.position)
				elif not s.enemy: Fx.dab(h.position, s.col, randf_range(0.22, 0.42))
				Fx.burst(h.position, s.col, 5 if not s.enemy else 4, 7, 0.09, 0.3, h.normal)
			_drop(s, i); continue
		s.pos = b; _place(s)
	for i in range(screens.size() - 1, -1, -1):
		var x: Dictionary = screens[i]; x.t -= dt; x.mt.albedo_color.a = 0.22 * minf(1.0, x.t) + 0.04 * sin(x.t * 9.0)
		if x.t <= 0.0: x.m.queue_free(); screens.remove_at(i)
	for i in range(waves.size() - 1, -1, -1):
		if G.frozen > 0.0: break
		if i >= waves.size(): continue
		var w: Dictionary = waves[i]; w.r += w.sp * dt
		if w.r > w.max: w.m.queue_free(); waves.remove_at(i); continue
		var y: float = 1.0 + 6.0 / maxf(w.r, 1.0)
		w.m.scale = Vector3(w.r, minf(w.r, y) * (1.0 - 0.6 * w.r / w.max) * 1.6, w.r)
		if pl and not pl.dead and not w.hit:
			var dv: Vector3 = pl.global_position - w.pos; var fl := Vector2(dv.x, dv.z).length()
			if absf(fl - w.r) < 0.8 and dv.y < 0.95 and dv.y > -1.5:
				w.hit = true; pl.hurt(w.dmg, w.pos); pl.velocity.y = 9.0

## A Halo disc: cuts through, bounces, then flies home. Returns true once it has been handled this step.
func _disc(s: Dictionary, i: int, dt: float, sp: PhysicsDirectSpaceState3D, pl) -> bool:
	if s.t > 0.75 and pl: s.back = true
	if s.get("back", false) and pl:
		s.vel = s.vel.lerp((pl.center() - s.pos).normalized() * 55.0, 1.0 - exp(-dt * 9.0))
		if s.pos.distance_to(pl.center()) < 1.8: pl.guns.ammo[4] = minf(pl.guns.mag(4), pl.guns.ammo[4] + 1.0); Sfx.play("pickup", -8, 1.5); _drop(s, i); return true
	var seen: Dictionary = s.get_or_add("seen", {}); var a: Vector3 = s.pos; var b: Vector3 = a + s.vel * dt
	for e in get_tree().get_nodes_in_group("enemy"):
		var c := Geometry3D.get_closest_point_to_segment(e.center(), a, b)
		if e.near(c) < 0.75 and s.t - seen.get(e, -9.0) > 0.3: seen[e] = s.t; damage(e, s.dmg, c, s.vel.normalized(), {weapon = 4, push = 3.0, tag = ""}); Fx.burst(c, s.col, 8, 9); Sfx.at("hit", c, 0, 1.5)
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, G.L_WORLD))
	if h and not (s.get("back", false) and s.t > 1.6):
		if s.bounce <= 0: s.back = true
		s.bounce -= 1; s.vel = s.vel.bounce(h.normal); b = h.position + h.normal * 0.1; seen.clear(); Fx.dab(h.position, s.col, 0.5); Fx.burst(h.position, s.col, 5, 7); Sfx.at("gum_bounce", b, -4, 1.6)
	s.pos = b; _place(s); return false if s.life <= 0.0 else true

## A shell that lands exactly on `tg` after `tm` seconds, with a warning ring under it.
func mortar(p: Vector3, tg: Vector3, col: Color, dmg: float, r := 2.6, tm := 1.15) -> void:
	var v := (tg - p) / tm; v.y = (tg.y - p.y) / tm + 0.5 * 22 * tm; Fx.marker(tg, col, r * 0.92, tm); fire(p, v, col, {enemy = true, dmg = 0.0, r = 0.32, life = tm + 0.05, grav = 22.0}); var g: int = G.level.gen
	await get_tree().create_timer(tm, false, true).timeout
	if not is_inside_tree() or g != G.level.gen: return
	Fx.explosion(tg + Vector3.UP * 0.3, col, r * 0.8); Sfx.at("explode", tg, -1, 1.3); if G.player and G.player.global_position.distance_to(tg) < r: G.player.hurt(dmg, tg)

func _hole(pos: Vector3, s: Dictionary) -> void:
	Sfx.at("blackhole", pos, 5)
	var n := Node3D.new(); add_child(n); n.global_position = pos
	var core := MeshInstance3D.new(); var sm := SphereMesh.new(); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.03, 0.0, 0.08); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mt; core.mesh = sm; n.add_child(core)
	for i in 3:
		var t := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.95 + i * 0.35; tm.outer_radius = 1.05 + i * 0.35; var m2 := StandardMaterial3D.new()
		m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m2.albedo_color = G.RAINBOW[i * 2] * 2.0; tm.material = m2; t.mesh = tm; t.rotation = Vector3(randf() * 3, randf() * 3, 0); n.add_child(t)
	var life := 2.1; var acc := 0.0
	while life > 0:
		await get_tree().physics_frame
		if not is_instance_valid(n): return
		var dt := get_physics_process_delta_time(); life -= dt; acc += dt
		n.scale = Vector3.ONE * (0.5 + 0.9 * minf(1.0, (2.1 - life) * 3)) * (1.0 + 0.08 * sin(life * 40)) * minf(1.0, life * 6 + 0.2)
		n.rotate_y(dt * 9)
		for c in range(1, 4): n.get_child(c).rotate_object_local(Vector3.RIGHT, dt * (4 + c * 2))
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.has_method("pull"):
				var dv: Vector3 = pos - e.center()
				if dv.length() < 9.0: e.pull(dv.normalized() * (1.0 + 10.0 / maxf(dv.length(), 1.0)) * 60.0 * dt)
		if acc > 0.05:
			acc = 0.0
			for k in 4:
				var o := Fx._rv() * randf_range(4, 9); Fx._emit(Fx.sparks, pos + o, -o * 3.2 + o.cross(Vector3.UP) * 1.2, G.rainbow(randf()) * 2.0, 0.13, 0.32, 0, 0)
			for e in get_tree().get_nodes_in_group("enemy"):
				if e.near(pos) < 3.4: damage(e, 3, e.center(), Vector3.UP, {weapon = 3, quiet = true})
	n.queue_free()
	for i in 5: Fx.ring(pos, G.RAINBOW[i], 6 + i * 2.5, 0.4 + i * 0.12, Fx._rv())
	Fx.confetti(pos, Color.WHITE, 60, 18, 0.22, true); Sfx.at("explode_big", pos, 5); G.hitstop(50)
	blast(pos, 6.5, 80, s.col, {weapon = 3, tag = "SPAGHETTIFIED"}, 22)
