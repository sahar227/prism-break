extends Node3D
## Six guns. A hero starts with one and rarely sees another. Right click is strong but slow to recharge.

const DATA := [
	{name = "PIXIE", model = "gun_pixie", max = 48.0, rel = 1.15, cd = 0.072, col = Color(0.15, 0.95, 1), alt = "SWARM", pos = Vector3(0.24, -0.23, -0.42), muz = Vector3(0, 0.03, -0.5)},
	{name = "BOOMBOX", model = "gun_boom", max = 6.0, rel = 1.35, cd = 0.7, col = Color(1, 0.62, 0.1), alt = "BASS DROP", pos = Vector3(0.25, -0.26, -0.42), muz = Vector3(0, 0.05, -0.42)},
	{name = "PRISM LANCE", model = "gun_lance", max = 5.0, rel = 1.3, cd = 0.55, col = Color(1, 0.3, 0.9), alt = "ZOOM", pos = Vector3(0.23, -0.23, -0.38), muz = Vector3(0, 0.04, -0.62)},
	{name = "GUMBALL", model = "gun_gum", max = 8.0, rel = 1.4, cd = 0.36, col = Color(0.55, 1, 0.25), alt = "BLACK HOLE", pos = Vector3(0.25, -0.26, -0.42), muz = Vector3(0, 0.07, -0.44)},
	{name = "HALO", model = "gun_halo", max = 6.0, rel = 1.3, cd = 0.42, col = Color(0.4, 0.7, 1), alt = "ORBIT", pos = Vector3(0.31, -0.33, -0.56), muz = Vector3(0, 0.09, -0.40)},
	{name = "SUNSPRAY", model = "gun_sun", max = 70.0, rel = 1.5, cd = 0.065, col = Color(1, 0.72, 0.15), alt = "SOLAR FLARE", pos = Vector3(0.24, -0.23, -0.40), muz = Vector3(0, 0.045, -0.46)}]
const ALT := [6.0, 6.0, 1.0, 11.0, 10.0, 7.0]      # seconds between right clicks
var player
var owned := [false, false, false, false, false, false]
var cur := 0
var ammo := [48.0, 6.0, 5.0, 8.0, 6.0, 70.0]
var rel := 0.0           # seconds of reload left, 0 = not reloading
var rel_max := 1.0
var _relin := false
var models := []
var cd := 0.0
var altcd := 0.0
var charge := 0.0
var zoomk := 0.0
var kickv := 0.0
var _rec := 0.0
var _sway := Vector2.ZERO
var _swap := 0.0
var _kick := 0.0
var _spin := 0.0
var _hue := 0.0
var _ly := 0.0
var _lp := 0.0
var _chg: MeshInstance3D
var bot_fire := false
var bot_alt := false
var arms := []

## Turn off the viewmodel depth/fov tricks on a copy that lives in the world.
static func world_copy(m: Node3D) -> Node3D:
	for x in G.meshes(m): for s in x.mesh.get_surface_count():
		var mt: Material = x.mesh.surface_get_material(s).duplicate(); G.in_hand(mt, false); x.set_surface_override_material(s, mt)
	return m
func _view(mt: Material) -> void: G.in_hand(mt, true)
func _arm(m: Node3D) -> void:
	var a := G.model("arm"); m.add_child(a); a.position = Vector3(0, -0.055, 0.03); arms.append(a)
	for x in G.meshes(a):
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in x.mesh.get_surface_count():
			var mt: Material = x.mesh.surface_get_material(i).duplicate(); var n: String = x.mesh.surface_get_material(i).resource_name
			if n == "armor": G.tint(mt, Run.hero.col)
			elif n == "trim": G.tint(mt, Run.hero.trim)
			elif n.begins_with("glow"): G.tint(mt, Run.hero.col.lightened(0.4), Run.hero.col.lightened(0.4))
			_view(mt); x.set_surface_override_material(i, mt)

func _ready() -> void:
	for d in DATA:
		var m := G.model(d.model); m.visible = false; add_child(m); m.position = d.pos; models.append(m)
		for x in G.meshes(m):
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in x.mesh.get_surface_count():
				var mt: Material = x.mesh.surface_get_material(i)
				if mt: _view(mt)
	cur = Run.hero.gun; owned[cur] = true; for i in 6: ammo[i] = mag(i)
	models[cur].visible = true
	for m in models: _arm(m)
	_chg = MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.05; s.height = 0.1; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(2.5, 1.0, 2.4)
	mt.set("use_z_clip_scale", true); mt.set("z_clip_scale", 0.35); mt.set("use_fov_override", true); mt.set("fov_override", 68.0); s.material = mt
	_chg.mesh = s; models[2].add_child(_chg); _chg.position = Vector3(0, 0.036, -0.6); _chg.visible = false

