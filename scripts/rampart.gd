extends "res://scripts/foe.gd"
## Mini boss 1. Armoured ram plate in front, exposed core behind. Bait the charge into a wall or pillar to stun it.

signal died
var state := "intro"
var stt := 0.0
var t := 0.0
var n := 0
var dir := Vector3.BACK
var origin := Vector3.ZERO
var arena_r := 34.0
var last := ""
var title := "RAMPART"
var _hit := false

func _ready() -> void:
	kind = "rampart"; maxhp = 2700.0 * Run.boss_hp(); hp = maxhp; rad = 2.3; mid = 2.3; col = Color(1, 0.4, 0.08)
	add_to_group("enemy"); collision_layer = 0; collision_mask = G.L_WORLD | G.L_FIELD
	var cs := CollisionShape3D.new(); var c := CylinderShape3D.new(); c.radius = 2.0; c.height = 3.6; cs.shape = c; cs.position.y = 1.85; add_child(cs)
	setup_model("rampart", 1.15)
	add_box(Vector3(3.6, 2.9, 5.0), Vector3(0, 2.6, 0.1), self, "body"); add_box(Vector3(4.6, 2.9, 0.9), Vector3(0, 2.4, -3.5), self, "plate"); add_box(Vector3(2.0, 2.0, 1.4), Vector3(0, 3.0, 2.75), self, "weak")

func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if not alive or state == "intro": return false
	var tag := ""
	if info.has("collider") and info.collider is Node and info.collider.has_meta("tag"): tag = info.collider.get_meta("tag")
	var fr := -global_basis.z; var from: Vector3 = (G.player.center() - center()).normalized()
	var stunned := state == "stun"; var blocked := false; var crit := false
	if tag == "weak" or (tag == "" and from.dot(fr) < -0.2): d *= 2.4; crit = true
	elif not stunned and (tag == "plate" or from.dot(fr) > 0.75): d *= 0.22; blocked = true
	if stunned: d *= 1.35
	hp -= d; feedback(d, pos, crit, info, blocked)
	if hp <= 0.0: _die()
	return not blocked

func _go(s: String) -> void: state = s; stt = 0.0
func _face(d: Vector3, dt: float, sp: float) -> void: rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1 - exp(-dt * sp))

