extends "res://scripts/foe.gd"
## Mini boss. A bladed spinning top that ricochets around the arena, then gets dizzy. The knob on its crown takes extra.

signal died
var title := "WHIRLIGIG"
var origin := Vector3.ZERO
var arena_r := 34.0
var state := "intro"
var stt := 0.0
var t := 0.0
var n := 0
var last := ""
var dir := Vector3.BACK
var spin := 4.0
var hitcd := 0.0
var bounces := 0
var from := Vector3.ZERO
var tg := Vector3.ZERO

func _ready() -> void:
	kind = "whirl"; maxhp = 2700.0 * Run.boss_hp(); hp = maxhp; rad = 2.2; mid = 2.4; col = Color(1, 0.8, 0.12); add_to_group("enemy"); collision_layer = 0; collision_mask = G.L_WORLD | G.L_FIELD
	var cs := CollisionShape3D.new(); var c := CylinderShape3D.new(); c.radius = 2.0; c.height = 3.2; cs.shape = c; cs.position.y = 1.65; add_child(cs); setup_model("whirl", 1.05)
	add_box(Vector3(4.2, 1.9, 4.2), Vector3(0, 1.8, 0), self, "body"); add_box(Vector3(2.6, 1.5, 2.6), Vector3(0, 3.4, 0), self, "dome"); add_box(Vector3(1.3, 1.3, 1.3), Vector3(0, 4.65, 0), self, "weak")

func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if not alive or state == "intro": return false
	var tag := ""; if info.get("collider") is Node and info.collider.has_meta("tag"): tag = info.collider.get_meta("tag")
	var crit := tag == "weak"; var blocked := tag == "body" and state == "ricochet"; d *= 2.1 if crit else (0.35 if blocked else 1.0)
	if state == "dizzy": d *= 1.5
	hp -= d; feedback(d, pos, crit, info, blocked); if hp <= 0.0: _die()
	return true
func _go(s: String) -> void: state = s; stt = 0.0; n = 0
func _pick() -> void:
	var o := ["ricochet", "ricochet", "sprinkler", "hop"]; while last in o: o.erase(last)
	last = o.pick_random(); _go(last)

