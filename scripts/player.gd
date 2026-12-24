extends CharacterBody3D
## Movement: run, double jump, dash, slide, wall-run, grapple, slam, kick/parry, rails.

const SPEED := 11.5
const GRAV := 29.0
const JUMP := 11.2
var cam: Camera3D
var guns: Node3D
var shape: CollisionShape3D
var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var maxhp := 100.0
var charge := 0.0
var over_t := 0.0
var dead := false
var locked := false
var god := false

var dashes := 2.0
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var sliding := false
var slide_v := Vector3.ZERO
var slide_t := 0.0
var slamming := false
var slam_from := 0.0
var wallrunning := false
var wall_n := Vector3.ZERO
var wall_t := 0.0
var wall_cd := 0.0
var jumps := 1
var coyote := 0.0
var jbuf := 0.0
var inv := 0.0
var kick_cd := 0.0
var grap = null           # {node|pos}
var grap_t := 0.0
var grap_cd := 0.0
var gravk := 1.0          # Low Gravity rooms
var shield := 0.0         # Fresh Canvas
var _mir := 0.0
var _beat := 0.0
var launch_t := 0.0
var rail: Curve3D = null
var rail_o := 0.0
var rail_v := 0.0
var rail_xf := Transform3D()
var safe := Vector3.ZERO
var safe_t := 0.0
var floor_y := -40.0
var _roll := 0.0
var _bob := 0.0
var _dip := 0.0
var _h := 1.8
var _was_floor := true
var _fallv := 0.0
var _step := 0.0
var _rope: MeshInstance3D
var fovk := 0.0
var input := {move = Vector2.ZERO, jump = false, dash = false, slide = false, grapple = false, kick = false, over = false}   # bot override
var over_max := 7.0
var plate := false
var plate_t := 0.0
var revived := false
var _pulse := 0.0
var _hitby := {}

func _ready() -> void:
	G.player = self; maxhp = Run.maxhp(); hp = maxhp; dashes = Run.dashes(); plate = Run.s.plate > 0; collision_layer = G.L_PLAYER; collision_mask = G.L_WORLD | G.L_FIELD
	floor_snap_length = 0.35; floor_max_angle = deg_to_rad(50); floor_constant_speed = true
	shape = CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = 0.4; c.height = 1.8; shape.shape = c; shape.position.y = 0.9; add_child(shape)
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 1600; cam.position.y = 1.62; add_child(cam); cam.make_current()
	guns = load("res://scripts/weapons.gd").new(); guns.player = self; cam.add_child(guns)
	_rope = MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.035; cy.bottom_radius = 0.035; cy.height = 1; var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1.6, 0.5, 2.0); cy.material = m; _rope.mesh = cy; _rope.top_level = true; _rope.visible = false; add_child(_rope)

func center() -> Vector3: return global_position + Vector3.UP * 1.1
func eye() -> Vector3: return cam.global_position
func look() -> Vector3: return -cam.global_basis.z
func height() -> float: return _h

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and G.grabbed() and not dead:
		var s: float = G.sens * 0.01 * (guns.zoomk * -0.6 + 1.0)
		yaw -= e.screen_relative.x * s; pitch = clampf(pitch - e.screen_relative.y * s, -1.54, 1.54)

func _in(n: String, just := true) -> bool:
	if G.bot: return input[n] if input.has(n) else false
	if locked or not G.grabbed(): return false
	return Input.is_action_just_pressed(n) if just else Input.is_action_pressed(n)

