extends "res://scripts/foe.gd"
## Final boss, three phases: the hands, the open mask, and the naked core (with permanent overdrive for you).

signal died
signal finisher
var title := "THE ACHROMAT"
var origin := Vector3.ZERO
var active := false
var phase := 0
var hands := []
var state := "idle"
var stt := 0.0
var t := 0.0
var n := 0
var last := ""
var core_body: StaticBody3D
var open := 0.0
var home := Vector3.ZERO
var lasers := []
var lang := 0.0
var core: Node3D
var corep := Vector3.ZERO
var waiting := false
var eye_t := 3.0
var phase_hp := 1.0

func _ready() -> void:
	kind = "achromat"; maxhp = 3000.0 * Run.boss_hp(); hp = maxhp; rad = 2.4; mid = 0.0; col = Color(1, 0.95, 0.85); collision_layer = 0; collision_mask = 0
	setup_model("achromat", 1.7); model.rotation.y = 0; home = origin + Vector3(0, 11, -46); global_position = home + Vector3.DOWN * 60
	core = joint("core"); add_box(Vector3(9.0, 14.0, 3.0), Vector3(0, 0, -1.6), self, "mask"); core_body = add_box(Vector3(4.6, 4.6, 4.6), Vector3(0, 0, -0.6), self, "core"); core_body.collision_layer = 0
	basis = Basis(Vector3.UP, PI)

func center() -> Vector3: return corep if phase >= 3 else (global_position + (-global_basis.z) * 2.0)
func near(p: Vector3) -> float: return maxf(0.0, center().distance_to(p) - rad)

func intro() -> void:
	Sfx.play("roar", 4, 0.6); var tw := create_tween(); tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT); tw.tween_property(self, "global_position", home, 3.6); Fx.shake(0.6)
	for s in [-1.0, 1.0]:
		var h = load("res://scripts/hand.gd").new(); h.boss = self; h.side = s; get_parent().add_child(h); h.global_position = origin + Vector3(s * 20, -40, -28); hands.append(h)
	await tw.finished
	phase = 1; active = true; stt = 0; Sfx.play("roar", 2, 0.8); Fx.shake(0.8)
	for i in 5: Fx.ring(home + Vector3.BACK * 4, Color.WHITE, 14 + i * 8, 0.8 + i * 0.15, Vector3.BACK)

func bar() -> float:
	if phase <= 1:
		var s := 0.0
		for h in hands: if is_instance_valid(h): s += maxf(0, h.hp) / (h.maxhp * 2.0)
		return s
	return clampf(hp / maxhp, 0, 1)

func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if waiting: waiting = false; finisher.emit(); return true
	if not alive or not active: return false
	var tag := "core"
	if info.has("collider") and info.collider is Node and info.collider.has_meta("tag"): tag = info.collider.get_meta("tag")
	if phase == 1 or (phase == 2 and tag == "mask" and open < 0.5): feedback(0, pos, false, info, true); return false
	hp -= d; feedback(d, pos, tag == "core", info)
	if hp <= 0.0:
		if phase == 2: _phase3()
		else: _finish()
	return true

func hand_down(h) -> void:
	hands.erase(h)
	if hands.is_empty(): _phase2()

func _go(s: String) -> void: state = s; stt = 0; n = 0

func _phase2() -> void:
	active = false; G.shots.clear(true); G.hitstop(120); await get_tree().create_timer(0.9).timeout
	Sfx.play("crack", 5); Fx.shake(1); G.hud.ripple(); Fx.explosion(center(), G.RAINBOW[6], 8, true); Fx.confetti(center(), Color.WHITE, 90, 20, 0.4)
	phase = 2; hp = maxhp; core_body.collision_layer = 4; G.hud.toast("THE MASK IS OPEN - SHOOT THE CORE", 3.0); add_to_group("enemy")
	var tw := create_tween(); tw.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT); tw.tween_property(self, "open", 1.0, 1.4); Fx.free_wave(origin + Vector3(0, 0, 30), 34)
	await get_tree().create_timer(1.6).timeout; active = true; _go("idle")