func give(i: int) -> void:
	owned[i] = true; ammo[i] = mag(i); select(i)
func select(i: int) -> void:
	if i == cur or not owned[i]: return
	rel = 0.0; models[cur].visible = false; cur = i; models[i].visible = true; _swap = 1.0; charge = 0; cd = maxf(cd, 0.12); Sfx.play("switch", -4); Sfx.loop("lance_charge", false)
func refill(k: float) -> void:
	for i in 6: ammo[i] = minf(mag(i), ammo[i] + mag(i) * k)
	if ammo[cur] >= mag(cur): rel = 0.0
func mag(i: int) -> float: return maxf(1.0, roundf(DATA[i].max * Run.s.ammo))
## Put part of a magazine back without a reload.
func load_part(k: float) -> void: ammo[cur] = minf(mag(cur), ammo[cur] + maxf(1.0, mag(cur) * k)); if ammo[cur] >= mag(cur): rel = 0.0
var alt_max := 1.0
func _cool() -> void: alt_max = ALT[cur]; altcd = alt_max
func reload() -> void:
	if rel > 0.0 or ammo[cur] >= mag(cur) or player.over_t > 0.0: return
	rel_max = DATA[cur].rel / Run.s.reload; rel = rel_max; _relin = false; charge = 0.0; Sfx.play("reload_out", 0)
	Fx.confetti(muzzle() - player.look() * 0.25 + Vector3.DOWN * 0.1, DATA[cur].col, 5, 3, 0.05)
func kick_anim() -> void: _kick = 1.0

func muzzle() -> Vector3: return player.cam.global_transform * (DATA[cur].pos * 0.8 + DATA[cur].muz + Vector3(0, 0, -0.1))
func _spend(n: float) -> bool:
	if player.over_t > 0.0: return true
	if ammo[cur] < n: Sfx.play("empty", -6); cd = 0.2; reload(); return false
	ammo[cur] -= n; return true

func _aim(rng := 300.0) -> Dictionary:
	var o: Vector3 = player.eye(); var l: Vector3 = player.look()
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + l * rng, G.L_WORLD | G.L_ENEMY))
	return h if h else {position = o + l * rng}

func _physics_process(dt: float) -> void:
	if player.dead: Sfx.loop("lance_charge", false); Sfx.loop("sun", false); return
	var rate: float = (1.6 if player.over_t > 0 else 1.0) * Run.s.rate; 
	cd -= dt * rate; altcd -= dt * Run.s.alt; _orbit(dt)
	if rel > 0.0:
		rel -= dt
		if not _relin and rel < rel_max * 0.32: _relin = true; Sfx.play("reload_in", 1)
		if rel <= 0.0: rel = 0.0; ammo[cur] = mag(cur); cd = minf(cd, 0.0)
	elif player._in("reload") or (ammo[cur] < 1.0 and cd <= 0.0): reload()
	for i in 6:
		if player._in("w%d" % (i + 1)): select(i)
	if player._in("next"): _cycle(1)
	if player._in("prev"): _cycle(-1)
	var f: bool = bot_fire if G.bot else player._in("fire", false)
	var a: bool = bot_alt if G.bot else player._in("alt", false)
	if rel > 0.0: f = false; a = a and cur == 2   # zoom still works while reloading
	zoomk = move_toward(zoomk, 1.0 if cur == 2 and a else 0.0, dt * 7)
	match cur:
		0:
			if f and cd <= 0.0 and _spend(1): _pixie()
			if a and altcd <= 0.0 and _spend(16): _swarm()
		1:
			if f and cd <= 0.0 and _spend(1): _boom()
			if a and altcd <= 0.0 and _spend(2): _bass()
		2:
			if f and cd <= 0.0 and (ammo[2] >= 1.0 or player.over_t > 0):
				charge = minf(1.0, charge + dt * rate * (1.0 + 0.35 * Run.s.lan) / 0.5); Sfx.loop("lance_charge", true, -10, 0.6 + charge * 1.2)
				if charge >= 1.0 and G.bot: _lance(1.0)
			elif charge > 0.0: _lance(charge)
			elif f and cd <= 0.0: _spend(1)
		3:
			if f and cd <= 0.0 and _spend(1): _gum()
			if a and altcd <= 0.0 and _spend(6): _hole()
		4:
			if f and cd <= 0.0 and _spend(1): _disc()
			if a and altcd <= 0.0 and _spend(3): _cool(); orbit_t = 5.0; Sfx.play("halo", 2, 0.7); _fx(DATA[4].col, 1.0, 0.4)
		5:
			if f and cd <= 0.0 and _spend(1): _spray()
			if a and altcd <= 0.0 and _spend(25): _flare()
	Sfx.loop("sun", cur == 5 and f and rel <= 0.0, -8)
	if cur != 2 or charge <= 0.0: Sfx.loop("lance_charge", false)