var _was := Vector3.ZERO
var _slide := Vector3.ZERO
func _physics_process(dt: float) -> void:
	_was = global_position
	if dead: return
	inv = maxf(0, inv - dt); kick_cd -= dt; wall_cd -= dt; coyote -= dt; jbuf -= dt; launch_t -= dt; grap_cd -= dt * (1.0 + 0.35 * Run.s.bungee); _mir -= dt; _upkeep(dt)
	dashes = minf(Run.dashes(), dashes + dt / 1.15)
	if Run.s.plate > 0 and not plate:
		plate_t -= dt; if plate_t <= 0: plate = true; Sfx.play("shield", -4, 1.4); Fx.ring(center(), Run.hero.col, 2.0, 0.4)
	if G.frozen > 0.0:
		G.frozen -= dt; if G.frozen <= 0.0: _thaw()
	if over_t > 0.0:
		over_t -= dt; _ult_tick(dt)
		if over_t <= 0.0: charge = 0.0
	var mv := input.move as Vector2 if G.bot else (Input.get_vector("left", "right", "fwd", "back") if not locked and G.grabbed() else Vector2.ZERO)
	var wish := Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y)
	if wish.length() > 1: wish = wish.normalized()
	if _in("jump"): jbuf = 0.13
	if _in("over") and charge >= 100.0 and over_t <= 0.0: _overdrive()
	if _in("kick") and kick_cd <= 0.0: _kick()
	if rail: _ride(dt); return
	var sp: float = SPEED * Run.speed() * (1.25 if over_t > 0 else 1.0)
	var on := is_on_floor()

	if on:
		coyote = 0.12; jumps = airj(); safe_t -= dt
		if safe_t <= 0.0 and get_floor_normal().y > 0.95 and _solid_ground(): safe = global_position; safe_t = 0.25
		if not _was_floor: _land()
	if not on: _fallv = velocity.y
	_was_floor = on

	# dash
	var free: bool = Run.s.n_od > 0 and over_t > 0.0
	if _in("dash") and (dashes >= 1.0 or free):
		if not free: dashes -= 1.0
		_on_dash(); _hitby.clear(); dash_t = 0.17; dash_dir = wish if wish.length() > 0.1 else -Basis(Vector3.UP, yaw).z
		inv = maxf(inv, 0.26); slamming = false; grap = null; sliding = false
		Sfx.play("dash", -1); fovk = 1.0; Fx.burst(global_position + Vector3.UP, Color(0.4, 0.95, 1), 12, 6, 0.1, 0.3, -dash_dir, 0)
	# slide / slam
	var want_slide := _in("slide", false)
	if _in("slide"):
		if not on and _clearance() > 2.6: slamming = true; slam_from = global_position.y; velocity = Vector3(0, -48, 0); grap = null; Sfx.play("dash", -3, 0.7)
	if want_slide and on and not sliding and not slamming and Vector2(velocity.x, velocity.z).length() > 5.0:
		sliding = true; _hitby.clear(); slide_t = 0.0; var hv := Vector3(velocity.x, 0, velocity.z); slide_v = hv.normalized() * maxf(hv.length() + 5.0, 17.5); Sfx.play("slide", -3)
	if sliding and (not want_slide or slide_v.length() < 6.0 or (not on and coyote < -0.25)) and not _blocked_above(): sliding = false
	_set_height(1.0 if sliding else 1.8, dt)

	# grapple
	if _in("grapple"):
		if grap: grap = null
		else: _grapple()

	if dash_t > 0.0:
		dash_t -= dt; velocity = dash_dir * 36.0; if Run.s.streak > 0: _streak(Run.s.streak, dash_dir)
		if dash_t <= 0.0: velocity = dash_dir * sp * 1.25
		if jbuf > 0.0 and coyote > 0.0: _jump(JUMP); velocity += dash_dir * 6.0; dash_t = 0
	elif grap: _pull(dt)
	elif slamming: velocity = Vector3(wish.x * 6, -50, wish.z * 6)
	else:
		var hv := Vector3(velocity.x, 0, velocity.z)
		if sliding:
			slide_t += dt; slide_v = slide_v.move_toward(Vector3.ZERO, dt * (4.0 if slide_t < 0.35 else 13.0))
			slide_v = slide_v.rotated(Vector3.UP, clampf(slide_v.signed_angle_to(wish, Vector3.UP), -1, 1) * dt * 1.8) if wish.length() > 0.1 and slide_v.length() > 0.1 else slide_v
			if get_floor_normal().dot(slide_v.normalized()) > 0.08: slide_v += slide_v.normalized() * dt * 22
			if slide_v.length() < 7.0 and _blocked_above(): slide_v = (wish if wish.length() > 0.1 else slide_v.normalized()) * 7.0   # crawl out, never stall under a gate
			hv = slide_v; if Run.s.skid > 0: _streak(Run.s.skid, slide_v.normalized() + Vector3.UP * 0.8)
			if randf() < dt * 60: Fx.burst(global_position + Vector3.UP * 0.1, G.rainbow(slide_t * 2), 1, 4, 0.1, 0.3, Vector3.UP)
		elif on and launch_t <= 0.0: hv = hv.lerp(wish * sp, 1.0 - exp(-dt * 13.0))
		elif launch_t <= 0.0:
			var cur := hv.length(); hv += wish * dt * 42.0
			var cap := maxf(sp, cur - dt * 5.0); hv = hv.limit_length(cap)
		velocity.x = hv.x; velocity.z = hv.z
		if launch_t <= 0.0: _wall(dt, wish, on)
		if not on and not wallrunning: velocity.y -= GRAV * dt * (0.82 if velocity.y > 0 and _in("jump", false) else 1.0) * (gravk if launch_t <= 0.0 else 1.0)
		if Run.s.v_glide > 0 and not on and velocity.y < -3.2 and _in("jump", false): velocity.y = lerpf(velocity.y, -3.2, 1.0 - exp(-dt * 12.0))
		if jbuf > 0.0 and launch_t <= 0.0:
			if wallrunning: _walljump()
			elif coyote > 0.0:
				if not (sliding and _blocked_above()):
					_jump(JUMP)
					if sliding: sliding = false; velocity += slide_v.normalized() * 2.5; G.add_style("SLIDE HOP", 3)
			elif jumps > 0:
				jumps -= 1; _jump(JUMP * 0.95); if Run.s.litter > 0: G.shots.fire(global_position, Vector3.DOWN * 12, Run.hero.col, {dmg = 70.0 * Run.s.litter, r = 0.22, life = 4.0, grav = 22.0, boom = 3.4, kind = "goo", hold = 14.0})
				Sfx.play("djump", -3); Fx.ring(global_position, Color(0.5, 0.95, 1), 1.6, 0.3)
				if wish.length() > 0.1:
					var h2 := wish * maxf(Vector2(velocity.x, velocity.z).length(), sp * 0.8); velocity.x = h2.x; velocity.z = h2.z
	move_and_slide()
	if on and not sliding and Vector2(velocity.x, velocity.z).length() > 3:
		_step += dt * Vector2(velocity.x, velocity.z).length()
		if _step > 3.6: _step = 0; Sfx.play("step", -8)
	if global_position.y < floor_y: _fell()

