extends Node
## --tour=DIR : photographs every menu. --rooms=DIR : photographs generated rooms from above. Never touches saved progress (runs with G.bot on).
func shot(p: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(p, 0.88)
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if "--keys" in OS.get_cmdline_user_args(): G.test = true; _keys(); return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tour="): _tour(a.trim_prefix("--tour="))
		if a.begins_with("--cast="): _cast(a.trim_prefix("--cast="))
		if a.begins_with("--rooms="): _rooms(a.trim_prefix("--rooms="))
func sec(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func _tour(d: String) -> void:
	var h = G.hud; Run.light = 75; Run.runs = 6; Run.best = 7; await sec(1.2); await shot(d + "/m0.jpg")
	for i in 4: h._select(i); await sec(0.9); await shot(d + "/m%d.jpg" % (i + 1))
	h._studio(); await sec(0.5); await shot(d + "/m5.jpg"); h._title(); G.level.start_run(1, 5); await sec(2.5)
	G.player.hp = 30.0; G.player.guns.ammo[1] = 1.0; await sec(1.2); await shot(d + "/lo1.jpg"); G.player.hp = 8.0; G.player.guns.reload(); await sec(0.6); await shot(d + "/lo2.jpg"); G.player.hp = 150.0; G.player.guns.refill(1.0)
	h.pick("PICK AN UPGRADE", ["burn", "shock", "tempo"]); h._cards(); await sec(0.8); await shot(d + "/m6.jpg")
	h._ids = ["gun:0", "gun:2", "gun:3"]; h._cards(); await sec(0.8); await shot(d + "/m7.jpg"); h._choose("gun:2"); h.menu.visible = false
	h._pause_menu(); await sec(0.4); await shot(d + "/m8.jpg"); h.menu.visible = false; h.mode = "play"
	Run.shards = 90; G.level.enter({type = "shop"}); await sec(3.4); await shot(d + "/m9.jpg"); G.player.global_position = G.level.stalls[2].p + Vector3(0, 0.2, 2); G.player.pitch = -0.1; await sec(0.4); await shot(d + "/m10.jpg")
	G.player.global_position = G.level.AR + Vector3(0, 0.3, -15); G.player.pitch = 0.1; await sec(0.6); await shot(d + "/m11.jpg")
	h.pick("BRICK STARTS WITH...", ["b_after", "b_feed", "b_crowd"]); h._cards(); await sec(0.8); await shot(d + "/n1.jpg"); h._choose("b_after"); h.menu.visible = false
	h.pick("SIGN SOMETHING", ["x_blood", "x_paper", "x_star"]); h._cards(); await sec(0.8); await shot(d + "/n2.jpg"); h._choose(""); h.menu.visible = false; h.pick("MAKE A DEAL", ["ev:gamble", "ev:trade", "ev:crate"]); h._cards(); await sec(0.8); await shot(d + "/n3.jpg"); h._choose(""); h.menu.visible = false
	Run.take("burn"); Run.take("chill"); await sec(0.35); await shot(d + "/n4.jpg"); await sec(0.9); await shot(d + "/n5.jpg"); Run.take("crit"); Run.take("popart"); Run.take("b_shrap"); await sec(3.0); h._pause_menu(); await sec(0.4); await shot(d + "/n6.jpg"); h.menu.visible = false; h.mode = "play"
	for g in [4, 5]: G.player.guns.give(g); G.player.guns.select(g); await sec(0.9); G.player.guns.bot_fire = true; await sec(0.5); await shot(d + "/n%d.jpg" % (g + 3)); G.player.guns.bot_fire = false; G.player.guns.bot_alt = true; await sec(0.5); await shot(d + "/n%d.jpg" % (g + 5)); G.player.guns.bot_alt = false; await sec(0.3)
	h.results(false); await sec(0.5); await shot(d + "/m12.jpg"); get_tree().quit()
## --cast=DIR : portraits of the newer enemies and bosses, and the two newer guns
func _cast(d: String) -> void:
	G.level.start_run(1, 5, {type = "test"}); await sec(0.3); G.level._clean(); G.level.room_c = G.level.A3; G.level.room_r = 34; G.level._place(G.level.A3 + Vector3(0, 0.2, 26)); var c := Camera3D.new(); c.fov = 50; c.far = 1600; add_child(c); var o: Vector3 = G.level.A3 + Vector3(0, 0, -12)
	for g in [4, 5]: G.player.guns.give(g); G.player.guns.select(g); await sec(1.0); await shot(d + "/g%d.jpg" % g)
	c.make_current(); G.player.god = true; var ks := ["lobber", "warden", "roller", "wisp"]; for i in 4: var e = G.level.spawn(ks[i], o + Vector3(i * 2.6 - 3.9, 0.1 if i < 3 else 1.6, 0)); e.atk = 99
	c.look_at_from_position(o + Vector3(0, 2.6, 8.5), o + Vector3(0, 1.1, 0)); await sec(0.9); await shot(d + "/e.jpg"); for e in get_tree().get_nodes_in_group("enemy"): e.queue_free()
	for k in ["brood", "whirl", "double"]:
		var b = load("res://scripts/%s.gd" % k).new(); b.origin = G.level.A3; b.position = o + Vector3(0, 0.3, 0); G.level.add_child(b); var z := 5.5 if k == "double" else 12.0; c.look_at_from_position(o + Vector3(z * 0.45, z * 0.42, z), o + Vector3(0, 1.6, 0)); await sec(1.5); await shot(d + "/%s.jpg" % k); b.queue_free()
	get_tree().quit()
func _rooms(d: String) -> void:
	G.level.start_run(0, 1); await sec(0.5); var c := Camera3D.new(); c.fov = 62; c.far = 1600; add_child(c)
	for i in 9:
		G.level._clean(); G.level.make_room(); G.level._sky(["morning", "coral", "candy", "dusk", "night"][i % 5], 0.0); Fx.free_wave(G.level.AR, 200); Fx._freed[-1].r = 199.0; G.level.gates(G.level.AR, G.level.room_r)
		c.make_current(); c.look_at_from_position(G.level.AR + Vector3(22, 34, 52), G.level.AR + Vector3(0, 0, -4)); G.hud.view.visible = false; await sec(1.6); await shot(d + "/r%d.jpg" % i)
	get_tree().quit()

## Rules added with fusions, the grapple limits and the slower right clicks.
func _new() -> void:
	var p = G.player; var top := 0.0; G.level._clean(); G.level.zone = "test"; G.level._place(G.level.A1 + Vector3(0, 1.7, 12)); await sec(0.3)
	for x in 3: # best case for height: jump, jump, hook straight up, let go with a jump
		p.grap_cd = 0.0; p.respawn_at(G.level.A1 + Vector3(0, 1.7, 9)); p.yaw = 0; p.pitch = 0.65; await sec(0.2); var y0: float = p.global_position.y; p.velocity.y = 13.0; await sec(0.35); p.velocity.y = 12.0; await tap(KEY_E); ok("hook catches an anchor in range", p.grap != null)
		for i in 60: await sec(0.03); top = maxf(top, p.global_position.y - y0); if i == 24: tap(KEY_SPACE)
	ok("grapple no longer slings you sky-high", top < 17.0, "highest %.1f m" % top); ok("grapple has a cooldown", p.grap_cd > 0.0 and p.hook() == null, p.grap_cd)
	p.respawn_at(G.level.A1 + Vector3(0, 0.3, 24)); p.guns.altcd = 0; p.guns.refill(1); btn(2, true); await sec(0.1); btn(2, false); var a: float = p.guns.altcd; Run.s.rate += 2.0; await sec(1.0); Run.s.rate -= 2.0; ok("right click cools down in real seconds, not faster with fire rate", a > 5.0 and absf(a - p.guns.altcd - 1.0) < 0.25, "%.1f then %.1f" % [a, p.guns.altcd])
	var o0: int = Run.order.size(); Run.take("burn"); var tw := Run.order.size(); Run.take("chill"); await sec(0.2); ok("two pieces fuse into one", Run.has("thermal") and "thermal" in Run.order and not "burn" in Run.order and Run.order.size() == tw, Run.order.slice(o0)); ok("fused pieces keep their stats", Run.s.burn > 0 and Run.s.chill > 0)
	for g in [4, 5]:
		p.guns.give(g); p.guns.select(g); await sec(0.6); var e = G.level.spawn("brute", p.global_position + Vector3(0, 0.1, -7)); e.atk = 99; await sec(0.3); p.yaw = 0; p.pitch = 0.05; var h: float = e.hp; btn(1, true); await sec(1.2); btn(1, false); ok(p.guns.DATA[g].name + " hurts what it hits", not is_instance_valid(e) or e.hp < h - 40, "%.0f of %.0f left" % [e.hp if is_instance_valid(e) else 0.0, h])
		btn(2, true); await sec(0.15); btn(2, false); await sec(0.8); ok(p.guns.DATA[g].name + " right click", p.guns.altcd > 0, p.guns.altcd); for x in get_tree().get_nodes_in_group("enemy"): x.queue_free()
		p.hp = p.maxhp; await sec(0.2)
	p.guns.select(0); await sec(0.5)
	var seen := {}; var bad := 0
	for i in 400: Run.begin(i % 4); seen[Run.bosses[0]] = true; seen[Run.final_boss] = true; if Run.bosses[0] == Run.bosses[1] or Run.mini_at[0] >= Run.mini_at[1]: bad += 1
	ok("runs draw from all five mini bosses and both finals", seen.size() == 7 and bad == 0, seen.keys())
	var guns := 0; for i in 400: Run.begin(0); for d in 6: if Run.gun_drop(0.04): guns += 1; break
	Run.begin(0); ok("other guns are rare", guns < 130, "%d of 400 runs from fights" % guns)

# ------------------------------------------------------------------ real input events, no autopilot
func key(c: int, on: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = c; e.keycode = c; e.pressed = on; Input.parse_input_event(e)
func tap(c: int, t := 0.08) -> void: key(c, true); await sec(t); key(c, false); await sec(0.05)
func btn(b: int, on: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = on; Input.parse_input_event(e)
func ok(n: String, v: bool, info = "") -> void: print("KEYS %s  %s  %s" % ["pass" if v else "FAIL", n, info])
func music_on() -> bool: return Sfx._mus.values().any(func(m): return m.playing and m.volume_db > -8)
func at(p: Vector3, yaw := 0.0, pitch := 0.0) -> void: G.player.respawn_at(p); G.player.yaw = yaw; G.player.pitch = pitch; G.player.dashes = 3; await sec(0.25)
func _keys() -> void:
	await sec(0.8)
	if G.test_step == 1:
		ok("run again starts a new run", G.player != null and Run.depth <= 1 and not G.hud._res); await sec(0.8); ok("second run also offers a starting upgrade", G.hud.picking); await tap(KEY_1); await sec(0.6); ok("music plays in the second run", music_on(), Sfx._mode); var pk := -200.0; 
		for i in 40: await sec(0.05); pk = maxf(pk, AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Music"), 0))
		ok("music bus is audible", pk > -30, "peak %.1f dB" % pk); get_tree().quit(); return
	var h = G.hud; await tap(KEY_ENTER); ok("Enter on PLAY opens hero select", h.mode == "select"); await sec(0.2); await tap(KEY_ENTER); await sec(0.8)
	var p = G.player; ok("Enter on START RUN starts", p != null); if p == null: get_tree().quit(); return
	await sec(0.6); ok("run opens with a choice of 3 upgrades", h.picking and h._ids.size() == 3 and get_tree().paused, h._ids); ok("first choice is hero-only", h._ids.all(func(k): return Run.UP[k].get("h", "") == Run.hero.id), h._ids); await tap(KEY_2); await sec(0.3); ok("starting upgrade applied", Run.order.size() == 1 and not get_tree().paused, Run.order)
	ok("first run opens in the tutorial", G.level.zone == "arrival"); var a: Vector3 = p.global_position; key(KEY_W, true); await sec(0.7); ok("W moves forward", a.z - p.global_position.z > 5, a.z - p.global_position.z); key(KEY_W, false)
	await at(Vector3(0, 0.3, 5)); await tap(KEY_SPACE); await sec(0.15); var y1: float = p.global_position.y; await tap(KEY_SPACE); await sec(0.25); ok("double jump", p.global_position.y > y1 + 1, "%.1f then %.1f" % [y1, p.global_position.y])
	await at(Vector3(0, 0.3, 8)); await tap(KEY_SHIFT); await sec(0.15); ok("Shift dashes", p.global_position.z < 3.5, p.global_position.z)
	var m := InputEventMouseMotion.new(); m.relative = Vector2(120, 0); m.screen_relative = m.relative; var yw: float = p.yaw; Input.parse_input_event(m); await sec(0.1); ok("mouse turns", absf(p.yaw - yw) > 0.05, p.yaw - yw)
	await at(Vector3(0, 2.3, -42)); key(KEY_W, true); await sec(0.45); key(KEY_CTRL, true); await sec(1.1); ok("slide passes under the gate", p.global_position.z < -57, p.global_position); key(KEY_CTRL, false); key(KEY_W, false)
	btn(1, true); await sec(0.4); btn(1, false); ok("left click fires", G.fired > 2, G.fired); btn(2, true); await sec(0.2); btn(2, false); ok("right click alt fire", p.guns.altcd > 0 or p.guns.ammo[0] < 90, p.guns.ammo[0])
	p.guns.ammo[0] = 20.0; await tap(KEY_R); ok("R starts a reload", p.guns.rel > 0); var f0: int = G.fired; btn(1, true); await sec(0.4); ok("cannot fire while reloading", G.fired == f0); btn(1, false); await sec(1.1); ok("reload fills the magazine", p.guns.ammo[0] == 48.0, p.guns.ammo[0])
	btn(1, true); await sec(4.0); btn(1, false); ok("holding fire empties the magazine and forces a reload", p.guns.rel > 0, "fired %d, ammo %.0f" % [G.fired - f0, p.guns.ammo[0]]); await sec(1.3); p.guns.ammo[0] = 10.0; await sec(1.0); ok("no ammo regeneration", p.guns.ammo[0] == 10.0, p.guns.ammo[0])
	p.hp = 20.0; await sec(0.8); ok("low health warning on", h._low > 0.5, h._low); p.hp = 100.0; await sec(0.8); ok("low health warning off again", h._low == 0.0, h._low)
	await tap(KEY_ESCAPE); ok("Esc pauses", get_tree().paused and h.mode == "pause"); await tap(KEY_ESCAPE); ok("Esc resumes", not get_tree().paused and h.mode == "play")
	G.level.enter({type = "wind"}); await sec(0.8); key(KEY_W, true); await sec(0.62); await tap(KEY_SPACE); key(KEY_A, true); var wr := false; var far := 0.0; for i in 30: await sec(0.05); wr = wr or p.wallrunning; far = minf(far, p.global_position.z)
	ok("wall-run catches", wr, "reached z %.0f" % far); key(KEY_A, false); key(KEY_W, false)
	await at(Vector3(0, 0.3, -177), 0, 0.33); await tap(KEY_E); var g: bool = p.grap != null; await sec(0.8); ok("E grapples the anchor", g and p.global_position.z < -195, p.global_position)
	await _new()
	Run.shards = 500; G.level.enter({type = "shop"}); await sec(1.6); await at(G.level.stalls[0].p + Vector3(0, 0.2, 1.8)); var n: int = Run.order.size(); await tap(KEY_E); ok("E buys", G.level.stalls[0].sold and Run.shards < 500 and Run.order.size() > n, Run.shards)
	h.pick("PICK AN UPGRADE", ["dmg", "rate", "jump"]); await sec(0.4); ok("cards pause the game", get_tree().paused); await tap(KEY_3); ok("3 picks the third card", h.picked == "jump" and not get_tree().paused)
	await sec(0.4); h.pick("PICK AN UPGRADE", ["dmg", "rate", "crit"]); await sec(0.5); await tap(KEY_ENTER); ok("Enter picks the focused card", h.picked == "dmg", h.picked)
	var d0: int = Run.depth; await at(G.level.doors[0].p + Vector3(0, -2.5, 4)); key(KEY_W, true); await sec(1.0); key(KEY_W, false); ok("walking into a gate enters the next room", Run.depth == d0 + 1, G.level.zone)
	p.charge = 100; await tap(KEY_Q); ok("Q starts the ultimate", p.over_t > 0); p.over_t = 0; p.inv = 0; p.plate = false; p.hurt(9999, Vector3.ZERO); ok("lethal hit kills", p.dead); await sec(2.8); ok("run-end screen", h._res and h.mode == "results", "light +%d" % Run.earned)
	G.test_step = 1; await tap(KEY_ENTER); await sec(3); print("KEYS FAIL  restart did not happen")