func _phase3() -> void:
	active = false; _kill_lasers(); G.shots.clear(true); corep = core.global_position; G.slowmo(0.2, 1500); Sfx.play("crack", 6); Sfx.play("explode_big", 4); Fx.shake(1); G.hud.flash_white(0.6)
	phase = 3; maxhp = 3600 * Run.boss_hp(); hp = maxhp; Fx.explosion(corep, Color.WHITE, 12, true); Fx.confetti(corep, Color.WHITE, 200, 30, 0.45, true); core.top_level = true; core.global_position = corep
	core_body.collision_layer = 0; core_body.top_level = true; mid = 0.0
	var tw := create_tween(); tw.set_parallel(); tw.tween_property(self, "global_position", home + Vector3(0, -70, -30), 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN); tw.tween_property(self, "rotation:z", 0.8, 5.0)
	G.level.finale_color(); await get_tree().create_timer(1.2).timeout
	G.player.charge = 100; G.player._overdrive(); G.player.over_t = 9999; G.player.heal(100); G.hud.toast("THE CITY LENDS YOU ITS COLOR", 3.5)
	await get_tree().create_timer(1.4).timeout; core_body.collision_layer = 4; active = true; _go("idle")

func _finish() -> void:
	active = false; hp = 1; G.shots.clear(true); phase = 4; G.slowmo(0.25, 900); Sfx.play("crack", 5); Fx.explosion(corep, Color.WHITE, 7, true)
	var tw := create_tween(); tw.tween_property(self, "corep", origin + Vector3(0, 4.2, 0), 1.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT); await tw.finished
	waiting = true; G.hud.toast("SHATTER IT", 6.0); await finisher
	alive = false; remove_from_group("enemy"); died.emit()

func boom() -> void:
	Fx.explosion(corep, Color.WHITE, 16, true); Fx.confetti(corep, Color.WHITE, 500, 34, 0.45, true)
	for i in 21: Fx.ring(corep, G.RAINBOW[i % 7], 10 + i * 4, 0.6 + i * 0.09, Fx._rv() + Vector3.UP * 0.6)
	for i in 30: Fx.beam(corep, corep + Fx._rv() * 60, G.RAINBOW[i % 7], 0.5, 1.6)
	core.visible = false; queue_free()

func _kill_lasers() -> void:
	for l in lasers: l.queue_free()
	lasers.clear()

