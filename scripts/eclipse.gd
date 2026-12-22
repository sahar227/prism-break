extends "res://scripts/achromat.gd"
## The other final boss: a black sun straight overhead. Break its four reactors, crack the shell, then chase the core.

func _ready() -> void:
	title = "THE ECLIPSE"; kind = "eclipse"; maxhp = 3000.0 * Run.boss_hp(); hp = maxhp; rad = 2.6; mid = 0.0; col = Color(1, 0.75, 0.4); collision_layer = 0; collision_mask = 0
	setup_model("eclipse", 1.0); home = origin + Vector3(0, 12, 0); global_position = home + Vector3.UP * 90; core = joint("core")
	add_box(Vector3(5.2, 5.2, 5.2), Vector3.ZERO, self, "mask"); core_body = add_box(Vector3(4.4, 4.4, 4.4), Vector3.ZERO, self, "core"); core_body.collision_layer = 0
func center() -> Vector3: return corep if phase >= 3 else global_position
func bar() -> float:
	if phase <= 1:
		var s := 0.0
		for h in hands: if is_instance_valid(h): s += maxf(0, h.hp) / (h.maxhp * 4.0)
		return s
	return clampf(hp / maxhp, 0, 1)
func intro() -> void:
	Sfx.play("roar", 4, 0.5); Fx.shake(0.6); var tw := create_tween(); tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT); tw.tween_property(self, "global_position", home, 3.4)
	for i in 4: var h = load("res://scripts/pylon.gd").new(); h.boss = self; h.position = origin + Vector3(sin(i * TAU / 4 + 0.78), 0, cos(i * TAU / 4 + 0.78)) * 14.0; get_parent().add_child(h); hands.append(h); await get_tree().create_timer(0.35).timeout
	if tw.is_running(): await tw.finished
	phase = 1; active = true; stt = 0; Sfx.play("roar", 2, 0.7); Fx.shake(0.8); G.hud.toast("Four reactors feed it. Break them all", 4); for i in 5: Fx.ring(home, col, 14 + i * 8, 0.8 + i * 0.15)
func _phase2() -> void:
	active = false; _kill_lasers(); G.shots.clear(true); G.hitstop(120); await get_tree().create_timer(0.8).timeout
	Sfx.play("crack", 5); Fx.shake(1); G.hud.ripple(); Fx.explosion(center(), col, 8, true); Fx.confetti(center(), Color.WHITE, 90, 20, 0.4)
	phase = 2; hp = maxhp; core_body.collision_layer = 4; G.hud.toast("THE SHELL IS OPEN - SHOOT THE CORE", 3.0); add_to_group("enemy"); create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(self, "open", 1.0, 1.4); Fx.free_wave(origin, 26)
	await get_tree().create_timer(1.5).timeout; active = true; _go("idle")