func _cycle(d: int) -> void:
	var i := cur
	for k in 6:
		i = posmod(i + d, 6)
		if owned[i]: select(i); return

func _fx(c: Color, rec: float, r := 0.16) -> void:
	_rec = minf(1.4, _rec + rec); kickv += rec * 0.018; Fx.flash(muzzle(), c, r, 0.07, false); Fx.glow(muzzle(), c, 7, 3.0, 0.08)

func _pixie() -> void:
	cd = DATA[0].cd; _hue += 0.043; var c := G.rainbow(_hue); var m := muzzle(); var p: Vector3 = _aim().position
	var d := (p - m).normalized(); if (p - player.eye()).length() < 1.5: d = player.look()
	d = (d + Fx._rv() * 0.008).normalized()
	G.fired += 1
	for i in 1 + int(Run.s.pix): var dd: Vector3 = d if i == 0 else (d + player.cam.global_basis.x * 0.03 * (1 if i == 1 else -1)).normalized(); G.shots.fire(m, dd * 150, c if i == 0 else G.rainbow(_hue + 0.3 * i), {dmg = 13.0 if i == 0 else 8.0, r = 0.055, weapon = 0, life = 1.6, long = 1.4})
	Sfx.play("pixie", -9, 1.0 + 0.06 * sin(_hue * 20)); _fx(c, 0.16, 0.1); _spin += 6

func _swarm() -> void:
	_cool(); cd = 0.35; Sfx.play("pixie_alt", -2); _fx(Color(1, 0.4, 0.9), 0.9, 0.25)
	var ts := []
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: Vector3 = e.center() - player.eye()
		if d.length() < 60 and d.normalized().dot(player.look()) > 0.5: ts.append(e)
	ts.sort_custom(func(x, y): return x.center().distance_squared_to(player.eye()) < y.center().distance_squared_to(player.eye()))
	for i in 6:
		var b: Basis = player.cam.global_basis; var d = (player.look() + b.x * randf_range(-0.7, 0.7) + b.y * randf_range(0.0, 0.7)).normalized()
		G.shots.fire(muzzle(), d * randf_range(32, 44), G.RAINBOW[i % 7], {dmg = 18.0, r = 0.1, weapon = 0, life = 2.4, home = ts[i % ts.size()] if ts else null, turn = 7.0, long = 2.5, boom = 1.6})

func _ray(o: Vector3, d: Vector3, rng: float, dmg: float, w: int, push: float) -> Dictionary:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * rng, G.L_WORLD | G.L_ENEMY))
	if h and h.collider.collision_layer & G.L_ENEMY: G.shots.damage(h.collider, dmg, h.position, d, {weapon = w, push = push})
	return h

func _boom() -> void:
	cd = DATA[1].cd; Sfx.play("boom", 1); _fx(DATA[1].col, 1.1, 0.4); Fx.shake(0.22); G.fired += 1
	var o: Vector3 = player.eye(); var b: Basis = player.cam.global_basis
	var np := 11 + 5 * int(Run.s.box)
	for i in np:
		var a := i * 2.4; var r := 0.018 + 0.07 * sqrt(float(i) / np); var d = (player.look() + b.x * cos(a) * r + b.y * sin(a) * r).normalized()
		var c: Color = G.RAINBOW[i % 7]; var h := _ray(o, d, 60, 14.5, 1, 1.6); var e: Vector3 = h.position if h else o + d * 60
		if h and o.distance_to(e) > 14: pass
		Fx.beam(muzzle(), e, c, 0.035, 0.12)
		if h: Fx.burst(e, c, 3, 6, 0.09, 0.25, h.normal)
		if h and not (h.collider.collision_layer & G.L_ENEMY): Fx.dab(e, c, randf_range(0.25, 0.5))
	Fx.ring(muzzle() + player.look() * 0.8, DATA[1].col, 1.2, 0.2, player.look())
	if Run.s.b_feed > 0:
		_nb += 1
		if _nb % (5 - int(Run.s.b_feed)) == 0:
			var l: Vector3 = player.look(); Sfx.play("boom_alt", 0, 1.3); for i in 3: Fx.ring(o + l * (2 + i * 2.2), G.RAINBOW[i + 2], 1.5 + i * 1.2, 0.3, l)
			for e in get_tree().get_nodes_in_group("enemy"):
				var d: Vector3 = e.center() - o; if d.length() - e.radius() < 10 and d.normalized().dot(l) > 0.6: G.shots.damage(e, 40, e.center(), l + Vector3.UP * 0.3, {weapon = 1, push = 12.0, tag = "FEEDBACK"})
