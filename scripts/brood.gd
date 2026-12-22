extends "res://scripts/foe.gd"
## Mini boss. A giant spider that pounces, spits and lays. Plated in front; the glowing sac behind takes far more.

signal died
var title := "BROOD QUEEN"
var origin := Vector3.ZERO
var arena_r := 30.0
var state := "intro"
var stt := 0.0
var t := 0.0
var n := 0
var last := ""
var tg := Vector3.ZERO
var from := Vector3.ZERO
var hops := 0
var eggs := []

func _ready() -> void:
	kind = "brood"; maxhp = 2900.0 * Run.boss_hp(); hp = maxhp; rad = 2.4; mid = 2.4; col = Color(1, 0.2, 0.55); add_to_group("enemy"); collision_layer = 0; collision_mask = G.L_WORLD | G.L_FIELD
	var cs := CollisionShape3D.new(); var c := CylinderShape3D.new(); c.radius = 1.7; c.height = 3.0; cs.shape = c; cs.position.y = 1.6; add_child(cs); setup_model("brood", 1.0)
	add_box(Vector3(2.9, 2.0, 3.2), Vector3(0, 2.3, -0.3), self, "body"); add_box(Vector3(1.6, 1.5, 1.8), Vector3(0, 2.2, -2.3), self, "body"); add_box(Vector3(2.8, 2.7, 2.9), Vector3(0, 2.6, 2.6), self, "weak"); add_box(Vector3(7.5, 1.0, 4.4), Vector3(0, 3.1, 0), self, "legs")

func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if not alive or state == "intro": return false
	var tag := ""; if info.get("collider") is Node and info.collider.has_meta("tag"): tag = info.collider.get_meta("tag")
	var crit := tag == "weak"; d *= 1.9 if crit else (0.75 if tag != "" else 1.0)
	if state == "rest": d *= 1.35
	hp -= d; feedback(d, pos, crit, info); if hp <= 0.0: _die()
	return true
func _go(s: String) -> void: state = s; stt = 0.0; n = 0
func _pick() -> void:
	var o := ["leap", "leap", "spit", "lay", "web"]; while last in o: o.erase(last)
	if G.level.alive_count() > 6: o.erase("lay")
	last = o.pick_random(); hops = 1 + int(hp < maxhp * 0.6) + int(hp < maxhp * 0.3); _go(last)
func _clamp(p: Vector3) -> Vector3: var d := p - origin; d.y = 0; return origin + d.limit_length(arena_r - 5.0)

