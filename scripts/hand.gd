extends "res://scripts/foe.gd"
var boss
var side := 1.0
var state := "idle"
var stt := 0.0
var n := 0
var tp := Vector3.ZERO
var t := 0.0
var _hit := false

func _ready() -> void:
	kind = "hand"; maxhp = 1000.0 * Run.boss_hp(); hp = maxhp; rad = 2.2; mid = 0.0; col = Color(1, 0.85, 0.5); add_to_group("enemy"); collision_layer = 0; collision_mask = 0; t = randf() * 5
	setup_model("hand", 1.5); if side < 0: model.scale.x = -1.5
	add_box(Vector3(4.2, 1.7, 7.5), Vector3(0, 0, -1.2), self, "hand"); add_box(Vector3(2.4, 1.0, 2.4), Vector3(0, 1.0, 0), self, "weak")
func center() -> Vector3: return global_position + global_basis.y.normalized() * 0.7
func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if not alive or not boss.active: return false
	var crit: bool = info.has("collider") and info.collider is Node and info.collider.has_meta("tag") and info.collider.get_meta("tag") == "weak"
	d *= 1.7 if crit else 0.7
	if state == "rest": d *= 1.25
	hp -= d; feedback(d, pos, crit, info)
	if hp <= 0: _die()
	return true
func _die() -> void:
	alive = false; G.on_kill("HAND", {}); G.add_style("HANDS OFF", 80); G.slowmo(0.3, 700); Fx.explosion(center(), G.RAINBOW[2], 7, true); Fx.confetti(center(), col, 90, 18, 0.35, true); Sfx.play("explode_big", 3); G.level.drop(center(), 7)
	for i in 4: Fx.paint_kill(center() + Fx._rv() * 3, G.RAINBOW[randi() % 7], 5)
	remove_from_group("enemy"); boss.hand_down(self); queue_free()
func go(s: String) -> void: state = s; stt = 0; n = 0; _hit = false
func _to(p: Vector3, k: float, dt: float) -> void: global_position = global_position.lerp(p, 1 - exp(-dt * k))
func _rot(b: Basis, dt: float, k := 7.0) -> void: basis = Basis(basis.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), 1 - exp(-dt * k)))
func _curl(v: float, dt: float) -> void:
	for f in ["fing_a", "fing_b", "fing_c", "fing_d", "thumb"]:
		var j := joint(f); if j: j.rotation.x = lerpf(j.rotation.x, -v, 1 - exp(-dt * 10))

func _physics_process(dt: float) -> void:
	tick_flash(dt)
	if not alive: return
	t += dt; stt += dt; var o: Vector3 = boss.origin; var pl: Vector3 = G.player.global_position; var flat := Basis()
	match state:
		"idle": _to(o + Vector3(side * (17 + sin(t) * 1.5), 8 + sin(t * 1.4) * 1.3, -24), 3, dt); _rot(Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, PI), dt, 4); _curl(0.25 + 0.2 * sin(t * 2), dt)
		"slam":
			if n == 0:
				tp = Vector3(pl.x, o.y, pl.z); var fl := Vector2(tp.x - o.x, tp.z - o.z); if fl.length() > 33: fl = fl.normalized() * 33; tp.x = o.x + fl.x; tp.z = o.z + fl.y
				_to(tp + Vector3.UP * 11, 6, dt); _rot(Basis(Vector3.UP, PI), dt); _curl(1.3, dt)
				if stt > 0.75: n = 1; stt = 0; Fx.marker(tp, Color(1, 0.3, 0.3), 5, 0.5)
			elif n == 1:
				_to(tp + Vector3.UP * 13, 8, dt)
				if stt > 0.5:
					n = 2; stt = 0
			else:
				global_position = global_position.move_toward(tp + Vector3.UP * 0.9, dt * 90)
				if global_position.y < o.y + 1.1:
					Sfx.at("stomp", tp, 9); Sfx.at("explode", tp, 3); Fx.shake(0.75, tp); Fx.explosion(tp + Vector3.UP, col, 4.5); G.shots.shockwave(tp, col, 24, 16, 15); Fx.splat(tp, Color(0.95, 0.95, 1), 4.0)
					if pl.distance_to(tp) < 4.6: G.player.hurt(26, tp); G.player.velocity += (pl - tp).normalized() * 16 + Vector3.UP * 9
					go("rest")
		"rest": _curl(0.1, dt); if stt > 1.7: go("idle")
		"sweep":
			if n == 0:
				tp = Vector3(o.x + side * 38, o.y + 1.0, clampf(pl.z, o.z - 24, o.z + 28)); _to(tp, 5, dt); _rot(Basis(Vector3.UP, side * PI / 2), dt); _curl(0.2, dt)
				if stt > 1.0 and not _hit: _hit = true; Sfx.at("ebeam_charge", global_position, 6, 0.8); for i in 8: Fx.ring(Vector3(o.x + side * (30 - i * 8.5), o.y + 0.15, tp.z), Color(1, 0.3, 0.3), 2.8, 0.5 + i * 0.05)
				if stt > 1.6: n = 1; stt = 0; _hit = false; Sfx.at("dash", global_position, 8, 0.6)
			else:
				global_position.x -= side * 46 * dt; Fx.burst(global_position, G.rainbow(t), 2, 8, 0.2, 0.4)
				var d := G.player.center() - global_position as Vector3
				if not _hit and absf(d.x) < 3.4 and absf(d.z) < 2.9 and d.y < 2.0 and d.y > -2: _hit = true; if G.player.hurt(22, global_position): G.player.velocity = Vector3(-side * 24, 12, 0)
				if stt > 1.65: go("idle")
		"fan":
			_to(o + Vector3(side * 13, 6.5, -21), 5, dt); var dv := (G.player.center() - global_position).normalized() as Vector3; _rot(Basis.looking_at(dv.cross(Vector3.UP).cross(dv).normalized(), dv), dt, 8); _curl(-0.15, dt)
			if stt > 0.7 + n * 0.42 and n < 5:
				n += 1; var m := center() + dv * 1.2; Sfx.at("eshoot", m, 5, 0.8); Fx.flash(m, col, 1.2, 0.15, false); for i in range(-3, 4): G.shots.eshot(m, dv.rotated(Vector3.UP, i * 0.11 + (0.055 if n % 2 else 0.0)), 21, Color(1, 0.6, 0.3), 8, 0.36)
			if stt > 3.2: go("idle")