var _nb := 0
var _ng := 0

func _bass() -> void:
	_cool(); cd = 0.6; Sfx.play("boom_alt", 3); _fx(DATA[1].col, 1.4, 0.7); Fx.shake(0.5); G.hud.ripple()
	var l: Vector3 = player.look(); var o: Vector3 = player.eye()
	for i in 4: Fx.ring(o + l * (1.5 + i * 2.2), G.RAINBOW[i], 1.5 + i * 1.3, 0.3 + i * 0.08, l)
	player.velocity = player.velocity * 0.5 - l * 13.0; player.jumps = player.airj(); player.coyote = 0; player.dash_t = 0
	if l.y < -0.5: player.velocity.y = maxf(player.velocity.y, 11.5)
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: Vector3 = e.center() - o
		if d.length() - e.radius() < 9 and d.normalized().dot(l) > 0.6: G.shots.damage(e, 42, e.center(), l + Vector3.UP * 0.35, {weapon = 1, push = 19.0, tag = "BASS DROPPED"})
	G.shots.reflect(o, l, 6.0)

func _again() -> void:
	await get_tree().create_timer(0.28, false, true).timeout; if is_inside_tree() and not player.dead and cur == 2: _lance(1.0, Run.s.v_echo)
func _lance(k: float, echo := 0.0) -> void:
	if echo <= 0.0:
		charge = 0.0; Sfx.loop("lance_charge", false)
		if not _spend(1): return
		if k >= 0.95 and Run.s.v_echo > 0: _again()
	var m := echo if echo > 0.0 else 1.0; if echo <= 0.0: cd = DATA[2].cd
	var full := k >= 0.95; Sfx.play("lance", 2 if full else -4, 1.0 if full else 1.4); _fx(DATA[2].col, 1.4 if full else 0.6, 0.5); G.fired += 1
	var o: Vector3 = player.eye(); var d: Vector3 = player.look(); var ex: Array[RID] = []; var end := o + d * 300; var hits := []
	for i in 7:
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 300, G.L_WORLD | G.L_ENEMY, ex); var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h: break
		if h.collider.collision_layer & G.L_ENEMY: hits.append(h); ex.append(h.rid)
		else: end = h.position; Fx.dab(end, DATA[2].col, 1.1 if full else 0.5); Fx.burst(end, DATA[2].col, 14, 9, 0.12, 0.4, h.normal); break
	Fx.beam(muzzle(), end, DATA[2].col, 0.16 if full else 0.06, 0.4 if full else 0.18); if full: Fx.beam(muzzle(), end, Color.WHITE, 0.05, 0.25)
	var done := []
	for h in hits:
		var own = h.collider.get_meta("own") if h.collider.has_meta("own") else h.collider
		if own in done: continue
		done.append(own); G.shots.damage(h.collider, (170.0 if full else 56.0) * m, h.position, d, {weapon = 2, push = 9.0, tag = "SKEWERED" if done.size() > 1 else ""})
	if full:
		if echo <= 0.0: Fx.shake(0.3); G.hud.ripple(); player.velocity -= d * 4
		if hits: # refraction: the beam splits into colours that jump to nearby targets
			var p: Vector3 = hits[0].position; var n := 0
			for e in get_tree().get_nodes_in_group("enemy"):
				if e in done or e.center().distance_to(p) > 16 or n >= 5 + 3 * int(Run.s.lan): continue
				Fx.beam(p, e.center(), G.RAINBOW[n % 7], 0.09, 0.45); G.shots.damage(e, 80 * m, e.center(), (e.center() - p).normalized(), {weapon = 2, tag = "REFRACTED", push = 5.0}); n += 1
			for i in maxi(0, 7 - n): Fx.beam(p, p + (d + Fx._rv() * 0.9).normalized() * 6, G.RAINBOW[(n + i) % 7], 0.05, 0.3)

