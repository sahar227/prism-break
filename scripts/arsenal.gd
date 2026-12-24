extends Node3D
## Guns 6 to 14, which belong to no hero, plus the helpers that follow the player around (satellites, sidekick).
## weapons.gd owns ammo, reloading and the viewmodel; this only decides what a trigger pull does.

const PULSAR := 6
const CONFETTI := 7
const GLOOP := 8
const BEELINE := 9
const GHOST := 10
const GLITTER := 11
const LIVEWIRE := 12
const CHOIR := 13
const TOYBOX := 14
var g                    # weapons.gd
var player
var loaded := 0          # rockets waiting in the Choir
var _lt := 0.0
var tags := []           # Beeline targets: {e, t}
var _tp := 0.0
var drones := []         # {n, t, cd, a}
var _sat := []
var _struck := {}
var _st := 0.0

func tick(i: int, f: bool, a: bool, rate: float, dt: float) -> void:
	var go: bool = f and g.cd <= 0.0; var alt: bool = a and g.altcd <= 0.0
	match i:
		PULSAR:
			if go and g._spend(1): _beam()
			if alt and g._spend(2): _orb()
		CONFETTI:
			if go and g._spend(1): _flak()
			if alt and g._spend(2): _shell()
		GLOOP:
			if go and g._spend(1): _goo()
			if alt and g._spend(8): _big_goo()
		BEELINE:
			if go and g._spend(1): _bee()
			if alt: _tag()
		GHOST:
			if go and g._spend(1): _ghost()
			if alt and g._spend(4): _glass()
		GLITTER:
			if go and g._spend(1): _glitter()
			if alt and g._spend(4): _disco()
		LIVEWIRE:
			if go and g._spend(1): _zap()
			if alt and g._spend(20): _ball()
		CHOIR:
			_choir(f, rate, dt)
			if alt and loaded == 0 and g._spend(5): _finale()
		TOYBOX:
			if go and g._spend(1): _toys()
			if alt: _sidekick()
	Sfx.loop("volt", i == LIVEWIRE and f and g.rel <= 0.0 and g.ammo[i] >= 1.0, -12)

## Called when the gun is put away.
func away() -> void:
	g.ammo[CHOIR] = minf(g.mag(CHOIR), g.ammo[CHOIR] + loaded); loaded = 0; Sfx.loop("volt", false)

func _shot(i: int, snd: String, rec: float, r := 0.18, db := 0.0, pitch := 1.0) -> Color:
	var c: Color = g.DATA[i].col; g.cd = g.DATA[i].cd; Sfx.play(snd, db, pitch); g._fx(c, rec, r); G.fired += 1; return c
func _alt(i: int, snd: String, rec: float, db := 0.0, pitch := 1.0) -> Color:
	var c: Color = g.DATA[i].col; g._cool(); g.cd = 0.4; Sfx.play(snd, db, pitch); g._fx(c, rec, 0.45); return c
## From the muzzle to whatever is under the crosshair.
func _dir() -> Vector3:
	var p: Vector3 = g._aim().position; return player.look() if p.distance_to(player.eye()) < 2.0 else (p - g.muzzle()).normalized()
func _enemies() -> Array: return get_tree().get_nodes_in_group("enemy")
func _ray(a: Vector3, b: Vector3, mask: int, ex: Array[RID] = []) -> Dictionary: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, ex))
func _own(c: Object) -> Object: return c.get_meta("own") if c.has_meta("own") else c

# --- PULSAR: a precise beam and a slow orb. Shoot the orb with the beam and it implodes.
func _beam() -> void:
	var c := _shot(PULSAR, "pulse", 0.7); var o: Vector3 = player.eye(); var d: Vector3 = player.look(); var h := _ray(o, o + d * 140, G.L_WORLD | G.L_ENEMY); var e: Vector3 = h.position if h else o + d * 140; g._spin += 60
	for s in G.shots.list.duplicate():
		if s.kind != "pulse": continue
		var q := Geometry3D.get_closest_point_to_segment(s.pos, o, e)
		if q.distance_to(s.pos) < 1.0: Fx.beam(g.muzzle(), s.pos, c, 0.09, 0.3); _implode(s); return
	Fx.beam(g.muzzle(), e, c, 0.07, 0.22); Fx.beam(g.muzzle(), e, Color.WHITE, 0.025, 0.12)
	if h:
		Fx.burst(e, c, 8, 9, 0.1, 0.3, h.normal)
		if h.collider.collision_layer & G.L_ENEMY: G.shots.damage(h.collider, 64, e, d, {weapon = PULSAR, push = 7.0})
		else: Fx.dab(e, c, 0.5)
