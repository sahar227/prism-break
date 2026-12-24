extends "res://scripts/foe.gd"
## The Achromat's drones: skitter, trooper, wisp, brute, lancer, lobber (shells from cover), warden (shields its friends), roller (charges and bounces).

const STAT := {
	skitter = {hp = 30, speed = 10.0, rad = 0.6, h = 1.0, mid = 0.65, col = Color(1, 0.25, 0.2), s = 1.0},
	trooper = {hp = 62, speed = 5.5, rad = 0.55, h = 2.0, mid = 1.2, col = Color(1, 0.55, 0.05), s = 1.05},
	wisp = {hp = 26, speed = 6.0, rad = 0.65, h = 1.3, mid = 0.0, col = Color(0.75, 0.25, 1), s = 1.1},
	lancer = {hp = 70, speed = 4.0, rad = 0.6, h = 2.1, mid = 1.6, col = Color(1, 0.12, 0.55), s = 1.1},
	lobber = {hp = 78, speed = 3.4, rad = 0.8, h = 1.6, mid = 0.95, col = Color(0.35, 1, 0.2), s = 1.05},
	warden = {hp = 90, speed = 4.4, rad = 0.6, h = 2.1, mid = 1.3, col = Color(0.3, 0.85, 1), s = 1.1},
	roller = {hp = 95, speed = 6.5, rad = 0.8, h = 1.5, mid = 0.8, col = Color(1, 0.85, 0.1), s = 1.15},
	brute = {hp = 330, speed = 4.6, rad = 1.25, h = 2.8, mid = 1.7, col = Color(0.1, 0.6, 1), s = 1.05}}
var st: Dictionary
var t := 0.0
var atk := 0.0
var state := "spawn"
var stt := 0.0
var path := PackedVector3Array()
var pi_ := 0
var repath := 0.0
var strafe := 1.0
var burst_n := 0
var knock := 0.0
var aimp := Vector3.ZERO
var _beam: MeshInstance3D
var _leapt := false
var home_y := 0.0
var mod := ""        # elite modifier: SWIFT, VOLATILE, WARDED, HYDRA
var sc := 1.0
var ward := 0.0
var _halo: MeshInstance3D
var _ward: MeshInstance3D
const MODC := {SWIFT = Color(0.2, 1, 1), VOLATILE = Color(1, 0.35, 0.1), WARDED = Color(0.6, 0.55, 1), HYDRA = Color(0.4, 1, 0.3)}

func spd() -> float: return st.speed * (1.55 if mod == "SWIFT" else 1.0) * (0.5 if chill_t > 0 else 1.0) * (1.3 if G.level.twist == "frenzy" else 1.0)
func _elite() -> void:
	var c: Color = MODC[mod]; var hh: float = (st.h if kind != "wisp" else 1.0) * sc + 0.35
	_halo = MeshInstance3D.new(); var t := TorusMesh.new(); t.inner_radius = rad * 0.75; t.outer_radius = rad * 0.75 + 0.09; t.material = G.level.glow(c, 1.8); _halo.mesh = t; add_child(_halo); _halo.position.y = hh
	for i in 3: var p := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.22, 0.42, 0.1); pm.material = t.material; p.mesh = pm; _halo.add_child(p); p.position = Vector3(sin(i * TAU / 3), 0.12, cos(i * TAU / 3)) * Vector3(rad * 0.78, 1, rad * 0.78); p.rotation.y = i * TAU / 3
	var l := Label3D.new(); l.text = mod; l.font = G.hud.fnum; l.font_size = 48; l.pixel_size = 0.006; l.outline_size = 14; l.modulate = c.lerp(Color.WHITE, 0.35); l.outline_modulate = Color(0.08, 0.05, 0.16); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; add_child(l); l.position.y = hh + 0.55
	if mod == "WARDED": add_ward(maxhp * 0.45)
func add_ward(v: float) -> void:
	if ward > 0.0: ward = maxf(ward, v); return
	ward = v; var c: Color = MODC.WARDED; _ward = MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = rad * 1.5 + 0.25; s.height = s.radius * 2 * (1.0 if kind == "wisp" else 1.25); var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(c, 0.28); m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 0.25; m.rim_enabled = true; m.rim = 1.0; if G.web: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.material = m; _ward.mesh = s; _ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_ward); _ward.position.y = st.mid * sc