func _solid_ground() -> bool:
	var sp := get_world_3d().direct_space_state
	for o in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + o + Vector3.UP * 0.5, global_position + o + Vector3.DOWN * 0.8, G.L_WORLD))
		if not h or h.collider.has_meta("unsafe"): return false
	return true

func _clearance() -> float:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 60, G.L_WORLD))
	return global_position.y - h.position.y if h else 0.0

func _blocked_above() -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 1.85, G.L_WORLD)).is_empty()

func _set_height(h: float, _dt: float) -> void:
	if absf(h - _h) < 0.01: return
	_h = h; shape.shape.height = h; shape.position.y = h * 0.5

func _jump(v: float) -> void:
	velocity.y = v; jbuf = 0; coyote = 0; wallrunning = false; Sfx.play("jump", -5); floor_snap_length = 0.0
	get_tree().create_timer(0.1).timeout.connect(func(): floor_snap_length = 0.35)

func _land() -> void:
	if slamming:
		slamming = false; velocity = Vector3.ZERO; var hgt := clampf(slam_from - global_position.y, 3, 16); var r: float = (4.0 + hgt * 0.28) * (1.0 + (Run.s.slam - 1.0) * 0.4)
		Sfx.play("slam", 2); Fx.shake(0.6); Fx.ring(global_position + Vector3.UP * 0.15, Color(1, 0.8, 0.2), r * 1.3, 0.45); Fx.confetti(global_position, Color(1, 0.8, 0.2), 20, 10); Fx.splat(global_position, G.RAINBOW[randi() % 7], r * 0.55)
		inv = maxf(inv, 0.3); _dip = 0.4
		var struck := 0
		for e in get_tree().get_nodes_in_group("enemy"):
			var d: float = e.center().distance_to(global_position) - e.radius()
			if d < r: struck += 1; G.shots.damage(e, (40 + hgt * 5) * Run.s.slam, e.center(), (e.center() - global_position).normalized() + Vector3.UP * 1.3, {push = 13.0, tag = "METEOR"})
		if struck > 0 and Run.s.b_dive > 0: heal(struck * Run.s.b_dive)
		if struck > 0 and Run.has("head") and not plate: plate = true; Sfx.play("shield", -2, 1.4)
		if Run.has("comet"): Run.bolts(global_position + Vector3.UP, 6)
		for i in int(Run.s.b_after): _after(global_position, 0.32 * (i + 1), r * (1.25 + 0.25 * i))
	elif _fallv < -9: Sfx.play("land", -5); _dip = clampf(-_fallv * 0.012, 0, 0.3)