func _orb() -> void:
	var c := _alt(PULSAR, "pulse_orb", 0.8); g.cd = 0.25
	G.shots.fire(g.muzzle(), _dir() * 15, c, {dmg = 55.0, r = 0.42, weapon = PULSAR, life = 4.0, boom = 3.2, kind = "pulse"})
func _implode(s: Dictionary) -> void:
	var k: float = 1.0 + 0.35 * Run.s.pul; var p: Vector3 = s.pos; G.shots._drop(s, 0); Sfx.at("pulse_boom", p, 6); G.hitstop(45); G.hud.ripple(); G.add_style("IMPLOSION", 15)
	for i in 4: Fx.ring(p, G.RAINBOW[(i + 4) % 7], (5 + i * 1.6) * k, 0.4 + i * 0.1, Fx._rv())
	if Run.s.pul > 0: for e in _enemies(): if e.near(p) < 13 * k: e.pull((p - e.center()).normalized() * 14)
	G.shots.blast(p, 7.0 * k, 185 * k, s.col, {weapon = PULSAR, tag = "IMPLODED"}, 6)

# --- CONFETTI CANNON: hot shards that bounce around corners, or a shell full of them
func _flak() -> void:
	var c := _shot(CONFETTI, "flak", 1.1, 0.4); Fx.shake(0.18); var d := _dir(); var b: Basis = player.cam.global_basis; var n := 9 + 4 * int(Run.s.con)
	for i in n:
		var a := i * 2.4; var r := 0.012 + 0.085 * sqrt(float(i) / n); _shard(g.muzzle(), (d + b.x * cos(a) * r + b.y * sin(a) * r).normalized() * randf_range(68, 82), 16.0)
	Fx.confetti(g.muzzle(), c, 5, 6, 0.06, true, d)
func _shard(p: Vector3, v: Vector3, dmg: float) -> void:
	G.shots.fire(p, v, G.RAINBOW[randi() % 7], {dmg = dmg, r = 0.075, weapon = CONFETTI, life = 1.1, grav = 9.0, bounce = 2 + int(Run.s.con), long = 1.6})
func _shell() -> void:
	var c := _alt(CONFETTI, "gum", 1.2, 2, 0.6)
	G.shots.fire(g.muzzle(), (_dir() + Vector3.UP * 0.07).normalized() * 40, c, {dmg = 80.0, r = 0.26, weapon = CONFETTI, life = 2.5, grav = 16.0, boom = 4.0, sub = "flak"})

# --- GLOOP: globs that stick where they land and wait
func _goo() -> void:
	var c := _shot(GLOOP, "goo", 0.4); G.shots.fire(g.muzzle(), (_dir() + Vector3.UP * 0.05).normalized() * 38 + player.velocity * 0.2, c, _glob(42.0))
func _glob(d: float) -> Dictionary: return {dmg = d * (1.0 + 0.3 * Run.s.glo), r = 0.19, weapon = GLOOP, life = 4.0, grav = 22.0, boom = 2.5, kind = "goo", hold = 7.0 + 3.0 * Run.s.glo}
func _big_goo() -> void:
	var c := _alt(GLOOP, "goo", 1.3, 3, 0.55); var o := _glob(125.0); o.merge({r = 0.5, boom = 5.0, sub = "goo"}, true)
	G.shots.fire(g.muzzle(), (_dir() + Vector3.UP * 0.08).normalized() * 30, c, o)

# --- BEELINE: mark someone, and every dart finds its way there
func _bee() -> void:
	var c := _shot(BEELINE, "bee", 0.16, 0.1, -7); tags = tags.filter(func(x): return is_instance_valid(x.e) and x.e.alive); var t = tags.pick_random().e if tags else null
	var d := (_dir() + Fx._rv() * (0.012 if t == null else 0.09)).normalized()
	G.shots.fire(g.muzzle(), d * (120 if t == null else 72), c, {dmg = 15.0, r = 0.06, weapon = BEELINE, life = 2.2, long = 1.6, home = t, turn = 22.0})