func init(k: String) -> void:
	kind = k; st = STAT[k]; hp = st.hp * Run.foe_hp(); maxhp = hp; sc = st.s; rad = st.rad; mid = st.mid; col = st.col
	match G.level.twist:
		"giants": hp *= 1.9; maxhp = hp; sc *= 1.4; rad *= 1.3; mid *= 1.35
		"swarm": hp *= 0.55; maxhp = hp; sc *= 0.8

func _ready() -> void:
	if mod != "": hp *= 2.6; maxhp = hp; sc *= 1.28; rad *= 1.2; mid *= 1.28
	add_to_group("enemy"); collision_layer = G.L_ENEMY; collision_mask = G.L_WORLD | G.L_FIELD
	var cs := CollisionShape3D.new()
	if kind == "wisp": var s := SphereShape3D.new(); s.radius = 0.62; cs.shape = s; motion_mode = MOTION_MODE_FLOATING
	else: var c := CapsuleShape3D.new(); c.radius = minf(st.rad, st.h * 0.5); c.height = st.h; cs.shape = c; cs.position.y = st.h * 0.5
	add_child(cs); floor_max_angle = deg_to_rad(52); setup_model(kind, sc)
	# generous bullet hitbox, so fast aiming feels good
	var hb := StaticBody3D.new(); hb.collision_layer = G.L_ENEMY; hb.collision_mask = 0; hb.set_meta("own", self); var hs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = st.rad * (1.7 if kind == "wisp" else 1.3) * (1.3 if G.level.twist == "giants" else 1.0) + 0.1; hs.shape = sh; hs.position.y = st.mid; hb.add_child(hs); add_child(hb)
	add_collision_exception_with(hb)
	t = randf() * 10; strafe = 1.0 if randf() < 0.5 else -1.0; atk = randf_range(0.8, 2.2); home_y = randf_range(2.0, 3.4)
	model.scale = Vector3.ONE * 0.01
	if mod != "": _elite()
	Sfx.at("spawn", global_position, -3); Fx.pillar(global_position - Vector3.UP * (0.0 if kind != "wisp" else 3.0), col, 1.1 * rad * 1.6, 22, 0.8); Fx.ring(global_position + Vector3.UP * 0.1, col, 2.6, 0.5)
	if kind == "lancer":
		_beam = MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 1; cy.bottom_radius = 1; cy.height = 1; cy.radial_segments = 6; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(2, 0.2, 0.9, 0.8); cy.material = m; _beam.mesh = cy; _beam.top_level = true; _beam.visible = false; _beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_beam)

## Two ways to be made harmless for a while: dancing, or being a rubber duck. Both hold every attack.
var dance_t := 0.0
var duck_t := 0.0
var _duck: Node3D
func party(sec: float) -> void:
	if not alive or state == "spawn" or duck_t > 0.0: return
	if dance_t <= 0.0: _calm(); Fx.ring(center(), G.rainbow(randf()), 2.5, 0.3)
	dance_t = maxf(dance_t, sec)
func quack(sec: float) -> void:
	if not alive or state == "spawn" or duck_t > 0.0 or kind == "brute" or mod != "": return
	_calm(); dance_t = 0.0; duck_t = sec; model.visible = false; _duck = G.model("duck"); add_child(_duck); _duck.scale = Vector3.ONE * 1.5 * sc; _duck.position.y = 0.0 if kind != "wisp" else -0.5
	Sfx.at("quack", center(), 6); Fx.confetti(center(), Color(1, 0.85, 0.1), 18, 8); Fx.ring(center(), Color(1, 0.85, 0.1), 3, 0.35)
func _calm() -> void:
	_go("move"); if _beam: _beam.visible = false
	model.position.y = 0.0; model.rotation = Vector3.ZERO; model.scale = Vector3.ONE * sc