func _physics_process(dt: float) -> void:
	tick_flash(dt); if not alive: return
	t += dt; stt += dt; hitcd -= dt; var d := to_player(); d.y = 0; var l := d.length(); d = d.normalized(); var rage := hp < maxhp * 0.5; var hv := Vector3.ZERO; var want := 6.0; velocity.y -= 30 * dt; var tilt := 0.0
	match state:
		"intro":
			want = 22.0; if n == 0 and is_on_floor() and stt > 0.2: n = 1; Sfx.at("stomp", global_position, 9); Fx.shake(0.9); G.shots.shockwave(global_position, col, 28, 18, 0); Fx.explosion(global_position, col, 5, true)
			if stt > 2.2: _go("drift")
		"drift": hv = (d * 0.7 + d.cross(Vector3.UP) * sin(t * 0.8)).normalized() * 6.5; if stt > (0.9 if rage else 1.6): _pick()
		"ricochet":
			want = 30.0
			if n == 0:
				hv = -d * 2; if fmod(stt, 0.14) < dt: Fx.ring(global_position + d * (4 + stt * 26) + Vector3.UP * 0.15, col, 2.6, 0.3)
				if stt < dt * 1.5: Sfx.at("ebeam_charge", center(), 6, 0.8)
				if stt > 1.0: n = 1; stt = 0; dir = d; bounces = 7 if rage else 5; Sfx.at("dash", center(), 8, 0.5)
			else:
				var sp := 31.0 if rage else 26.0; hv = dir * sp; velocity.x = hv.x; velocity.z = hv.z; tilt = 0.16; if randf() < dt * 70: Fx.burst(global_position + Vector3.UP * 0.3, G.rainbow(t), 2, 8, 0.16, 0.4, -dir)
				var np := global_position + dir * 3.0; var out := Vector2(np.x - origin.x, np.z - origin.z).length() > arena_r and dir.dot(np - origin) > 0; var hit := false
				for p in get_tree().get_nodes_in_group("breakable"): if Vector2(p.global_position.x - np.x, p.global_position.z - np.z).length() < 2.6: G.level.shatter(p); hit = true
				if out or hit or is_on_wall() and get_wall_normal().dot(dir) < -0.2:
					bounces -= 1; Sfx.at("explode", np, 4, 1.2); Fx.shake(0.5, np); Fx.ring(np + Vector3.UP * 2, col, 7, 0.35, dir); dir = d.rotated(Vector3.UP, randf_range(-0.45, 0.45)) if bounces % 2 == 0 else (dir.bounce(((origin - global_position) * Vector3(1, 0, 1)).normalized()) if out else -dir.rotated(Vector3.UP, randf_range(-0.7, 0.7)))
					dir.y = 0; dir = dir.normalized(); for i in 10: var a := i * TAU / 10; G.shots.eshot(np + Vector3.UP * 1.0, Vector3(sin(a), 0, cos(a)), 13, col, 8, 0.36)
				if bounces <= 0 or stt > 7: _go("dizzy"); Sfx.at("crack", center(), 4); G.hud.toast("IT'S DIZZY - HIT THE CROWN", 2.0)
		"dizzy":
			want = 1.5; tilt = 0.32; if randf() < dt * 20: Fx.burst(center() + Vector3.UP * 2.5 + Fx._rv(), Color(1, 1, 0.5), 2, 5, 0.12, 0.4)
			if stt > 3.8: _go("drift"); Sfx.at("roar", global_position, 0, 1.6)
		"sprinkler":
			want = 14.0; hv = (origin - global_position) * Vector3(1, 0, 1) * 0.8
			if stt > 0.7 + n * 0.09 and stt < (5.0 if rage else 4.0):
				n += 1; Sfx.at("eshoot", center(), -4, 1.5); var arms := 4 if rage else 3
				for k in arms: var a := n * 0.17 * (1 if n / 22 % 2 == 0 else -1) + k * TAU / arms; G.shots.eshot(global_position + Vector3.UP * 1.1 + Vector3(sin(a), 0, cos(a)) * 2.4, Vector3(sin(a), 0, cos(a)), 13, G.rainbow(n * 0.02).lerp(col, 0.6), 8, 0.38)
			if stt > (5.5 if rage else 4.5): _go("drift")
		"hop":
			want = 18.0
			if n % 2 == 0:
				if stt > 0.35: n += 1; stt = 0; from = global_position; var q: Vector3 = G.player.global_position - origin; q.y = 0; tg = origin + q.limit_length(arena_r - 5); Fx.marker(tg, col, 4.6, 0.8); Sfx.at("gum_bounce", center(), 6, 0.5)
			else:
				var k := minf(1, stt / 0.8); global_position = from.lerp(tg, k) + Vector3.UP * sin(k * PI) * 9; velocity = Vector3.ZERO
				if k >= 1:
					n += 1; stt = 0; Sfx.at("stomp", tg, 9); Fx.shake(0.7, tg); Fx.explosion(tg + Vector3.UP * 0.3, col, 3.6); G.shots.shockwave(tg, col, 26, 17, 13); if n >= (8 if rage else 6): _go("dizzy"); stt = 1.8
	spin = lerpf(spin, want, 1 - exp(-dt * 3)); var sp_ := joint("spin"); if sp_: sp_.rotate_y(spin * dt)
	model.rotation = model.rotation.lerp(Vector3(sin(t * 5) * tilt, 0, cos(t * 5) * tilt), 1 - exp(-dt * 6))
	if state != "hop" or n % 2 == 0:
		if state != "ricochet" or n == 0: velocity.x = lerpf(velocity.x, hv.x, 1 - exp(-dt * 6)); velocity.z = lerpf(velocity.z, hv.z, 1 - exp(-dt * 6))
		move_and_slide()
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1 - exp(-dt * 4)); if global_position.y < origin.y - 8: global_position = origin + Vector3.UP * 3; velocity = Vector3.ZERO
	var v: Vector3 = G.player.global_position - global_position
	if hitcd <= 0 and state not in ["intro", "dizzy"] and Vector2(v.x, v.z).length() < 3.7 and v.y < 3.0 and v.y > -2: hitcd = 0.8; if G.player.hurt(22 if state == "ricochet" else 14, center()): G.player.velocity += Vector3(v.x, 0, v.z).normalized() * 18 + Vector3.UP * 9

func _die() -> void:
	alive = false; hp = 0; G.on_kill("WHIRLIGIG", {}); G.add_style("UNWOUND", 130); G.slowmo(0.22, 1500); Sfx.play("roar", 0, 1.6)
	for i in 14: Fx.explosion(center() + Fx._rv() * 2.4, G.RAINBOW[i % 7], 2.2); Sfx.at("explode", center(), 2, randf_range(0.8, 1.4)); model.rotation = Fx._rv() * 0.3; await get_tree().create_timer(0.08).timeout
	var c := center(); Fx.explosion(c, col, 9, true); Fx.confetti(c, col, 160, 26, 0.35, true); Sfx.play("explode_big", 4); Fx.shake(1.0); for i in 7: Fx.ring(c, G.RAINBOW[i], 9 + i * 3, 0.6 + i * 0.12, Fx._rv() + Vector3.UP); Fx.paint_kill(c + Fx._rv() * 5, G.RAINBOW[i], 5)
	G.level.drop(c, 8); died.emit(); queue_free()