func _wall(dt: float, wish: Vector3, on: bool) -> void:
	var was := wallrunning
	if on or wall_cd > 0.0 or wish.length() < 0.2 or sliding: wallrunning = false
	else:
		var sp := get_world_3d().direct_space_state; var o := global_position + Vector3.UP * 1.0; var right := Basis(Vector3.UP, yaw).x; var best = null
		for d in [right, -right] if not wallrunning else [-wall_n]:
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 1.0, G.L_WORLD))
			if h and absf(h.normal.y) < 0.2 and wish.dot(h.normal) < 0.5: best = h; break
		var hs := Vector2(velocity.x, velocity.z).length()
		if best and (wallrunning or (hs > 5.0 and _clearance() > 1.0 or velocity.y < 4 and hs > 5.0 and _clearance() == 0.0)):
			wall_n = best.normal
			if not wallrunning: wallrunning = true; wall_t = 0.0; jumps = airj(); dashes = minf(Run.dashes(), dashes + 0.5); velocity.y = clampf(velocity.y, -1.0, 5.0); Sfx.play("slide", -8, 1.3)
			wall_t += dt
			var along := wall_n.cross(Vector3.UP); if along.dot(wish) < 0: along = -along
			var v := along * maxf(hs, 14.0) - wall_n * 2.0
			velocity.x = v.x; velocity.z = v.z; velocity.y = lerpf(velocity.y, 0.0 if wall_t < 1.6 else -5.0, dt * 5.0)
			if randf() < dt * 40: Fx.burst(global_position - wall_n * 0.4, G.rainbow(wall_t), 1, 4, 0.1, 0.35, wall_n)
		else: wallrunning = false
	if was and not wallrunning: coyote = maxf(coyote, 0.0)

func _walljump() -> void:
	var n := wall_n; wallrunning = false; wall_cd = 0.22; _jump(JUMP * 0.98); velocity += n * 9.0; jumps = airj()

func hop(v: float) -> void:   # jump pads
	slamming = false; grap = null; velocity.y = v; jumps = airj(); dashes = Run.dashes(); floor_snap_length = 0; coyote = 0
	Sfx.play("pad"); fovk = 0.7; get_tree().create_timer(0.15).timeout.connect(func(): floor_snap_length = 0.35)

func launch(target: Vector3, t: float) -> void:
	slamming = false; grap = null; sliding = false; var d := target - global_position
	velocity = Vector3(d.x / t, d.y / t + 0.5 * GRAV * t, d.z / t); launch_t = t; jumps = airj(); floor_snap_length = 0; inv = t
	get_tree().create_timer(0.3).timeout.connect(func(): floor_snap_length = 0.35)
	Sfx.play("explode_big", -2, 1.3); Sfx.play("ring"); Fx.shake(0.8); fovk = 1.5

## Best target near the crosshair.
func aim_target(rng: float, cone: float, group := "enemy"):
	var best = null; var bs := cone; var o := eye(); var l := look()
	for e in get_tree().get_nodes_in_group(group):
		var c: Vector3 = e.center() if e.has_method("center") else e.global_position
		var d := c - o; var dist := d.length()
		if dist > rng or dist < 1.0: continue
		var s := l.dot(d / dist)
		if s > bs:
			var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, c, G.L_WORLD))
			if not h: bs = s; best = e
	return best

const GRAP_CD := 3.0
## What the hook would catch: a glowing anchor first, then an enemy. Windwalk anchors are marked "far".
func hook():
	if grap_cd > 0.0: return null
	var a = aim_target(55, 0.90, "anchor"); if a and not a.has_meta("far") and a.global_position.distance_to(eye()) > 30: a = null
	return a if a else aim_target(20, 0.965)
func _grapple() -> void:
	if G.level.use(): return
	var a = hook()
	if a == null: Sfx.play("empty", -6); return
	grap = a; grap_t = 0.0; grap_cd = GRAP_CD if not a.has_meta("far") else 0.3; slamming = false; sliding = false; jumps = airj(); Sfx.play("grapple"); fovk = 0.6
	var p: Vector3 = a.center() if a.has_method("center") else a.global_position
	Fx.burst(p, Color(1, 0.4, 1), 14, 8); Fx.beam(eye() + Vector3.DOWN * 0.3, p, Color(1, 0.5, 1), 0.1, 0.2)
	if Run.s.bungee > 0 and a.is_in_group("enemy"): G.shots.damage(a, 60 * Run.s.bungee, p, look(), {tag = "HOOKED"})