func _silly(dt: float) -> void:
	var was := duck_t > 0.0; duck_t -= dt; dance_t -= dt; atk = maxf(atk, 0.9)
	if kind == "wisp": velocity = velocity.lerp(Vector3.ZERO, 1 - exp(-dt * 4))
	else: velocity.y -= 25.0 * dt
	if knock <= 0.0 and kind != "wisp": _hv(Vector3(sin(t * 0.9), 0, cos(t * 1.3)) * (2.4 if was else 0.0), dt)
	if was: _face(velocity, dt, 6); _duck.rotation.z = sin(t * 11.0) * 0.16; if randf() < dt * 0.6: Sfx.at("quack", center(), -4, 1.15)
	else: model.rotation.y = sin(t * 3.6) * 1.4; model.rotation.z = sin(t * 7.2) * 0.2; model.position.y = absf(sin(t * 7.2)) * 0.3
	move_and_slide()
	if was and duck_t <= 0.0: _duck.queue_free(); model.visible = true; Fx.burst(center(), Color(1, 0.85, 0.1), 12, 8)
	if duck_t <= 0.0 and dance_t <= 0.0: _calm()

func near(p: Vector3) -> float: return maxf(0.0, center().distance_to(p) - rad)
func pull(v: Vector3) -> void:
	velocity += v * (1.0 if kind != "brute" else 0.4); knock = 0.25

func take_hit(d: float, pos: Vector3, dir: Vector3, info: Dictionary) -> bool:
	if not alive or state == "spawn" and stt < 0.25: return false
	var crit: bool = kind in ["trooper", "brute", "lancer", "warden"] and pos.y > global_position.y + st.h * 0.8 and not info.get("quiet", false)
	if crit: d *= 1.6
	if state == "rest" and kind == "roller": d *= 1.6; crit = true
	if duck_t > 0.0: d *= 2.0
	elif dance_t > 0.0: d *= 1.25
	if ward > 0.0:
		ward -= d; feedback(d, pos, false, info, true)
		if ward <= 0.0: _ward.queue_free(); Sfx.at("crack", center(), 3, 1.4); Fx.ring(center(), MODC.WARDED, 5, 0.4); Fx.confetti(center(), MODC.WARDED, 24, 10)
		return true
	hp -= d; feedback(d, pos, crit, info)
	var p: float = info.get("push", 0.0)
	if kind == "brute": p *= 0.35
	if p > 2.0: velocity = dir * p + Vector3.UP * p * 0.15; knock = 0.35 if p > 6 else 0.1
	if d >= 40 and kind != "brute" and state in ["aim", "wind"]: state = "move"; atk = 1.0
	if hp <= 0.0: _die(dir, info)
	return true

func _die(dir: Vector3, info: Dictionary) -> void:
	alive = false; remove_from_group("enemy"); var c := center(); var pc: Color = G.RAINBOW[randi() % 7]
	if duck_t > 0.0: Sfx.at("quack", c, 6, 0.7); G.add_style("DUCK HUNT", 15)
	elif dance_t > 0.0: G.add_style("LAST DANCE", 12)
	var big := kind == "brute"
	Sfx.at("kill", c, 2, 1.0 if not big else 0.6); if big: Sfx.at("explode", c, 4)
	Fx.flash(c, pc, 2.0 * rad + 0.6, 0.3); Fx.burst(c, pc, 22, 15, 0.16, 0.5, dir); Fx.confetti(c, pc, 16 if not big else 44, 9, 0.17 * (1 + rad * 0.4), false, dir + Vector3.UP); Fx.smoke(c, pc, 5, 1.4 * rad + 0.5, 4)
	Fx.ring(c, pc, 2.5 + rad * 2, 0.35, dir + Vector3(0.01, 0.4, 0)); Fx.paint_kill(c, pc, 2.4 + rad * 1.3); Fx.shake(0.16 if not big else 0.55, c)
	G.hitstop(18 if not big else 80); G.on_kill(kind, info); Run.on_kill(self, info)
	if mod == "VOLATILE": for i in 12: G.shots.eshot(c, Vector3(sin(i * TAU / 12), 0.05, cos(i * TAU / 12)), 11, MODC.VOLATILE, 9, 0.3)
	if G.level.twist == "volatile" and not info.get("vol", false): G.shots.blast.call_deferred(c, 4.2, 45, MODC.VOLATILE, {pop = true, vol = true, tag = ""}); if c.distance_to(G.player.center()) < 3.2: G.player.hurt(9, c)
	if mod == "HYDRA": for i in 3: G.level.spawn.call_deferred("skitter", global_position + Vector3(sin(i * 2.1), 0.4, cos(i * 2.1)) * 1.4)
	var near: bool = c.distance_to(G.player.center()) < 9.0
	G.level.drop(c, (1 if randf() < Run.drops(near) else 0) + (4 if big else 0) + (2 if info.get("kick", false) else 0))
	G.player.gain(3.5 if not big else 14)
	queue_free()