func _gum() -> void:
	cd = DATA[3].cd; _hue += 0.15; var c := G.rainbow(_hue); Sfx.play("gum", -1); _fx(c, 0.7, 0.22); G.fired += 1; _spin += 60
	var d: Vector3 = (_aim().position - muzzle()).normalized(); if _aim().position.distance_to(player.eye()) < 2: d = player.look()
	_ng += 1; var jaw: bool = Run.s.p_jaw > 0 and _ng % (5 - int(Run.s.p_jaw)) == 0; if jaw: Sfx.play("boom", -3, 0.7)
	G.shots.fire(muzzle(), (d + Vector3.UP * 0.06) * 42 + player.velocity * 0.3, c, {dmg = 112.0 * (2.0 if jaw else 1.0), r = 0.42 if jaw else 0.2, weapon = 3, life = 2.0, grav = 20.0, bounce = 3, boom = 6.2 if jaw else 4.4, clus = 2 * int(Run.s.gum) + (6 if jaw and Run.has("crash") else 0)})

# --- HALO: a disc that cuts through enemies, bounces, and comes home. Catching it returns the round.
func _disc() -> void:
	cd = DATA[4].cd; var c := DATA[4].col as Color; Sfx.play("halo", 0); _fx(c, 0.6, 0.18); G.fired += 1; _spin += 90
	G.shots.fire(muzzle(), (_aim().position - muzzle()).normalized() * 48, c, {dmg = 58.0 * (1.0 + 0.25 * Run.s.hal), r = 0.3, weapon = 4, life = 3.2, kind = "disc", bounce = 2 + 2 * int(Run.s.hal)})
var orbit_t := 0.0
var _orb := []
var _ohit := {}
func _orbit(dt: float) -> void:
	if orbit_t <= 0.0 and _orb.is_empty(): return
	orbit_t -= dt
	if _orb.is_empty(): for i in 3: var x := MeshInstance3D.new(); x.mesh = G.shots._mesh; x.top_level = true; x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(x); x.set_instance_shader_parameter("col", DATA[4].col); _orb.append(x)
	for i in _orb.size():
		var a := orbit_t * 5.5 + i * TAU / 3; var p: Vector3 = player.center() + Vector3(sin(a), 0, cos(a)) * 3.0; _orb[i].global_transform = Transform3D(Basis().scaled(Vector3(0.6, 0.09, 0.6)), p)
		for e in get_tree().get_nodes_in_group("enemy"): if e.near(p) < 0.9 and _ohit.get(e, 9.0) > orbit_t + 0.4: _ohit[e] = orbit_t; G.shots.damage(e, 26, e.center(), (e.center() - player.center()).normalized(), {weapon = 4, push = 5.0, tag = ""}); Fx.burst(p, DATA[4].col, 6, 8)
	if orbit_t <= 0.0: _ohit.clear(); for x in _orb: x.queue_free()
	if orbit_t <= 0.0: _orb.clear()

# --- SUNSPRAY: short cone of burning light
func _spray() -> void:
	cd = DATA[5].cd; G.fired += 1; _rec = minf(0.5, _rec + 0.12); _spin += 14; var o: Vector3 = player.eye(); var l: Vector3 = player.look(); var rng: float = 13.0 * (1.0 + 0.3 * Run.s.sun); var m := muzzle(); var sp := get_world_3d().direct_space_state
	for i in 3: Fx._emit(Fx.puffs, m, (l + Fx._rv() * 0.13).normalized() * rng * 2.6, [Color(1, 0.8, 0.2), Color(1, 0.45, 0.1), Color(1, 0.25, 0.4)][i], randf_range(0.5, 1.1), 0.36, 0, 0)
	if randf() < 0.3: Fx.burst(m, Color(1, 0.8, 0.3), 2, 18, 0.1, 0.35, l, 0); Fx.glow(m + l * 4, DATA[5].col, 9, 2.5, 0.1)
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: Vector3 = e.center() - o; var r: float = e.radius()
		if d.length() - r > rng or d.normalized().dot(l) < cos(0.2 + atan2(r, maxf(d.length(), 0.5))): continue
		if sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, e.center(), G.L_WORLD)): continue
		var q := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, e.center(), G.L_ENEMY)); var at: Vector3 = q.position if q else e.center()
		G.shots.damage(q.collider if q else e, 9.5, at, l, {weapon = 5, push = 0.6}); if is_instance_valid(e) and randf() < 0.07 + 0.05 * Run.s.sun: e.burn_t = 2.5; e.burn_d = maxf(e.burn_d, 7.0)
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + l * rng, G.L_WORLD)); if h and randf() < 0.35: Fx.dab(h.position, G.rainbow(randf() * 0.16), randf_range(0.4, 0.8))
func _flare() -> void:
	_cool(); cd = 0.4; Sfx.play("ebeam", 0, 0.7); _fx(DATA[5].col, 1.2, 0.6)
	G.shots.fire(muzzle(), player.look() * 36 + Vector3.UP * 3, DATA[5].col, {dmg = 60.0, r = 0.4, weapon = 5, life = 3.0, grav = 12.0, boom = 4.6, kind = "flare"})