## Pulls flat and hard, but never slings you skyward: the climb is capped, and so is the exit.
func _pull(dt: float) -> void:
	if not is_instance_valid(grap) or grap.is_queued_for_deletion(): grap = null; return
	grap_t += dt; var en: bool = grap.is_in_group("enemy"); var far: bool = grap.has_meta("far"); var p: Vector3 = grap.center() if grap.has_method("center") else grap.global_position
	var d := p - center(); var l := d.length(); var stop: float = 2.2 + (grap.radius() if en else 0.6); var v := d / l * (38.0 if far else 29.0); if not far: v.y = minf(v.y, 12.0)
	velocity = velocity.lerp(v, 1.0 - exp(-dt * 9.0)); var out := jbuf > 0.0
	if out or l < stop or grap_t > (1.8 if far else 1.1):
		jbuf = 0; grap = null; Fx.ring(p, Color(1, 0.5, 1), 2.5, 0.3); var up := 8.0 if far or out else 5.0
		velocity *= 0.3 if en and not out else 0.72; velocity.y = up if far or out else clampf(velocity.y, 2.0, up)

func ride(c: Curve3D, xf: Transform3D, speed := 30.0) -> void:
	rail = c; rail_xf = xf; rail_o = 0.0; rail_v = speed; sliding = false; grap = null; slamming = false; Sfx.play("ring"); fovk = 1.0

func _ride(dt: float) -> void:
	rail_o += rail_v * dt; var p: Vector3 = rail_xf * rail.sample_baked(rail_o, true); var p2: Vector3 = rail_xf * rail.sample_baked(rail_o + 0.8, true)
	global_position = p + Vector3.UP * 0.25; var dir := (p2 - p).normalized(); velocity = dir * rail_v; fovk = maxf(fovk, 0.55); inv = 0.0
	Sfx.loop("rail", true, -7, 0.9 + rail_v * 0.01)
	Fx.burst(p, G.rainbow(rail_o * 0.03), 1, 6, 0.12, 0.4, -dir)
	var prev: Vector3 = rail_xf * rail.sample_baked(maxf(0, rail_o - 3), true); var side := (p2 - p).normalized().cross((p - prev).normalized()).y
	_roll = lerpf(_roll, clampf(-side * 2.6, -0.35, 0.35), dt * 6)
	if rail_o >= rail.get_baked_length() - 1.0: rail = null; velocity = dir * 20 + Vector3.UP * 8; Sfx.loop("rail", false); launch_t = 0.0; jumps = airj()

func _kick() -> void:
	kick_cd = 0.55; guns.kick_anim(); Sfx.play("dash", -4, 1.5); var o := eye(); var l := look(); var hit := false
	var n: int = G.shots.reflect(o, l) if Run.s.noparry <= 0 else 0
	if n > 0: Sfx.play("shield", 2); Sfx.play("crit", 0); G.hitstop(70); G.add_style("PARRY", 25); Fx.ring(o + l * 1.8, Color(1, 0.9, 0.3), 2.2, 0.3, l); inv = maxf(inv, 0.35); charge = minf(100, charge + 6); if Run.s.parry > 0: G.shots.blast(center() + l * 2.0, 6.5, 70 * Run.s.parry, Color(1, 0.85, 0.3), {tag = ""})
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: Vector3 = e.center() - o
		if d.length() - e.radius() < 3.0 and d.normalized().dot(l) > 0.4:
			hit = true; G.shots.damage(e, 50 * Run.s.kick, e.center() - d.normalized() * e.radius(), l + Vector3.UP * 0.35, {push = 17.0, tag = "PUNTED", kick = true})
	if hit and Run.has("knock"): G.shots.blast(o + l * 2.2, 5.0, 80, Color(1, 0.7, 0.3), {tag = "KNOCKOUT"})
	if hit: Sfx.play("stomp", -2, 1.4); G.hitstop(55); Fx.shake(0.35); velocity -= l * 3

func airj() -> int: return 1 + int(Run.s.jump)
func _streak(dmg: float, dir: Vector3) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if _hitby.has(e) or e.near(center()) >= 1.7: continue
		_hitby[e] = true; var nd: bool = Run.has("needle") and dash_t > 0.0; if nd: dashes = minf(Run.dashes(), dashes + 0.34)
		G.shots.damage(e, dmg * (2.0 if nd else 1.0), e.center(), dir + Vector3.UP * 0.3, {push = 7.0, tag = ""}); Fx.ring(e.center(), Color(0.4, 0.95, 1), 2.5, 0.25, dash_dir)