func _physics_process(dt: float) -> void:
	tick_flash(dt)
	if not alive: return
	t += dt; stt += dt; atk -= dt * Run.foe_pace() * (1.5 if mod == "SWIFT" else 1.0) * (1.3 if G.level.twist == "frenzy" else 1.0) * (0.6 if chill_t > 0 else 1.0); knock -= dt
	if global_position.y < G.level.kill_y: hp = 0; _die(Vector3.UP, {tag = "RINGOUT"}); return
	if state == "spawn":
		model.scale = Vector3.ONE * sc * minf(1.0, stt / 0.4) * (1.0 + 0.3 * sin(minf(stt / 0.4, 1) * PI)); if stt > 0.5: _go("move")
		if kind != "wisp": velocity.y -= 25 * dt; move_and_slide()
		return
	var pl = G.player
	if pl == null or pl.dead: velocity = velocity.move_toward(Vector3.ZERO, dt * 10); move_and_slide(); return
	if duck_t > 0.0 or dance_t > 0.0: _silly(dt); return
	if kind != "wisp": velocity.y -= 25.0 * dt
	if knock <= 0.0: call("_" + kind, dt)
	elif is_on_floor(): velocity.x *= 1 - dt * 4; velocity.z *= 1 - dt * 4
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != self and e.kind == kind:
			var d: Vector3 = global_position - e.global_position; var l := d.length(); var want: float = rad + e.rad + 0.5
			if l < want and l > 0.01: d.y = 0; velocity += d / l * (want - l) * 14 * dt * 10
	move_and_slide(); _animate(dt)

func _go(s: String) -> void: state = s; stt = 0.0
func _face(dir: Vector3, dt: float, sp := 9.0) -> void:
	if Vector2(dir.x, dir.z).length() > 0.05: rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1 - exp(-dt * sp))
## Steers along the ground. Anything that pushes against a ledge without getting anywhere hops over it.
var _jam := 0.0
func _hv(v: Vector3, dt: float, acc := 9.0) -> void:
	var rv := get_real_velocity(); _jam = _jam + dt if is_on_floor() and v.length() > 1.5 and Vector2(rv.x, rv.z).length() < 0.6 else maxf(0.0, _jam - dt * 0.5)
	if _jam > 0.7: _jam = 0.0; velocity.y = 9.0; velocity += Vector3(v.x, 0, v.z).normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)) * 4.0
	var k := 1 - exp(-dt * acc); velocity.x = lerpf(velocity.x, v.x, k); velocity.z = lerpf(velocity.z, v.z, k)

func _seek(goal: Vector3, dt: float) -> Vector3:
	repath -= dt
	if repath <= 0.0:
		repath = randf_range(0.35, 0.6); path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, goal, true); pi_ = 1
	while pi_ < path.size() and Vector2(path[pi_].x - global_position.x, path[pi_].z - global_position.z).length() < 0.7: pi_ += 1
	var d := (path[pi_] if pi_ < path.size() else goal) - global_position
	if path.size() < 2: d = goal - global_position
	d.y = 0; return d.normalized() if d.length() > 0.3 else Vector3.ZERO