func _tag() -> void:
	var e = player.aim_target(90, 0.94)
	if e == null: Sfx.play("empty", -8); g.altcd = 0.3; g.alt_max = 5.0; return
	var c := _alt(BEELINE, "tag", 0.3); g.cd = 0.05; tags = [{e = e, t = 9.0}]
	var o := _enemies().filter(func(x): return x != e and x.near(e.center()) < 14); o.sort_custom(func(x, y): return x.near(e.center()) < y.near(e.center()))
	for x in o.slice(0, int(Run.s.bee)): tags.append({e = x, t = 9.0})
	for x in tags: Fx.beam(g.muzzle(), x.e.center(), c, 0.04, 0.3); Fx.ring(x.e.center(), c, 3, 0.4, -player.look())

# --- GHOSTLIGHT: walls do not matter
func _ghost() -> void:
	var c := _shot(GHOST, "ghost", 0.35, 0.14, -3); g._spin += 40; var o: Vector3 = player.eye(); var d: Vector3 = player.look(); var ex: Array[RID] = []; var done := []; var w := _ray(o, o + d * 100, G.L_WORLD); var wall: float = o.distance_to(w.position) if w else 999.0
	for i in 12:
		var h := _ray(o, o + d * 100, G.L_ENEMY, ex); if not h: break
		ex.append(h.rid); var own := _own(h.collider); if own in done: continue
		done.append(own); var thru: bool = o.distance_to(h.position) > wall + 0.3
		G.shots.damage(h.collider, 29.0 * (1.0 + 0.3 * Run.s.gho) * (1.6 if thru else 1.0), h.position, d, {weapon = GHOST, push = 1.5, tag = "THROUGH THE WALL" if thru else ""}); Fx.burst(h.position, c, 5, 7)
	Fx.beam(g.muzzle(), o + d * 100, c, 0.045, 0.16)
	if w: Fx.burst(w.position, c, 4, 6, 0.09, 0.25, w.normal); Fx.dab(w.position, c, 0.35)
func _glass() -> void:
	_alt(GHOST, "glass", 0.4); var f: Vector3 = -Basis(Vector3.UP, player.yaw).z
	G.shots.screen(player.center() + f * 2.4 + Vector3.UP * 0.3, f, 2.6, 6.0 + 4.0 * Run.s.gho, g.DATA[GHOST].col)

# --- GLITTERBALL: light that bounces off walls and leans toward the next target
func _glitter() -> void:
	var c := _shot(GLITTER, "glitter", 0.5); g._hue += 0.11; g._spin += 120; var a: Vector3 = player.eye(); var d: Vector3 = player.look(); var from: Vector3 = g.muzzle(); var ex: Array[RID] = []; var done := []; var dmg := 48.0; var left := 4 + 2 * int(Run.s.gli)
	for i in 24:
		var h := _ray(a, a + d * 90, G.L_WORLD | G.L_ENEMY, ex); var e: Vector3 = h.position if h else a + d * 90; var own = null
		if h and h.collider.collision_layer & G.L_ENEMY:
			own = _own(h.collider); ex.append(h.rid); if own in done: continue
		Fx.beam(from, e, G.rainbow(g._hue + i * 0.13), 0.06, 0.25)
		if not h: return
		Fx.burst(e, c, 5, 7, 0.09, 0.3, h.normal)
		if own: done.append(own); G.shots.damage(h.collider, dmg, e, d, {weapon = GLITTER, push = 3.0, tag = "TRICK SHOT" if left < 4 else ""})
		else: Fx.dab(e, G.rainbow(g._hue + i * 0.13), 0.5)
		left -= 1; if left < 0: return
		dmg *= 1.25; from = e; var r: Vector3 = d if own else d.bounce(h.normal); a = e + (h.normal * 0.05 if not own else Vector3.ZERO); var t = null; var bd := 26.0
		for x in _enemies():
			var v: Vector3 = x.center() - a; var l := v.length()
			if x in done or l > bd or l < 0.1 or (own == null and v.dot(h.normal) <= 0.0): continue
			if not _ray(a, x.center(), G.L_WORLD): bd = l; t = x
		if t: d = (t.center() - a).normalized()
		elif own: return
		else: d = r
func _disco() -> void:
	var c := _alt(GLITTER, "gum", 1.0, 2, 0.8)
	G.shots.fire(g.muzzle(), (_dir() + Vector3.UP * 0.12).normalized() * 26, c, {dmg = 0.0, r = 0.36, weapon = GLITTER, life = 1.3, grav = 14.0, kind = "disco", mdl = "mirrorball", msc = 0.8})