func _hole() -> void:
	_cool(); cd = 0.6; Sfx.play("gum", 2, 0.5); _fx(Color(0.6, 0.2, 1), 1.3, 0.5); _spin += 180
	G.shots.fire(muzzle(), player.look() * 30 + Vector3.UP * 2, Color(0.5, 0.1, 1), {dmg = 30.0, r = 0.34, weapon = 3, life = 5.0, grav = 9.0, kind = "hole"})

func _process(dt: float) -> void:
	_rec = lerpf(_rec, 0, 1 - exp(-dt * 11)); kickv = lerpf(kickv, 0, 1 - exp(-dt * 9)); _swap = move_toward(_swap, 0, dt * 5.5); _kick = move_toward(_kick, 0, dt * 3.2)
	var dy := wrapf(player.yaw - _ly, -PI, PI); _ly = player.yaw; var dp: float = player.pitch - _lp; _lp = player.pitch
	_sway = _sway.lerp(Vector2(clampf(dy * 1.2, -0.09, 0.09), clampf(-dp * 1.2, -0.09, 0.09)), 1 - exp(-dt * 12))
	var m: Node3D = models[cur]; var hs := minf(1.0, Vector2(player.velocity.x, player.velocity.z).length() / 12); var b: float = player._bob if player.is_on_floor() else 0.0
	var tilt := 0.0; if player.sliding: tilt = 0.35
	var kk := sin(_kick * PI)
	m.position = DATA[cur].pos + Vector3(_sway.x + cos(b) * 0.012 * hs - zoomk * 0.23, _sway.y + absf(sin(b)) * -0.014 * hs - _swap * 0.3 - kk * 0.16 - player._dip * 0.12 + clampf(-player.velocity.y * 0.002, -0.05, 0.05) - zoomk * 0.04, _rec * 0.09 + kk * 0.05)
	m.rotation = Vector3(_rec * 0.16 - _swap * 0.9 + _sway.y * 1.2 - kk * 0.5, _sway.x * 1.5 + kk * 0.6, tilt + _sway.x * 2)
	if rel > 0.0:   # dip and roll the gun, slap the magazine home, bring it back up
		var k := 1.0 - rel / rel_max; var q := smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.76, 1.0, k)); var slap := exp(-pow((k - 0.7) * 16.0, 2.0))
		m.position += Vector3(-0.05, -0.10 + slap * 0.05, 0.04) * q; m.rotation += Vector3(0.45 + slap * 0.22, 0.35, 0.75) * q
	var sp: Node3D = m.find_child("spin", true, false)
	_spin = lerpf(_spin, 0, 1 - exp(-dt * 7))
	if sp: sp.rotate_object_local(Vector3.FORWARD, deg_to_rad(_spin) * dt * 14 + charge * dt * 30 + (dt * 8 if player.over_t > 0 else 0.0))
	if cur == 1 and sp: sp.scale = Vector3.ONE * (1.0 + _rec * 0.7)
	_chg.visible = charge > 0.05; _chg.scale = Vector3.ONE * (0.3 + charge * 1.2 + randf() * 0.2)
	if cur == 1:
		var pump: Node3D = m.find_child("pump", true, false)
		if pump:
			if not pump.has_meta("z"): pump.set_meta("z", pump.position.z)
			pump.position.z = pump.get_meta("z") + _rec * 0.07