func _token() -> bool: return G.level.attackers() < Run.tokens()
func _hold_range(dt: float, near: float, far: float) -> void:
	var d := to_player(); var l := Vector2(d.x, d.z).length(); d.y = 0; d = d.normalized(); var see := can_see(center())
	var v := Vector3.ZERO
	if l > far or not see: v = _seek(G.player.global_position, dt)
	elif l < near: v = -d + d.cross(Vector3.UP) * strafe
	else: v = d.cross(Vector3.UP) * strafe
	if fmod(t, 3.1) < dt: strafe = -strafe
	# do not strafe off ledges
	if v.length() > 0.1:
		var o := global_position + v.normalized() * 1.6 + Vector3.UP * 0.6
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 7, G.L_WORLD)).is_empty(): v = -v; strafe = -strafe
	_hv(v.normalized() * spd(), dt); _face(to_player(), dt)

func _skitter(dt: float) -> void:
	var d := to_player(); var l := d.length()
	match state:
		"move":
			var v := _seek(G.player.global_position, dt); var w := v.cross(Vector3.UP) * sin(t * 4.0) * 0.45
			_hv((v + w).normalized() * spd(), dt); _face(velocity, dt, 12)
			if l < 6.5 and atk <= 0 and is_on_floor() and absf(d.y) < 4: _go("wind"); Fx.flash(center(), col, 0.6, 0.2, false)
		"wind":
			_hv(-d.normalized() * 2, dt); _face(d, dt, 16); model.position.y = -0.18
			if stt > 0.32: _go("leap"); _leapt = false; velocity = d.normalized() * 17 + Vector3.UP * 5; Sfx.at("eshoot", global_position, 0, 1.6)
		"leap":
			model.position.y = 0
			if not _leapt and l < 1.7: _leapt = true; G.player.hurt(11, center())
			if stt > 0.25 and is_on_floor() or stt > 1.5: _go("move"); atk = randf_range(0.7, 1.4)

func _trooper(dt: float) -> void:
	match state:
		"move":
			_hold_range(dt, 8, 22)
			if atk <= 0:
				if can_see(center()) and _token(): _go("aim"); burst_n = 4; Fx.flash(_muz(), col, 0.5, 0.35, false)
				else: atk = 0.5
		"aim":
			_hv(Vector3.ZERO, dt); _face(to_player(), dt, 14)
			if stt > 0.42:
				stt = 0.29; burst_n -= 1; var m := _muz(); G.shots.eshot(m, lead(m, 30, 0.45) + Fx._rv() * 0.035, 30, col, 7); Sfx.at("eshoot", m, 1); Fx.flash(m, col, 0.3, 0.08, false)
				if burst_n <= 0: _go("move"); atk = randf_range(1.5, 2.8)

func _muz() -> Vector3: return global_transform * (Vector3(0.54, 1.12, -0.75) * sc)

## Drifts low, stops dead to shoot, then sags for a moment: every volley is a chance to swat it.
func _wisp(dt: float) -> void:
	var d := to_player(); var l := Vector2(d.x, d.z).length(); var fl := Vector3(d.x, 0, d.z).normalized(); var still := state != "move"
	var v := Vector3.ZERO if still else fl * clampf((l - 11) * 0.5, -1, 1) + fl.cross(Vector3.UP) * strafe * 0.55; if fmod(t, 4.3) < dt: strafe = -strafe
	v.y = clampf(G.player.global_position.y + (1.3 if state == "tired" else home_y + sin(t * 1.7) * 0.5) - global_position.y, -1, 1)
	velocity = velocity.lerp(v * spd(), 1 - exp(-dt * (6 if still else 3))); _face(d, dt, 8)
	match state:
		"move":
			if atk <= 0:
				if can_see(center()) and _token(): _go("aim"); Fx.flash(center() + d.normalized() * 0.6, col, 0.5, 0.4, false)
				else: atk = 0.4
		"aim":
			if stt > 0.65:
				_go("tired"); var m := center() + d.normalized() * 0.7; Sfx.at("orb", m, 2)
				for i in [-1, 1]: G.shots.eshot(m, lead(m, 14, 0.4).rotated(Vector3.UP, i * 0.1), 14, col, 7, 0.32)
		"tired": if stt > 1.2: _go("move"); atk = randf_range(2.0, 3.4)