# --- LIVEWIRE: grabs the nearest target near the crosshair and arcs onward
func _reach() -> float: return 18.0 * (1.0 + 0.25 * Run.s.liv)
func _zap() -> void:
	g.cd = g.DATA[LIVEWIRE].cd; G.fired += 1; g._rec = minf(0.4, g._rec + 0.1); g._spin += 10; var c: Color = g.DATA[LIVEWIRE].col; var m: Vector3 = g.muzzle(); var e = player.aim_target(_reach() + 2.0, 0.9)
	if e == null:
		var o: Vector3 = player.eye() + player.look() * 7 + Fx._rv() * 1.2; _bolt(m, o, c, 0.03); return
	var p: Vector3 = e.center(); var done := [e]; _bolt(m, p, c, 0.06); Fx.burst(p, c, 2, 7, 0.09, 0.2); G.shots.damage(e, 12.0, p, player.look(), {weapon = LIVEWIRE, push = 0.4})
	for i in 2 + 2 * int(Run.s.liv):
		var b = null; var bd := 9.0
		for x in _enemies(): if not x in done and x.near(p) < bd: bd = x.near(p); b = x
		if b == null: return
		_bolt(p, b.center(), c, 0.035); p = b.center(); done.append(b); G.shots.damage(b, 7.0, p, Vector3.UP, {weapon = LIVEWIRE, quiet = true})
func _bolt(a: Vector3, b: Vector3, c: Color, w: float) -> void:
	var k := a.distance_to(b) * 0.05; var q := a
	for i in [0.33, 0.67, 1.0]: var n := a.lerp(b, i) + (Fx._rv() * k if i < 1.0 else Vector3.ZERO); Fx.beam(q, n, c, w, 0.09); q = n
func _ball() -> void:
	var c := _alt(LIVEWIRE, "volt_ball", 1.0)
	G.shots.fire(g.muzzle(), _dir() * 8.5, c, {dmg = 17.0, r = 0.5, weapon = LIVEWIRE, life = 5.0, kind = "zap", arcs = 3 + int(Run.s.liv)})

# --- ROCKET CHOIR: hold to load, let go to fire the lot
func most() -> int: return 5 + 2 * int(Run.s.enc)
func _choir(f: bool, rate: float, dt: float) -> void:
	_lt -= dt * rate * (1.0 + 0.3 * Run.s.enc)
	if f and g.cd <= 0.0 and loaded < most() and _lt <= 0.0 and (g.ammo[CHOIR] >= 1.0 or loaded == 0) and g._spend(1): loaded += 1; _lt = 0.24; g._spin += 90; Sfx.play("reload_in", -4, 0.9 + loaded * 0.12); g._rec = 0.25
	if loaded > 0 and (not f or loaded >= most() and _lt <= 0.0): _launch()
func _launch() -> void:
	var n := loaded; loaded = 0; var c := _shot(CHOIR, "rocket", 0.5 + 0.18 * n, 0.4); Fx.shake(0.1 + 0.06 * n); g.cd = 0.35; var b: Basis = player.cam.global_basis; var t = player.aim_target(70, 0.985); var d := _dir()
	for i in n:
		var a := i * TAU / n; var o := (b.x * cos(a) + b.y * sin(a)) * (0.0 if n == 1 else 1.0)
		G.shots.fire(g.muzzle() + o * 0.14, (d + o * 0.035).normalized() * 46, c, {dmg = 76.0, r = 0.13, weapon = CHOIR, life = 3.5, long = 2.2, boom = 3.5, home = t, turn = 2.6, kind = "rocket", tag = "FULL CHORUS" if n >= 5 else ""})
func _finale() -> void:
	var c := _alt(CHOIR, "nuke", 1.4, 2); Fx.shake(0.4); player.velocity -= player.look() * 6; G.hud.toast("It follows your aim", 1.6)
	G.shots.fire(g.muzzle(), player.look() * 17, c, {dmg = 330.0, r = 0.34, weapon = CHOIR, life = 6.0, long = 5.0, boom = 11.0, kind = "nuke", tag = "GRAND FINALE"})

# --- TOYBOX: wind-up bombs that chase, and a friend that shoots
func _toys() -> void:
	var c := _shot(TOYBOX, "toy", 0.6); var n := 1 + int(Run.s.toy); var r: Vector3 = player.cam.global_basis.x
	for i in n: G.shots.fire(g.muzzle(), (_dir() + Vector3.UP * 0.16 + r * 0.14 * (i - (n - 1) * 0.5)).normalized() * 22, c, {dmg = 100.0, r = 0.25, weapon = TOYBOX, life = 7.0, boom = 3.4, kind = "toy", mdl = "windup", msc = 1.1})