func _on_dash() -> void:
	if Run.has("light"): Run.boost_t = 1.5
	if Run.s.n_slip > 0: guns.load_part(Run.s.n_slip)
	if Run.s.n_static > 0: Run.strike(center(), 6 if Run.has("storm2") else 3, 35.0 * Run.s.n_static * (2.0 if Run.has("storm2") else 1.0), 12.0, Run.hero.col)
	if Run.s.n_trail > 0: _decoy(global_position + Vector3.UP, 45.0 * Run.s.n_trail)
func _decoy(p: Vector3, d: float) -> void:
	for i in 3: Fx.ring(p + Vector3.UP * (i * 0.5 - 0.6), Run.hero.col, 1.1, 0.5)
	Fx.pillar(p + Vector3.DOWN, Run.hero.col, 0.45, 2.0, 0.55); await get_tree().create_timer(0.55, false, true).timeout
	if is_inside_tree() and not dead: G.shots.blast(p, 3.8, d, Run.hero.col, {tag = ""})
func _after(p: Vector3, t: float, r: float) -> void:
	await get_tree().create_timer(t, false, true).timeout
	if not is_inside_tree() or dead: return
	Fx.ring(p + Vector3.UP * 0.2, Run.hero.col, r * 1.3, 0.4); Fx.shake(0.3); Sfx.at("stomp", p, 2, 1.2)
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: float = e.center().distance_to(p) - e.radius(); if d < r: G.shots.damage(e, 55 * Run.s.slam, e.center(), (e.center() - p).normalized() + Vector3.UP, {push = 9.0, tag = "AFTERSHOCK"})
## Steady upgrade effects, only while something hostile is alive.
func _upkeep(dt: float) -> void:
	_beat += dt; var es := get_tree().get_nodes_in_group("enemy"); if es.is_empty(): return
	if Run.s.regen > 0 and Run.calm_t > 4.0: heal(Run.s.regen * dt)
	if Run.s.hunger > 0 and hp > 20.0 and not god: hp -= Run.s.hunger * dt
	if Run.s.side > 0 and fmod(_beat, 4.0) < dt: Sfx.play("rocket", -8, 1.3); for i in int(Run.s.side): G.shots.fire(center() + Vector3.UP * 0.8, Vector3(randf_range(-1, 1), 1.6, randf_range(-1, 1)).normalized() * 26, G.rainbow(randf()), {dmg = 55.0, r = 0.12, life = 4.0, home = es.pick_random(), turn = 5.0, long = 2.5, boom = 2.6, kind = "rocket"})
	if Run.has("fest") and fmod(_beat, 0.8) < dt:
		Fx.ring(global_position + Vector3.UP * 0.2, G.RAINBOW[int(_beat / 0.8) % 7], 9, 0.4)
		for e in es: if e.near(center()) < 8.0: G.shots.damage(e, 28, e.center(), (e.center() - center()).normalized(), {quiet = true, tag = ""})
	if Run.s.p_left > 0 and fmod(_beat, 3.0) < dt: G.shots.fire(es.pick_random().center() + Vector3.UP * 11, Vector3.DOWN * 16, G.rainbow(randf()), {dmg = 60.0, r = 0.26, weapon = 3, life = 3.0, grav = 20.0, boom = 3.4})
func _thaw() -> void:
	G.frozen = 0.0; Sfx.play("crack", 0, 1.2)
	for e in get_tree().get_nodes_in_group("enemy"): e.freeze(false)
func _ult_tick(dt: float) -> void:
	_pulse -= dt
	match Run.hero.id:
		"brick":
			if _pulse <= 0.0:
				_pulse = 0.75; var f := Vector3(global_position.x, global_position.y - _clearance(), global_position.z); Sfx.play("slam", 3, 0.8); Sfx.play("boom_alt", 0, 0.8); Fx.shake(0.7); G.hud.ripple(); Fx.splat(f, G.RAINBOW[randi() % 7], 6)
				for i in 4: Fx.ring(f + Vector3.UP * (0.2 + i * 0.25), G.RAINBOW[(i + int(over_t * 2)) % 7], 18 - i * 2.5, 0.45 + i * 0.08)
				for e in get_tree().get_nodes_in_group("enemy"):
					if e.near(center()) < 17: G.shots.damage(e, 75, e.center(), (e.center() - center()).normalized() * 0.4 + Vector3.UP, {push = 15.0, tag = ""})
		"pop":
			if _pulse <= 0.0:
				_pulse = 0.11; var es := get_tree().get_nodes_in_group("enemy"); var a := randf() * TAU; var q: Vector3 = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(5, 18)
				if es and randf() < 0.75: q = es[randi() % es.size()].center() + Fx._rv() * 1.5
				G.shots.fire(q + Vector3.UP * 13, Vector3(randf_range(-2, 2), -20, randf_range(-2, 2)), G.rainbow(randf()), {dmg = 46.0, r = 0.26, weapon = 3, life = 3.0, grav = 25.0, boom = 3.2})