func _lobber(dt: float) -> void:
	var l := Vector2(to_player().x, to_player().z).length()
	match state:
		"move":
			_hold_range(dt, 13, 32)
			if atk <= 0 and l < 40 and _token(): _go("aim"); burst_n = 2; Fx.flash(_muz2(), col, 0.6, 0.4, false)
		"aim":
			_hv(Vector3.ZERO, dt); _face(to_player(), dt, 10)
			if stt > 0.6:
				stt = 0.2; burst_n -= 1; var pv: Vector3 = G.player.velocity; var q: Vector3 = G.level.ground(G.player.global_position + Vector3(pv.x, 0, pv.z) * 0.75 * burst_n); G.shots.mortar(_muz2(), q, col, 14, 2.7, 1.3); Sfx.at("gum", center(), 4, 0.7); Fx.flash(_muz2(), col, 0.6, 0.12, false); model.scale.y = sc * 0.8
				if burst_n <= 0: _go("move"); atk = randf_range(2.6, 3.8)
	model.scale.y = lerpf(model.scale.y, sc, 1 - exp(-dt * 8))
func _muz2() -> Vector3: return global_transform * (Vector3(0, 1.95, -0.35) * sc)

func _warden(dt: float) -> void:
	match state:
		"move":
			_hold_range(dt, 15, 28)
			if atk <= 0: _go("cast"); Sfx.at("ebeam_charge", center(), -2, 1.5)
		"cast":
			_hv(Vector3.ZERO, dt); _face(to_player(), dt); if randf() < dt * 40: Fx.burst(center() + Vector3.UP, col, 1, 5, 0.1, 0.4, Vector3.UP)
			if stt > 0.9:
				_go("move"); atk = 5.0; var n := 0
				for e in get_tree().get_nodes_in_group("enemy"):
					if n < 4 and e != self and e.has_method("add_ward") and e.kind != "warden" and e.ward <= 0.0 and e.near(center()) < 15: n += 1; e.add_ward(20 + e.maxhp * 0.3); Fx.beam(center() + Vector3.UP, e.center(), col, 0.08, 0.4)
				if n > 0: Sfx.at("shield", center(), 5, 0.8); Fx.ring(global_position + Vector3.UP * 0.2, col, 14, 0.6)
				elif can_see(center()): var m := center() + Vector3.UP * 0.8; Sfx.at("orb", m, 2); for i in [-1, 0, 1]: G.shots.eshot(m, lead(m, 18, 0.4).rotated(Vector3.UP, i * 0.14), 18, col, 8, 0.34); atk = 2.4

func _roller(dt: float) -> void:
	var d := to_player(); var l := Vector2(d.x, d.z).length()
	match state:
		"move":
			_hv(_seek(G.player.global_position, dt) * spd(), dt, 5); _face(velocity, dt, 10)
			if atk <= 0 and l < 24 and absf(d.y) < 3 and is_on_floor() and can_see(center()) and _token(): _go("wind"); Sfx.at("roar", center(), -10, 2.2)
		"wind":
			_hv(-d.normalized() * 1.5, dt); _face(d, dt, 14); if fmod(stt, 0.14) < dt: Fx.ring(global_position - global_basis.z * (2 + stt * 22) + Vector3.UP * 0.15, col, 1.4, 0.3)
			if stt > 0.75: _go("roll"); aimp = Vector3(d.x, 0, d.z).normalized(); burst_n = 3; _leapt = false; Sfx.at("dash", center(), 4, 0.6)
		"roll":
			var o := global_position + aimp * 1.8 + Vector3.UP * 0.6
			if is_on_wall() and get_wall_normal().dot(aimp) < -0.2: aimp = aimp.bounce(get_wall_normal()); _bump()
			elif get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 5, G.L_WORLD)).is_empty(): aimp = -aimp; _bump()
			aimp.y = 0; aimp = aimp.normalized(); velocity.x = aimp.x * 20; velocity.z = aimp.z * 20; _face(aimp, dt, 20); if randf() < dt * 40: Fx.burst(global_position + Vector3.UP * 0.2, col, 1, 6, 0.12, 0.3, -aimp)
			if not _leapt and near(G.player.center()) < 0.9: _leapt = true; if G.player.hurt(16, center()): G.player.velocity += aimp * 12 + Vector3.UP * 7
			if burst_n <= 0 or stt > 2.2: _go("rest")
		"rest": _hv(Vector3.ZERO, dt, 4); model.rotation.z = sin(t * 9) * 0.25; if stt > 1.6: model.rotation.z = 0; _go("move"); atk = randf_range(1.6, 2.8)