func _sidekick() -> void: _alt(TOYBOX, "weapon_get", 0.3, -4, 1.4); drone(11.0); G.hud.toast("Sidekick on duty", 1.6)
func drone(t: float) -> void:
	var n: Node3D = G.model("sidekick"); add_child(n); n.top_level = true; n.scale = Vector3.ONE * 1.3; n.global_position = player.center() + Vector3.UP; drones.append({n = n, t = t, cd = 0.4, a = drones.size() * 2.1})
	for x in G.meshes(n): x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fx.ring(n.global_position, Color(0.4, 1, 0.75), 2.2, 0.4)

# ------------------------------------------------------------------ everything that follows the player
func _physics_process(dt: float) -> void:
	if player == null or player.dead: return
	_tp -= dt
	for x in tags: x.t -= dt
	tags = tags.filter(func(x): return is_instance_valid(x.e) and x.e.alive and x.t > 0.0)
	if _tp <= 0.0 and tags: _tp = 0.45; for x in tags: Fx.ring(x.e.center(), g.DATA[BEELINE].col, x.e.radius() + 1.0, 0.4, -player.look())
	_drones(dt); _satellites(dt)

func _drones(dt: float) -> void:
	if Run.s.helper > 0 and not drones.any(func(x): return x.t > 900.0): drone(9999.0)
	for i in range(drones.size() - 1, -1, -1):
		var x: Dictionary = drones[i]; x.t -= dt; x.cd -= dt; x.a += dt * 0.7
		if x.t <= 0.0: Fx.explosion(x.n.global_position, Color(0.4, 1, 0.75), 1.4); x.n.queue_free(); drones.remove_at(i); continue
		var want: Vector3 = player.center() + Basis(Vector3.UP, player.yaw) * Vector3(2.7 if i % 2 == 0 else -2.7, 1.0 + sin(x.a * 3.0) * 0.15 + 0.4 * (i / 2), -3.0); var p: Vector3 = x.n.global_position
		p = want if p.distance_to(want) > 25 else p.lerp(want, 1.0 - exp(-dt * 7.0)); var t = null; var bd := 45.0
		for e in _enemies(): if e.near(p) < bd: bd = e.near(p); t = e
		var fw: Vector3 = player.look(); if t: fw = (t.center() - p).normalized()
		if absf(fw.y) < 0.98: x.n.global_transform = Transform3D(Basis.looking_at(fw).scaled(Vector3.ONE * 1.3), p)
		if t and x.cd <= 0.0:
			x.cd = 0.3
			if not _ray(p, t.center(), G.L_WORLD): Sfx.at("drone", p, -8); G.shots.fire(p + fw * 0.4, fw * 95, Color(0.4, 1, 0.75), {dmg = 13.0, r = 0.06, weapon = TOYBOX if x.t < 900.0 else -1, life = 0.8, long = 1.4})

func _satellites(dt: float) -> void:
	var n: int = 2 * int(Run.s.orbit) + (2 if Run.has("solar") else 0); _st += dt
	while _sat.size() < n: var m := MeshInstance3D.new(); m.mesh = G.shots._mesh; m.top_level = true; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); m.set_instance_shader_parameter("col", G.RAINBOW[_sat.size() % 7]); _sat.append(m)
	while _sat.size() > n: _sat.pop_back().queue_free()
	if n == 0: return
	var d := 24.0 * (2.0 if Run.has("solar") else 1.0)
	for i in n:
		var a := _st * 3.2 + i * TAU / n; var p: Vector3 = player.center() + Vector3(sin(a) * 3.6, sin(a * 2.0 + _st) * 0.5, cos(a) * 3.6); _sat[i].global_transform = Transform3D(Basis().scaled(Vector3.ONE * 0.26), p)
		for e in _enemies():
			if e.near(p) < 0.8 and _st - _struck.get(e, -9.0) > 0.4: _struck[e] = _st; G.shots.damage(e, d, e.center(), (e.center() - player.center()).normalized(), {push = 5.0, tag = ""}); Fx.burst(p, G.RAINBOW[i % 7], 6, 8)
	if _struck.size() > 60: _struck.clear()