func _overdrive() -> void:
	over_max = {nova = 7.0, brick = 4.5, vesper = 4.0, pop = 5.0}[Run.hero.id] + Run.s.n_od + Run.s.v_still; over_t = over_max; _pulse = 0.0; G.hud.card(Run.hero.ult, Run.hero.name)
	if Run.hero.id == "vesper":
		G.frozen = over_t; for e in get_tree().get_nodes_in_group("enemy"): e.freeze(true); Fx.ring(e.center(), Color(0.7, 0.9, 1), 3, 0.5)
	heal(Run.s.curtain); G.hud.toast_t = 99.0; Sfx.play("overdrive", 3); Sfx.say("v_over"); G.slowmo(0.3, 450); G.hud.ripple(); Fx.shake(0.6)
	for i in 5: Fx.ring(global_position + Vector3.UP * (0.2 + i * 0.3), G.RAINBOW[i], 7 + i * 2, 0.5 + i * 0.1)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.center().distance_to(global_position) < 9: G.shots.damage(e, 45, e.center(), (e.center() - global_position).normalized() + Vector3.UP * 0.5, {push = 14.0})
	G.shots.clear(true); guns.refill(1.0)

const LOW := 0.35
func low() -> bool: return hp < maxhp * LOW and not dead
func heal(v: float) -> void: hp = minf(maxhp, hp + v)
func gain(v: float) -> void:
	if over_t <= 0.0:
		var b := charge; charge = minf(100, charge + v * Run.s.od * (1.0 + G.rank * 0.12))
		if b < 100 and charge >= 100: G.hud.toast("%s READY  [Q]" % Run.hero.ult, 2.5); Sfx.play("combo", 0, 1.3)

func hurt(d: float, from: Vector3) -> bool:
	if dead or inv > 0.0 or locked: return false
	if d > 0.0 and Run.s.dodge > 0 and randf() < Run.s.dodge: inv = 0.3; Sfx.play("dash", -6, 1.6); Fx.ring(center(), Color.WHITE, 2.0, 0.25, look()); return false
	if d > 0.0:
		Run.calm_t = 0.0; if Run.s.thorn > 0: Run.pulse.call_deferred(center(), 7.0, 60.0 * Run.s.thorn, Run.hero.col, "")
	if plate and not god:
		if Run.s.b_shrap > 0: G.shots.blast(center(), 7.0, 90 * Run.s.b_shrap, Run.hero.col, {tag = "SHRAPNEL"}, 18)
		plate = false; plate_t = Run.plate_cd(); inv = 0.6; Sfx.play("shield", 3); Fx.shake(0.3); Fx.ring(center(), Color.WHITE, 3, 0.35); G.hud.toast("PLATE BROKEN", 1.2); return true
	if over_t > 0: d *= 0.4
	d *= Run.foe_dmg() * maxf(0.3, 1.0 - Run.s.armor)
	if god: d = 0.0
	if Run.has("mirror") and _mir <= 0.0: _mir = 1.0; Run.bolts(center(), 8, 30.0)
	if shield > 0.0:
		var q := minf(shield, d); shield -= q; d -= q; if d <= 0.0: inv = 0.12; Sfx.play("shield", 0); Fx.shake(0.15); return true
	if G.bot and "--hits" in OS.get_cmdline_user_args(): print("BOT hit %.1f at %.1fs hp=%.0f from=%s pos=%s" % [d, G.time, hp, from, global_position])
	hp -= d; inv = 0.12; Sfx.play("hurt", -1); Fx.shake(0.18 + d * 0.012); G.hud.damaged(d, from); G.style = maxf(0, G.style - d * 1.6)
	if low() and hp + d >= maxhp * LOW: Sfx.say("v_low")
	if hp <= 0.0: _die()
	return true