func _bump() -> void: burst_n -= 1; aimp.y = 0; _leapt = false; Sfx.at("stomp", center(), 2, 1.4); Fx.ring(center(), col, 3, 0.3, aimp); Fx.shake(0.15, center())

func _lancer(dt: float) -> void:
	var h := joint("head"); var m: Vector3 = center() + to_player().normalized() * 1.4
	match state:
		"move":
			_hold_range(dt, 14, 40); _beam.visible = false
			if atk <= 0:
				if can_see(center()) and _token(): _go("aim"); aimp = G.player.center(); Sfx.at("ebeam_charge", center(), 3)
				else: atk = 0.5
		"aim", "wind":
			_hv(Vector3.ZERO, dt); _face(aimp - center(), dt, 20)
			if state == "aim":
				aimp = aimp.lerp(G.player.center(), 1 - exp(-dt * 7))
				if stt > 1.05: _go("wind")
			var dir := (aimp - m).normalized(); var hh := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(m, m + dir * 90, G.L_WORLD)); var e: Vector3 = hh.position if hh else m + dir * 90
			_beam.visible = true; var w := 0.02 if state == "aim" else 0.05 + 0.03 * sin(stt * 90); _beam.global_transform = Transform3D(Fx._along(dir).scaled_local(Vector3(w, m.distance_to(e), w)), (m + e) * 0.5)
			if state == "wind" and stt > 0.3:
				_beam.visible = false; Fx.beam(m, e, col, 0.22, 0.35); Fx.beam(m, e, Color.WHITE, 0.08, 0.2); Sfx.at("ebeam", m, 5); Fx.burst(e, col, 14, 9); Fx.dab(e, col, 0.9)
				var pc: Vector3 = G.player.center(); if Geometry3D.get_closest_point_to_segment(pc, m, e).distance_to(pc) < 0.75: G.player.hurt(20, m)
				_go("move"); atk = randf_range(2.2, 3.6)
	if h: h.rotation.x = lerp_angle(h.rotation.x, clampf(atan2(to_player().y, Vector2(to_player().x, to_player().z).length()), -0.8, 0.8), dt * 8)

func _brute(dt: float) -> void:
	var d := to_player(); var l := Vector2(d.x, d.z).length()
	match state:
		"move":
			_hv(_seek(G.player.global_position, dt) * spd(), dt); _face(d, dt, 5)
			if atk <= 0 and is_on_floor():
				if l < 5.0: _go("punch")
				elif l < 24 and absf(d.y) < 6: _go("jump_wind")
		"punch":
			_hv(d.normalized() * 3.0, dt); _face(d, dt, 7)
			if stt > 0.55: _go("rest"); Sfx.at("stomp", global_position, 4); var p := global_position - global_basis.z * 2.2; Fx.ring(p + Vector3.UP * 0.2, col, 4, 0.35); Fx.shake(0.4, p); if p.distance_to(G.player.global_position) < 3.6: G.player.hurt(22, center()); G.player.velocity += d.normalized() * 14 + Vector3.UP * 6
		"jump_wind":
			_hv(Vector3.ZERO, dt); _face(d, dt, 8); model.scale.y = sc * (1.0 - 0.25 * minf(1, stt * 2.5))
			if stt > 0.5:
				_go("air"); model.scale.y = sc; var tm := 0.95; var tg: Vector3 = G.player.global_position + G.player.velocity * Vector3(0.35, 0, 0.35); var dv := tg - global_position; velocity = Vector3(dv.x / tm, 12.5, dv.z / tm).limit_length(32); aimp = tg; Sfx.at("roar", global_position, -4, 1.7); Fx.marker(Vector3(tg.x, G.player.safe.y, tg.z), col, 3.4, tm)
		"air":
			if stt > 0.25 and is_on_floor(): _go("rest"); velocity = Vector3.ZERO; Sfx.at("stomp", global_position, 6); Fx.shake(0.6, global_position); Fx.explosion(global_position + Vector3.UP * 0.3, col, 2.6); G.shots.shockwave(global_position, col, 15, 14, 14); if l < 3.3: G.player.hurt(20, center())
		"rest":
			_hv(Vector3.ZERO, dt); if stt > 0.7: _go("move"); atk = randf_range(1.0, 2.0)