func _physics_process(dt: float) -> void:
	tick_flash(dt); if not alive: return
	t += dt; stt += dt; var d := to_player(); d.y = 0; var l := d.length(); d = d.normalized(); var rage := hp < maxhp * 0.5; var hv := Vector3.ZERO; var turn := 3.0; velocity.y -= 30 * dt
	match state:
		"intro":
			if n == 0 and is_on_floor() and stt > 0.2: n = 1; Sfx.at("stomp", global_position, 9); Fx.shake(0.9); Fx.explosion(global_position, col, 5, true); Sfx.play("roar", 1, 1.5)
			if stt > 2.2: _go("walk")
		"walk":
			hv = d * (7.5 if rage else 6.0) if l > 6 else d.cross(Vector3.UP) * 5
			if l < 4.6 and n == 0: n = 1; Fx.flash(center() + d * 3, col, 1.2, 0.2, false); if G.player.hurt(16, center()): G.player.velocity += d * 14 + Vector3.UP * 8
			if stt > (1.0 if rage else 1.7): _pick()
		"leap":
			if n == 0:
				turn = 9.0; model.position.y = lerpf(model.position.y, -0.7, dt * 9)
				if stt > 0.55: n = 1; stt = 0; model.position.y = 0; from = global_position; tg = _clamp(G.player.global_position + G.player.velocity * Vector3(0.4, 0, 0.4)); tg.y = origin.y; Fx.marker(tg, col, 5.0, 0.85); Sfx.at("roar", global_position, -2, 1.9)
			elif n == 1:
				var k := minf(1.0, stt / 0.85); global_position = from.lerp(tg, k) + Vector3.UP * sin(k * PI) * 11.0; velocity = Vector3.ZERO
				if k >= 1.0:
					n = 2; stt = 0; hops -= 1; Sfx.at("stomp", tg, 9); Sfx.at("explode", tg, 3); Fx.shake(0.8, tg); Fx.explosion(tg + Vector3.UP * 0.4, col, 4.5); G.shots.shockwave(tg, col, 22, 15, 13); if G.player.global_position.distance_to(tg) < 5: G.player.hurt(20, tg)
			elif stt > (0.35 if hops > 0 else 0.6): _go("leap" if hops > 0 else "rest")
		"spit":
			turn = 7.0; if stt > 0.5 + n * 0.42 and n < (6 if rage else 4):
				n += 1; var m := global_transform * Vector3(0, 2.2, -3.6); Sfx.at("orb", m, 5, 0.7); Fx.flash(m, col, 1.0, 0.15, false)
				for i in range(-3, 4): G.shots.eshot(m, lead(m, 19, 0.4).rotated(Vector3.UP, i * 0.15 + (0.07 if n % 2 else 0.0)), 19, col, 8, 0.38)
			if stt > (3.4 if rage else 2.6): _go("walk")
		"web":   # shells land in a ring around you, then on you
			if stt > 0.4 + n * 0.14 and n < (16 if rage else 11):
				n += 1; var a := n * 2.4; var q := _clamp(G.player.global_position + Vector3(sin(a), 0, cos(a)) * (5.5 if n % 3 else 0.0)); G.shots.mortar(global_transform * Vector3(0, 3.8, 3.0), G.level.ground(q), col, 13, 2.6, 1.2); Sfx.at("gum", center(), 2, 0.8)
			if stt > (3.6 if rage else 2.9): _go("walk")
		"lay":
			model.rotation.x = lerpf(model.rotation.x, 0.22, dt * 5)
			if stt > 0.5 + n * 0.3 and n < (5 if rage else 3): n += 1; _egg(_clamp(global_position + global_basis.z * 4.5 + Vector3(randf_range(-5, 5), 0, randf_range(-3, 3))))
			if stt > 2.4: _go("rest")
		"rest": if stt > 1.5: _go("walk")   # catching her breath: 35% more damage
	model.rotation.x = lerpf(model.rotation.x, 0.0, dt * 3)
	if state != "leap" or n == 0:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1 - exp(-dt * turn)); velocity.x = lerpf(velocity.x, hv.x, 1 - exp(-dt * 7)); velocity.z = lerpf(velocity.z, hv.z, 1 - exp(-dt * 7)); move_and_slide()
	if global_position.y < origin.y - 8: global_position = origin + Vector3.UP * 3; velocity = Vector3.ZERO
	var s := Vector2(velocity.x, velocity.z).length(); var air := state == "leap" and n == 1
	for i in 6:
		var j := joint(["leg_a", "leg_b", "leg_c", "leg_d", "leg_e", "leg_f"][i]); var sg := 1.0 if i < 3 else -1.0
		if j: j.rotation.y = sin(t * (4 + s) + PI * (i % 2)) * 0.28 * minf(1, s / 3); j.rotation.z = lerpf(j.rotation.z, sg * (-0.7 if air else maxf(0, cos(t * (4 + s) + PI * (i % 2))) * 0.2 * minf(1, s / 3)), 1 - exp(-dt * 12))
	var w := joint("weak"); if w: w.scale = Vector3.ONE * (1.0 + 0.05 * sin(t * (16 if state == "lay" else 5)))

func _egg(p: Vector3) -> void:
	p = G.level.ground(p); Sfx.at("gum", p, 2, 0.6); var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.55; s.height = 1.3; s.material = G.level.glow(col, 1.2); m.mesh = s; G.level.add_child(m); m.global_position = p + Vector3.UP * 0.6; eggs.append(m); m.scale = Vector3.ONE * 0.1; create_tween().tween_property(m, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT); Fx.marker(p, col, 1.6, 1.8)
	await get_tree().create_timer(1.8, false, true).timeout
	if not is_instance_valid(m): return
	eggs.erase(m); m.queue_free(); if alive: Fx.explosion(p + Vector3.UP * 0.5, col, 1.6); G.level.spawn("skitter", p + Vector3.UP * 0.3)

func _die() -> void:
	alive = false; hp = 0; G.on_kill("BROOD QUEEN", {}); G.add_style("EXTERMINATED", 130); G.slowmo(0.22, 1500); Sfx.play("roar", 0, 1.2); for m in eggs: if is_instance_valid(m): m.queue_free()
	eggs.clear(); for i in 12: Fx.explosion(center() + Fx._rv() * 2.4, G.RAINBOW[i % 7], 2.2); Sfx.at("explode", center(), 2, randf_range(0.8, 1.4)); model.rotation = Fx._rv() * 0.08; await get_tree().create_timer(0.09).timeout
	var c := center(); Fx.explosion(c, col, 9, true); Fx.confetti(c, col, 160, 24, 0.35, true); Sfx.play("explode_big", 4); Fx.shake(1.0); for i in 7: Fx.ring(c, G.RAINBOW[i], 9 + i * 3, 0.6 + i * 0.12, Fx._rv() + Vector3.UP); Fx.paint_kill(c + Fx._rv() * 5, G.RAINBOW[i], 5)
	G.level.drop(c, 8); died.emit(); queue_free()