var _called := -1        # the room in which Close Call was last used
func _die() -> void:
	if Run.s.nearmiss > 0 and _called != Run.depth:
		_called = Run.depth; var ph := Run.has("phoenix"); hp = maxhp * 0.4 if ph else 1.0; inv = 1.6; G.slowmo(0.3, 500); Sfx.play("crack", 3, 0.8); Fx.shake(0.5); G.hud.ripple(); G.hud.toast("PHOENIX" if ph else "CLOSE CALL", 2.0)
		if ph: for e in get_tree().get_nodes_in_group("enemy"): e.burn_t = 4.0; e.burn_d = maxf(e.burn_d, 14.0)
		return
	if Run.s.revive > 0 and not revived:
		revived = true; hp = maxhp * 0.5; inv = 2.5; G.slowmo(0.2, 900); Sfx.play("overdrive", 3); G.hud.ripple(); G.hud.card("SECOND COAT", "NOT DONE YET"); G.shots.clear(true)
		for i in 5: Fx.ring(global_position + Vector3.UP * 0.4, G.RAINBOW[i], 8 + i * 3, 0.5 + i * 0.1)
		return
	dead = true; hp = 0; G.deaths += 1; Sfx.play("explode_big"); Sfx.loop("rail", false); G.slowmo(0.25, 900); rail = null; grap = null; _rope.visible = false; if G.frozen > 0: _thaw()
	G.level.died()

func _fell() -> void:
	if launch_t > 0: return
	if hurt(12, global_position + Vector3.DOWN) and dead: return
	respawn_at(safe); G.hud.wipe(); inv = 1.0

func respawn_at(p: Vector3) -> void:
	global_position = p + Vector3.UP * 0.3; velocity = Vector3.ZERO; slamming = false; grap = null; sliding = false; launch_t = 0; rail = null; _set_height(1.8, 0); reset_physics_interpolation(); Sfx.play("spawn", -4)

func _process(dt: float) -> void:
	var hs := Vector2(velocity.x, velocity.z).length()
	var tr := 0.0
	if wallrunning: tr = 0.24 * signf(wall_n.dot(Basis(Vector3.UP, yaw).x)) * -1.0
	elif not G.bot and not locked: tr = -Input.get_axis("left", "right") * 0.022
	if sliding: tr += 0.06
	if rail == null: _roll = lerpf(_roll, tr, 1.0 - exp(-dt * 10))
	_dip = lerpf(_dip, 0, 1.0 - exp(-dt * 9)); fovk = move_toward(fovk, 0, dt * 2.2)
	if is_on_floor() and not sliding: _bob += dt * hs * 0.85
	var t := Fx.trauma * Fx.trauma if G.shake_on else 0.0; var n := Time.get_ticks_msec() * 0.001
	var sh := Vector3(sin(n * 61) + sin(n * 37), sin(n * 53) + sin(n * 41), sin(n * 47)) * t
	cam.position -= _slide; cam.position.z = 0.0
	cam.position.y = lerpf(cam.position.y, _h - 0.18 - _dip + sin(_bob * 2) * 0.025 * minf(1, hs / 8), 1.0 - exp(-dt * 18)) + sh.y * 0.03
	cam.position.x = cos(_bob) * 0.02 * minf(1, hs / 8) + sh.x * 0.03
	if G.web:   # 60 physics steps in the browser: glide the camera between them
		var off := _was - global_position
		if off.length() < 3.0: _slide = global_basis.inverse() * off * (1.0 - Engine.get_physics_interpolation_fraction())
		else: _slide = Vector3.ZERO
		cam.position += _slide
	cam.rotation = Vector3(pitch + sh.x * 0.02 + guns.kickv, sh.y * 0.02, _roll + sh.z * 0.045); rotation.y = yaw
	var f: float = G.fov + fovk * 12.0 + clampf(hs - 12, 0, 20) * 0.55; f = lerpf(f, 42.0, guns.zoomk)
	cam.fov = lerpf(cam.fov, f, 1.0 - exp(-dt * 14))
	_rope.visible = grap != null and is_instance_valid(grap)
	if _rope.visible:
		var a := cam.global_transform * Vector3(-0.3, -0.35, -0.5); var b: Vector3 = grap.center() if grap.has_method("center") else grap.global_position; var v := b - a
		_rope.global_transform = Transform3D(Fx._along(v.normalized()).scaled_local(Vector3(1, v.length(), 1)), (a + b) * 0.5)