func _physics_process(dt: float) -> void:
	tick_flash(dt); t += dt; stt += dt
	var ha := joint("halo"); if ha: ha.rotate_object_local(Vector3.FORWARD, dt * (0.2 + 0.5 * phase))
	var ob := joint("orbit"); if ob: ob.rotate_y(dt * 0.7)
	for i in 4: var sh := joint("shell_" + "abcd"[i]); if sh: sh.position = Vector3(1 if i in [0, 3] else -1, 1 if i < 2 else -1, 0) * open * (1.9 + 0.2 * sin(t * 2 + i))
	if core: core.rotate_y(dt * (1 + phase)); if phase >= 3: core.global_position = corep; core_body.global_position = corep; core.scale = Vector3.ONE * (1.25 + 0.1 * sin(t * 9))
	if phase in [1, 2] and alive:
		var lk: Vector3 = G.player.global_position - global_position; rotation.y = lerp_angle(rotation.y, atan2(-lk.x, -lk.z), dt * 2); global_position = home + Vector3(sin(t * 0.5) * 3, sin(t * 0.9) - 3.5 * open, cos(t * 0.4) * 3)
	if not active or G.player.dead: return
	var o := origin; var pl: Vector3 = G.player.center(); var low := 1.0 - bar()
	if phase == 3 and state != "drop": corep = corep.lerp(o + Vector3(sin(t * 0.8) * 16, 5.5 + 2.5 * sin(t * 1.7), cos(t * 1.1) * 16), 1 - exp(-dt * 2.5)); if randf() < dt * 60: Fx.burst(corep, G.rainbow(t), 1, 8, 0.2, 0.5)
	match state:
		"idle": if stt > (1.2 if phase == 1 else 0.9 - low * 0.4): _next([[], ["lines", "rays", "pull"], ["lines", "pull", "spiral", "lasers", "adds"], ["nova", "drop", "pull", "rain", "lines"]][phase])
		"lines":   # a wall of light walks across the floor, with one gap
			if n == 0: n = 1; lang = atan2(pl.x - o.x, pl.z - o.z) + randf_range(-0.6, 0.6)
			elif stt > 0.3 + (n - 1) * 0.42 and n < 9:
				n += 1; var f := Vector3(sin(lang), 0, cos(lang)); var r := f.cross(Vector3.UP); var z := -30.0 + (n - 2) * 8.0; var gap := randi_range(-3, 3); Sfx.at("ebeam_charge", o, 0, 1.4)
				for i in range(-5, 6): var q := f * z + r * i * 6.0; if absi(i - gap) > 0 and q.length() < 35: _strike(o + q)
			if stt > 4.6: _go("idle")
		"rays":   # each living reactor fires at you in turn
			if stt > 0.5 + n * 0.3 and n < 12:
				n += 1; var h = hands[n % hands.size()]; if is_instance_valid(h): var m: Vector3 = h.center() + Vector3.UP * 1.4; Sfx.at("orb", m, 4, 0.8); Fx.flash(m, col, 0.9, 0.12, false); for i in [-1, 0, 1]: G.shots.eshot(m, (pl - m).rotated(Vector3.UP, i * 0.16), 19, col, 8, 0.4)
			if stt > 4.4: _go("idle")
		"pull":   # drags you under itself, then slams
			var c := center() * Vector3(1, 0, 1) + Vector3.UP * o.y
			if n == 0: n = 1; Sfx.at("blackhole", c, 7, 0.8); G.hud.toast("IT PULLS - GET AWAY FROM THE CENTER", 2.0); Fx.marker(c, Color(1, 0.3, 0.3), 9, 3.0)
			if stt < 3.0:
				var v: Vector3 = c - G.player.global_position; v.y = 0; if v.length() > 1.5 and G.player.dash_t <= 0: G.player.global_position += v.normalized() * dt * 6.0
				if randf() < dt * 50: var a := randf() * TAU; var q := c + Vector3(sin(a), 0.1, cos(a)) * 20; Fx._emit(Fx.sparks, q, (c - q) * 1.6, G.rainbow(randf()) * 2.0, 0.16, 0.6, 0, 0)
			elif n == 1: n = 2; Sfx.at("explode_big", c, 7); Fx.shake(0.9); Fx.explosion(c + Vector3.UP, col, 8, true); G.shots.shockwave(c, col, 36, 18, 14); if Vector2(pl.x - c.x, pl.z - c.z).length() < 9.5 and pl.y - o.y < 9: G.player.hurt(26, c); G.player.velocity.y = 14
			if stt > 4.0: _go("idle")
		"spiral":
			if stt > 0.4 + n * 0.11 and stt < 4.4:
				n += 1; Sfx.at("eshoot", center(), 1, 1.2); for k in 5: var a := n * 0.21 + k * TAU / 5; var m := center(); G.shots.eshot(m, Vector3(sin(a) * 16, o.y + 1.1 - m.y, cos(a) * 16), 17, G.rainbow(n * 0.03).lerp(col, 0.4), 8, 0.4)
			if stt > 5.0: _go("idle")
		"adds":
			if n == 0: n = 1; Sfx.play("roar", -2, 1.0); for i in 4: G.level.spawn(["roller", "skitter", "lobber", "skitter"][i], o + Vector3(sin(i * 1.57) * 20, 0.4, cos(i * 1.57) * 20))
			if stt > 1.5: _go("idle")
		"lasers": _lasers(dt, 2 if low < 0.5 else 3, 6.0)
		"rain":
			if stt > n * 0.15 and stt < 3.2: n += 1; var p: Vector3 = G.player.global_position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)) * float(n % 3 != 0); p.y = o.y; _strike(p)
			if stt > 3.8: _go("idle")
		"nova":
			if stt > 0.3 + n * 0.55 and n < 5:
				n += 1; Sfx.at("explode", corep, 2, 1.4); Fx.ring(corep, col, 6, 0.4); for i in 20: var b := i * TAU / 20 + n * 0.16; G.shots.eshot(corep, Vector3(sin(b), (o.y + 1.2 - corep.y) / 16.0, cos(b)), 16, G.rainbow(i / 20.0), 8, 0.42)
			if stt > 3.3: _go("idle")
		"drop":
			if n == 0: n = 1; lang = 0; set_meta("dp", Vector3(pl.x, o.y + 2.0, pl.z)); Fx.marker(Vector3(pl.x, o.y, pl.z), Color(1, 0.3, 0.3), 5, 0.75)
			elif n == 1:
				corep = corep.lerp(get_meta("dp") + Vector3.UP * 11, 1 - exp(-dt * 7)); if stt > 0.75: n = 2
			elif n == 2:
				corep = corep.move_toward(get_meta("dp"), dt * 80)
				if corep.distance_to(get_meta("dp")) < 0.3: n = 3; stt = 0; Fx.explosion(corep, col, 6, true); Sfx.at("stomp", corep, 9); for i in 2: G.shots.shockwave(corep - Vector3.UP * 2, G.RAINBOW[i * 2], 36, 14 + i * 6, 13); if pl.distance_to(corep) < 5.2: G.player.hurt(22, corep)
			elif stt > 1.4: _go("idle")