func _animate(dt: float) -> void:
	if _halo: _halo.rotate_y(dt * 2.4)
	var s := Vector2(velocity.x, velocity.z).length(); var ph := t * (6 + s * 0.8)
	match kind:
		"skitter":
			for i in 4:
				var j := joint(["leg_a", "leg_b", "leg_c", "leg_d"][i])
				if j: j.rotation.y = sin(ph * 2.2 + PI * (i % 2)) * 0.5 * minf(1, s / 4); j.rotation.z = maxf(0, cos(ph * 2.2 + PI * (i % 2))) * 0.35 * (1 if i < 2 else -1) * minf(1, s / 4)
			model.rotation.x = clampf(velocity.y * 0.05, -0.5, 0.5)
		"trooper", "brute":
			var a := sin(ph * (1.0 if kind == "trooper" else 0.7)) * minf(1, s / 4)
			var ll := joint("leg_l"); var lr := joint("leg_r"); if ll and lr: ll.rotation.x = a * 0.75; lr.rotation.x = -a * 0.75
			model.position.y = absf(a) * 0.08
			var ar := joint("arm_r"); var al := joint("arm_l")
			if kind == "brute" and ar and al:
				var r := 0.0
				if state == "punch": r = 2.4 * minf(1, stt * 3) if stt < 0.4 else 2.4 - (stt - 0.4) * 16
				elif state in ["jump_wind", "air"]: r = 2.6 * minf(1, stt * 3)
				ar.rotation.x = lerpf(ar.rotation.x, r - a * 0.4, 1 - exp(-dt * 16)); al.rotation.x = lerpf(al.rotation.x, r + a * 0.4, 1 - exp(-dt * 16))
			elif ar: ar.rotation.x = lerpf(ar.rotation.x, clampf(atan2(to_player().y, 8.0), -0.6, 0.6), dt * 8)
		"wisp":
			var sp := joint("spin"); if sp: sp.rotate_y(dt * (4 if state == "move" else 18))
			var f := sin(t * 14) * 0.35; var wl := joint("wing_l"); var wr := joint("wing_r"); if wl and wr: wl.rotation.z = -f; wr.rotation.z = f
			model.rotation.z = lerpf(model.rotation.z, -strafe * 0.25, dt * 3)
		"lobber":
			for i in 4: var j := joint(["leg_a", "leg_b", "leg_c", "leg_d"][i]); if j: j.rotation.y = sin(ph * 1.5 + PI * (i % 2)) * 0.4 * minf(1, s / 2)
		"warden":
			var sp := joint("spin"); if sp: sp.rotate_z(dt * (1.2 if state != "cast" else 9.0))
			var a := sin(ph) * minf(1, s / 3) * 0.6; var ll := joint("leg_l"); var lr := joint("leg_r"); if ll and lr: ll.rotation.x = a; lr.rotation.x = -a
			var ar := joint("arm_r"); if ar: ar.rotation.x = lerpf(ar.rotation.x, 0.7 if state == "cast" else 0.0, dt * 8)
		"roller": var sp := joint("spin"); if sp: sp.rotate_x(-dt * (s * 1.3 if state != "wind" else 26.0))
		"lancer":
			for i in 3:
				var j := joint(["leg_a", "leg_b", "leg_c"][i])
				if j: j.rotation.x = sin(ph * 1.6 + i * TAU / 3) * 0.2 * minf(1, s / 3)
