extends "res://scripts/foe.gd"
## Mini boss 2. A sky serpent whose tail pops off a segment at a time as it takes damage (and it gets faster).

signal died
const SEGS := 15
const GAP := 2.05
var title := "NULL WYRM"
var segs := []
var trail: Array[Vector3] = []
var origin := Vector3.ZERO
var pos_ := Vector3.ZERO
var vel := Vector3(0, 10, 0)
var state := "intro"
var stt := 0.0
var t := 0.0
var n := 0
var ang := 0.0
var target := Vector3.ZERO
var last := ""
var hitcd := 0.0
var dives := 0
var mk := false
var _a := Vector3.ZERO
var _b := Vector3.ZERO

func _ready() -> void:
	kind = "wyrm"; maxhp = 3300.0 * Run.boss_hp(); hp = maxhp; rad = 2.0; mid = 0.0; col = Color(0.1, 1, 0.7); add_to_group("enemy"); collision_layer = 0; collision_mask = 0
	setup_model("wyrm_head", 1.25); add_box(Vector3(3.6, 2.6, 6.0), Vector3(0, 0, 0), self, "head")
	pos_ = global_position
	for i in SEGS:
		var s := Node3D.new(); s.top_level = true; add_child(s); var m := G.model("wyrm_seg"); m.scale = Vector3.ONE * lerpf(1.25, 0.5, float(i) / SEGS); s.add_child(m)
		add_box(Vector3(3.0, 3.0, 2.3) * lerpf(1.2, 0.6, float(i) / SEGS), Vector3.ZERO, s, "seg"); parts.append_array(G.meshes(m)); segs.append(s); s.global_position = pos_ + Vector3.DOWN * i * GAP
	for i in 700: trail.append(pos_ + Vector3.DOWN * i * 0.1)

func center() -> Vector3: return global_position
func near(p: Vector3) -> float:
	var d := maxf(0, global_position.distance_to(p) - 2.2)
	for s in segs: d = minf(d, maxf(0, s.global_position.distance_to(p) - 1.5))
	return d

func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if not alive or state == "intro": return false
	var crit := false
	if info.has("collider") and info.collider is Node and info.collider.has_meta("tag") and info.collider.get_meta("tag") == "head": d *= 1.5; crit = true
	hp -= d; feedback(d, pos, crit, info)
	while segs.size() > int(ceil(SEGS * clampf(hp / maxhp, 0, 1))) and segs.size() > 3: _pop()
	if hp <= 0.0: _die()
	return true

func _pop() -> void:
	var s: Node3D = segs.pop_back(); var p := s.global_position; var c: Color = G.RAINBOW[segs.size() % 7]
	Fx.explosion(p, c, 3.4); Fx.confetti(p, c, 30, 12, 0.28); Fx.paint_kill(p, c, 4.0); Sfx.at("explode", p, 5); G.hitstop(35); G.level.drop(p, 2); G.add_style("TAIL CLIP", 15)
	for m in G.meshes(s): parts.erase(m)
	s.queue_free()

func _go(s: String) -> void: state = s; stt = 0.0; n = 0
func _steer(to: Vector3, sp: float, turn: float, dt: float) -> void:
	vel = vel.lerp((to - pos_).normalized() * sp, 1 - exp(-dt * turn)).normalized() * lerpf(vel.length(), sp, 1 - exp(-dt * 3)); pos_ += vel * dt