func _physics_process(dt: float) -> void:
	tick_flash(dt); t += dt; stt += dt
	var ha := joint("halo"); if ha: ha.rotate_object_local(Vector3.FORWARD, dt * (0.15 + 0.5 * phase))
	var ml := joint("mask_l"); var mr := joint("mask_r"); if ml and mr: ml.rotation.y = -open * 1.25; mr.rotation.y = open * 1.25; ml.position.x = -2.3 - open * 0.7; mr.position.x = 2.3 + open * 0.7
	if core: core.rotate_y(dt * (1 + phase * 1.5)); if phase >= 3: core.global_position = corep; core_body.global_position = corep; core.scale = Vector3.ONE * (1.9 + 0.15 * sin(t * 9))
	if phase in [1, 2] and alive:
		var look_: Vector3 = G.player.global_position - global_position; rotation.y = lerp_angle(rotation.y, atan2(-look_.x, -look_.z), dt * 2); global_position = home + Vector3(sin(t * 0.5) * 3, sin(t * 0.9) * 1.1, 0)
	if not active or G.player.dead: return
	var o := origin; var pl: Vector3 = G.player.center(); var low := 1.0 - bar()
	if phase == 1:
		eye_t -= dt
		if eye_t < 0: eye_t = 2.6; var m := global_position - global_basis.z * 4 + Vector3.UP * 1.0; Sfx.at("orb", m, 8, 0.7); for i in 3: G.shots.eshot(m + Vector3(i * 2 - 2, 0, 0), (pl - m).rotated(Vector3.UP, (i - 1) * 0.07), 25, Color(1, 0.3, 0.6), 8, 0.42)
		if stt > 1.0 and hands.all(func(h): return h.state == "idle" and h.stt > (0.9 - low * 0.6)):
			stt = 0; var a: Array = ["slam", "sweep", "fan", "both"]; a.erase(last); last = a[randi() % a.size()]
			var h = hands[randi() % hands.size()]
			if last == "both" and hands.size() > 1: hands[0].go("slam"); hands[1].go("fan")
			elif last == "both": h.go("slam")
			else: h.go(last)
	elif phase == 2:
		match state:
			"idle":
				if stt > 1.15 - low * 0.5: _next(["spiral", "lasers", "rain", "adds", "wall"])
			"spiral":
				if stt > 0.4 + n * 0.1:
					n += 1; var m := center() + Vector3.BACK * 2; Sfx.at("eshoot", m, 2, 1.3)
					for k in 4: var a := sin(n * 0.19 + k * 0.3) * 0.75 + (k - 1.5) * 0.3; var d := (pl - m).normalized(); G.shots.eshot(m, Vector3(d.x, d.y + 0.02 * sin(n), d.z).rotated(Vector3.UP, a), 20, G.rainbow(n * 0.03), 8, 0.4)
				if stt > 4.4: _go("idle")
			"rain":
				if stt > n * (0.2 - 0.08 * low) and stt < 4.0:
					n += 1; var p: Vector3 = G.player.global_position + G.player.velocity * Vector3(0.7, 0, 0.7) * float(n % 2) + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)) * float(n % 3 != 0); p.y = o.y; if Vector2(p.x - o.x, p.z - o.z).length() < 35: _strike(p)
				if stt > 5.0: _go("idle")
			"lasers": _lasers(dt, 2 if hp > maxhp * 0.5 else 3, 6.5)
			"adds":
				if n == 0: n = 1; Sfx.play("roar", -2, 1.1); for i in 5: G.level.spawn("skitter" if i < 3 else "wisp", o + Vector3(sin(i * 1.26) * 18, 1.5 if i < 3 else 6.0, cos(i * 1.26) * 18))
				if stt > 1.5: _go("idle")
			"wall":
				if stt > 0.4 + n * 0.95 and n < 4:
					n += 1; var gap := randi_range(-6, 6); Sfx.at("explode", center(), 3, 0.7)
					for i in range(-13, 14):
						if absi(i - gap) > 1: G.shots.eshot(o + Vector3(i * 2.4, 1.2, -34), Vector3.BACK, 17, Color(1, 0.5, 0.8), 10, 0.55); G.shots.eshot(o + Vector3(i * 2.4, 3.0, -34), Vector3.BACK, 17, Color(1, 0.8, 0.4), 10, 0.55)
				if stt > 4.6: _go("idle")
	elif phase == 3:
		var a := t * 0.9; var tg := o + Vector3(sin(a) * 17, 7 + 3 * sin(t * 1.7), cos(a * 1.3) * 17)
		if state != "drop": corep = corep.lerp(tg, 1 - exp(-dt * 2.5))
		if randf() < dt * 60: Fx.burst(corep, G.rainbow(t), 1, 8, 0.2, 0.5)
		match state:
			"idle": if stt > 0.5: _next(["nova", "drop", "lasers", "rain"])
			"nova":
				if stt > 0.3 + n * 0.55 and n < 5:
					n += 1; Sfx.at("explode", corep, 2, 1.4); Fx.ring(corep, Color.WHITE, 6, 0.4)
					for i in 22: var b := i * TAU / 22 + n * 0.14; G.shots.eshot(corep, Vector3(sin(b), (o.y + 1.2 - corep.y) / 16.0, cos(b)), 16, G.rainbow(i / 22.0), 8, 0.42)
				if stt > 3.3: _go("idle")
			"drop":
				if n == 0: set_meta("dp", Vector3(pl.x, o.y + 2.4, pl.z)); n = 1; Fx.marker(Vector3(pl.x, o.y, pl.z), Color(1, 0.3, 0.3), 5, 0.75)
				elif n == 1:
					corep = corep.lerp(get_meta("dp") + Vector3.UP * 12, 1 - exp(-dt * 7))
					if stt > 0.75:
						n = 2
				elif n == 2:
					corep = corep.move_toward(get_meta("dp"), dt * 80)
					if corep.distance_to(get_meta("dp")) < 0.3: n = 3; stt = 0; Fx.explosion(corep, G.RAINBOW[randi() % 7], 6, true); Sfx.at("stomp", corep, 9); for i in 3: G.shots.shockwave(corep - Vector3.UP * 2.4, G.RAINBOW[i * 2], 36, 13 + i * 5, 13); if pl.distance_to(corep) < 5.5: G.player.hurt(24, corep)
				elif stt > 1.3: _go("idle")
			"rain":
				if stt > n * 0.13 and stt < 3.0: n += 1; var p: Vector3 = G.player.global_position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)) * float(n % 3 != 0); p.y = o.y; _strike(p)
				if stt > 3.6: _go("idle")
			"lasers": _lasers(dt, 4, 5.0)