func _physics_process(dt: float) -> void:
	tick_flash(dt)
	if not alive: return
	t += dt; stt += dt; velocity.y -= 30 * dt
	var d := to_player(); var l := Vector2(d.x, d.z).length(); d.y = 0; d = d.normalized(); var rage := hp < maxhp * 0.5; var hv := Vector3.ZERO
	match state:
		"intro":
			if is_on_floor() and stt > 0.3 and n == 0: n = 1; Sfx.at("stomp", global_position, 10); Fx.shake(1.0); G.shots.shockwave(global_position, col, 30, 20, 0); Fx.explosion(global_position, col, 5, true)
			if stt > 1.3 and n == 1: n = 2; Sfx.play("roar", 2)
			if stt > 2.6: _go("walk")
		"walk":
			_face(d, dt, 3.0); hv = d * (6.5 if rage else 5.0)
			if stt > (0.9 if rage else 1.6):
				var opts := ["charge", "charge", "stomp", "barrage"]; opts.erase(last); last = opts[randi() % opts.size()]
				if l < 7: last = "stomp"
				n = 0; _go(last)
		"charge":
			if stt < 0.95:
				_face(d, dt, 7); hv = -d * 2.5; dir = -global_basis.z; _hit = false
				if n == 0: n = 1; Sfx.play("roar", -2, 1.25)
				if randf() < dt * 40: Fx.burst(global_position + Vector3.UP * 0.3 - dir * 2, col, 2, 9, 0.15, 0.4, -dir)
				if fmod(stt, 0.16) < dt: Fx.ring(global_position + dir * (4 + stt * 26) + Vector3.UP * 0.15, col, 2.4, 0.3)
			else:
				if n == 1: n = 2; Sfx.at("explode", global_position, 4)
				hv = dir * (33 if rage else 28); Fx.burst(global_position + Vector3.UP, G.rainbow(t), 2, 8, 0.2, 0.5, -dir); Fx.shake(0.04)
				if not _hit and l < 3.9: _hit = true; if G.player.hurt(26, center()): G.player.velocity += dir * 22 + Vector3.UP * 12; G.player.launch_t = 0.25
				var np := global_position + dir * 4.0; var hitp := false
				for p in get_tree().get_nodes_in_group("breakable"):
					if Vector2(p.global_position.x - np.x, p.global_position.z - np.z).length() < 3.0: G.level.shatter(p); hitp = true
				if hitp or Vector2(np.x - origin.x, np.z - origin.z).length() > arena_r or stt > 3.6:
					_go("stun"); n = 0; Sfx.at("explode_big", np, 6); Fx.shake(0.9); G.hitstop(60); Fx.explosion(np + Vector3.UP * 2, col, 4); G.hud.toast("STUNNED - HIT THE CORE ON ITS BACK", 2.0); velocity = -dir * 6
		"stun":
			model.rotation.z = sin(t * 9) * 0.05; model.rotation.x = lerpf(model.rotation.x, 0.12, dt * 6)
			if randf() < dt * 25: Fx.burst(center() + Fx._rv() * 1.8, Color(1, 1, 0.5), 3, 6, 0.1, 0.3)
			hv = Vector3.ZERO
			if stt > 4.0: model.rotation = Vector3.ZERO; _go("walk"); Sfx.at("roar", global_position, 0, 1.1)
		"stomp":
			model.rotation.x = 0.35 * minf(1, fmod(stt, 0.85) * 2.2) if n < (3 if rage else 2) else lerpf(model.rotation.x, 0, dt * 10); _face(d, dt, 3)
			if stt > 0.85 * (n + 1) - 0.12 and n < (3 if rage else 2):
				n += 1; model.rotation.x = 0; G.shots.shockwave(global_position, col, 34, 18, 16); Sfx.at("stomp", global_position, 8); Fx.shake(0.55, global_position); Fx.ring(global_position + Vector3.UP * 0.2, col, 7, 0.4)
			if stt > (3.2 if rage else 2.4): model.rotation.x = 0; _go("walk")
		"barrage":
			_face(d, dt, 2)
			if stt > 0.3 + n * 0.13 and n < (18 if rage else 12):
				n += 1; var p: Vector3 = global_transform * Vector3(0.85 * (1 if n % 2 == 0 else -1), 4.4, 2.0); var tg: Vector3 = G.player.global_position + G.player.velocity * Vector3(0.9, 0, 0.9) * randf() + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
				tg.y = origin.y; _mortar(p, tg); Sfx.at("gum", p, 3, 0.7); Fx.flash(p, col, 0.7, 0.12, false)
			if stt > (4.0 if rage else 3.0): _go("walk")
	if state != "intro": velocity.x = lerpf(velocity.x, hv.x, 1 - exp(-dt * 8)); velocity.z = lerpf(velocity.z, hv.z, 1 - exp(-dt * 8))
	move_and_slide()
	var s := Vector2(velocity.x, velocity.z).length()
	for i in 4:
		var j := joint(["leg_a", "leg_b", "leg_c", "leg_d"][i])
		if j: j.rotation.x = sin(t * (3 + s * 0.55) + PI * (i % 2) + (0.6 if i > 1 else 0.0)) * 0.55 * minf(1, s / 4)
	var w := joint("weak"); if w: w.scale = Vector3.ONE * (1.0 + 0.1 * sin(t * (6 if state != "stun" else 20)))

func _mortar(p: Vector3, tg: Vector3) -> void:
	var tm := 1.15; var v := (tg - p) / tm; v.y = (tg.y - p.y) / tm + 0.5 * 22 * tm; Fx.marker(tg, col, 2.4, tm)
	G.shots.fire(p, v, col, {enemy = true, dmg = 0.0, r = 0.34, life = 5.0, grav = 22.0})
	await get_tree().create_timer(tm, false, true).timeout
	if not alive: return
	Fx.explosion(tg + Vector3.UP * 0.3, col, 2.0); Sfx.at("explode", tg, 0, 1.3)
	if G.player.global_position.distance_to(tg) < 2.6: G.player.hurt(13, tg)

func _die() -> void:
	alive = false; hp = 0; G.on_kill("RAMPART", {}); G.add_style("BULLSEYE", 120); G.slowmo(0.22, 1600); Sfx.play("roar", 0, 0.7)
	for i in 14:
		var p := center() + Fx._rv() * 2.2; Fx.explosion(p, G.RAINBOW[i % 7], 2.2); Sfx.at("explode", p, 2, randf_range(0.8, 1.4)); model.rotation = Fx._rv() * 0.06
		await get_tree().create_timer(0.09).timeout
	var c := center(); Fx.explosion(c, col, 9, true); Fx.confetti(c, col, 160, 24, 0.35, true); Sfx.play("explode_big", 4); Fx.shake(1.0)
	for i in 7: Fx.ring(c, G.RAINBOW[i], 9 + i * 3, 0.6 + i * 0.12, Fx._rv() + Vector3.UP); Fx.paint_kill(c + Fx._rv() * 5, G.RAINBOW[i], 5)
	G.level.drop(c, 14); died.emit(); queue_free()