func _physics_process(dt: float) -> void:
	tick_flash(dt)
	if not alive: return
	t += dt; stt += dt; hitcd -= dt; var rage := 1.0 + 0.45 * (1.0 - hp / maxhp); var pl: Vector3 = G.player.global_position
	match state:
		"intro":
			ang = stt * 1.1; _steer(origin + Vector3(sin(ang) * 30, 4 + stt * 5, cos(ang) * 30), 30, 3, dt)
			if n == 0 and stt > 1.0: n = 1; Sfx.play("roar", 2, 1.2); Fx.shake(0.5)
			if stt > 3.4: _go("orbit")
		"orbit":
			ang += dt * 0.75 * rage; _steer(origin + Vector3(sin(ang) * 27, 8 + sin(t * 1.3) * 3, cos(ang) * 27), 21 * rage, 3, dt)
			if stt > 0.7 + n * (0.95 / rage):
				n += 1; var m := global_position - global_basis.z * 3.5; Sfx.at("orb", m, 5, 0.8); Fx.flash(m, col, 0.9, 0.15, false)
				for i in range(-2, 3): G.shots.eshot(m, lead(m, 22, 0.5).rotated(Vector3.UP, i * 0.13), 22, col, 8, 0.36)
			if stt > 5.5: _pick()
		"dive":
			# n: 0 plunge beside the arena, 1 wait under the player, 2 erupt
			if n == 0:
				var o := pos_ - origin; o.y = 0; o = o.normalized() * 44 if o.length() > 1 else Vector3.RIGHT * 44; _steer(origin + o + Vector3.DOWN * 22, 40 * rage, 4, dt)
				if pos_.y < origin.y - 12: n = 1; stt = 0
			elif n == 1:
				if stt < 0.5: target = Vector3(pl.x, origin.y, pl.z)
				_steer(target + Vector3.DOWN * 20, 46, 7, dt)
				if stt > 0.5 and not mk: mk = true; Fx.marker(target, col, 4.4, 1.05); Sfx.at("ebeam_charge", target, 5, 0.6)
				if stt > 1.55: n = 2; stt = 0; mk = false; pos_ = target + Vector3.DOWN * 14; vel = Vector3.UP * 44; trail.clear(); for i in 700: trail.append(pos_ + Vector3.DOWN * i * 0.1)
			elif n == 2:
				pos_ += vel * dt
				if pos_.y > origin.y - 0.5: n = 3; Sfx.at("explode_big", target, 6); Fx.explosion(target, col, 4.5, true); G.shots.shockwave(target, col, 20, 15, 14); if Vector2(pl.x - target.x, pl.z - target.z).length() < 4.4 and pl.y - origin.y < 7: G.player.hurt(24, target); G.player.hop(19)
			else:
				_steer(target + Vector3(0, 15, 0) + (origin - target).normalized() * 14, 34, 2.5, dt)
				if stt > 1.1:
					if dives < 1 + int(rage * 1.4 - 0.9): dives += 1; _go("dive")
					else: dives = 0; _go("orbit")
		"strafe":
			if n == 0: var a := randf() * TAU; _a = origin + Vector3(sin(a), 0, cos(a)) * 46 + Vector3.UP * 7; _b = origin * 2 - _a + Vector3.UP * 14; n = 1
			elif n == 1:
				_steer(_a, 38, 5, dt)
				if pos_.distance_to(_a) < 7 or stt > 3:
					n = 2; stt = 0; Sfx.at("roar", pos_, 2, 1.5)
			else:
				var aim_ := _b; aim_.y = origin.y + 3.4; _steer(aim_, 30 * rage, 6, dt); n += 1
				if int(stt * 8.6) != int((stt - dt) * 8.6):
					var r := global_basis.x
					for s in [-1, 1]: G.shots.eshot(pos_, r * s + Vector3.UP * 0.1, 9, col, 8, 0.45, {life = 4.0})
				if stt > 2.7 / rage: _go("orbit")
		"coil":
			ang += dt * 2.2; _steer(origin + Vector3(sin(ang) * 6, 11, cos(ang) * 6), 17, 6, dt)
			if stt > 1.0 + n * 0.085 and stt < 4.6:
				n += 1; Sfx.at("eshoot", pos_, -4, 1.4); var c := origin + Vector3.UP * 9
				for k in 3: var a := n * 0.31 + k * TAU / 3; G.shots.eshot(c, Vector3(sin(a), -0.42 - 0.22 * sin(n * 0.35), cos(a)), 15, G.rainbow(n * 0.02).lerp(col, 0.6), 8, 0.4)
			if stt > 5.0: _go("orbit")
	# lay the body along the head's trail
	var last_ := trail[0]; var dd := pos_.distance_to(last_)
	while dd >= 0.1: last_ = last_.move_toward(pos_, 0.1); trail.push_front(last_); dd -= 0.1
	if trail.size() > 760: trail.resize(700)
	global_position = pos_; if vel.length() > 0.5: basis = _look(vel.normalized())
	for i in segs.size():
		var k := int((3.0 + i * GAP) * 10); var p := trail[mini(k, trail.size() - 1)]; var q := trail[mini(maxi(k - 8, 0), trail.size() - 1)]; segs[i].global_transform = Transform3D(_look((q - p).normalized()) if q.distance_to(p) > 0.05 else Basis(), p)
	var jw := joint("jaw"); if jw: jw.rotation.x = -0.15 - 0.3 * absf(sin(t * 3)) - (0.3 if state == "coil" else 0.0)
	if hitcd <= 0 and state != "intro" and near(G.player.center()) < 0.7: hitcd = 0.7; if G.player.hurt(15, pos_): G.player.velocity += (G.player.center() - pos_).normalized() * 12 + Vector3.UP * 7

func _look(d: Vector3) -> Basis: return Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT)
func _pick() -> void:
	var o := ["dive", "strafe", "coil"]; o.erase(last); last = o[randi() % o.size()]; _go(last)

func _die() -> void:
	alive = false; hp = 0; G.on_kill("NULL WYRM", {}); G.add_style("DE-NULLED", 150); G.slowmo(0.25, 1500); Sfx.play("roar", 2, 0.8); G.shots.clear(true)
	while segs.size() > 0:
		var s: Node3D = segs.pop_back(); var p := s.global_position; var c: Color = G.RAINBOW[segs.size() % 7]; Fx.explosion(p, c, 3.6); Fx.confetti(p, c, 26, 13, 0.3, true); Sfx.at("explode", p, 5, randf_range(0.8, 1.3)); s.queue_free(); await get_tree().create_timer(0.11).timeout
	Fx.explosion(global_position, col, 10, true); Fx.confetti(global_position, col, 160, 26, 0.35, true); Sfx.play("explode_big", 4); Fx.shake(1)
	for i in 7: Fx.ring(global_position, G.RAINBOW[i], 10 + i * 3, 0.6 + i * 0.12, Fx._rv()); Fx.splat(origin + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), G.RAINBOW[i], 6)
	G.level.drop(origin + Vector3.UP * 4, 12); died.emit(); queue_free()