func _next(a: Array) -> void:
	a.erase(last)
	if G.level.alive_count() > 5: a.erase("adds")
	last = a[randi() % a.size()]; _go(last)

func _strike(p: Vector3) -> void:
	Fx.marker(p, Color(1, 0.35, 0.5), 2.6, 0.95); await get_tree().create_timer(0.95).timeout
	if not alive or phase == 4: return
	var c: Color = G.RAINBOW[randi() % 7]; Fx.beam(p + Vector3.UP * 45, p, c, 0.9, 0.3); Fx.flash(p, c, 2.2, 0.3); Fx.ring(p + Vector3.UP * 0.1, c, 3.6, 0.3); Fx.splat(p, c, 1.8); Sfx.at("ebeam", p, 1, 0.8)
	if G.player.global_position.distance_to(p) < 2.7: G.player.hurt(15, p)

## Rotating floor lasers: hop over them, or slide-hop with them.
func _lasers(dt: float, count: int, dur: float) -> void:
	var c := origin + Vector3.UP * 0.75
	if lasers.is_empty():
		Sfx.at("ebeam_charge", c, 8, 0.7); lang = atan2(G.player.global_position.x - origin.x, G.player.global_position.z - origin.z) + PI / count; Fx.pillar(origin, col, 2, 30, 1.2)
		for i in count:
			var m := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 1; cy.bottom_radius = 1; cy.height = 1; cy.radial_segments = 10; cy.material = ShaderMaterial.new(); cy.material.shader = load("res://shaders/beam.gdshader"); m.mesh = cy; m.top_level = true; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); m.set_instance_shader_parameter("col", G.RAINBOW[(i * 2) % 7]); lasers.append(m)
	var arm := stt > 1.1
	if arm: lang += dt * (0.85 + 0.25 * count * 0.5) * minf(1, (stt - 1.1) * 1.5); if n == 0: n = 1; Sfx.at("ebeam", c, 8, 0.6)
	for i in lasers.size():
		var a := lang + i * TAU / lasers.size(); var d := Vector3(sin(a), 0, cos(a)); var e := c + d * 37; lasers[i].global_transform = Transform3D(Fx._along(d).scaled_local(Vector3(0.45 if arm else 0.06, 37, 0.45 if arm else 0.06)), c + d * 18.5)
		if arm:
			if randf() < 0.3: Fx.burst(e, G.RAINBOW[(i * 2) % 7], 1, 8, 0.15, 0.3)
			var p: Vector3 = G.player.global_position; var cl := Geometry3D.get_closest_point_to_segment(p, c, e); if Vector2(cl.x - p.x, cl.z - p.z).length() < 0.75 and p.y < c.y + 0.35: G.player.hurt(14, cl)
	if stt > dur + 1.1: _kill_lasers(); _go("idle")
