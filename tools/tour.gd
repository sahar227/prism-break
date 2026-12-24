extends Node
## --tour=DIR : photographs every menu. --rooms=DIR : photographs generated rooms from above. Never touches saved progress (runs with G.bot on).
func shot(p: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(p, 0.88)
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if "--keys" in OS.get_cmdline_user_args(): G.test = true; _keys(); return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tour="): _tour(a.trim_prefix("--tour="))
		if a.begins_with("--cast="): _cast(a.trim_prefix("--cast="))
		if a == "--armory=dps": _dps(0 if "--second" in OS.get_cmdline_user_args() else 1); return
		if a.begins_with("--armory="): _armory(a.trim_prefix("--armory="), 0 if "--second" in OS.get_cmdline_user_args() else 1)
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
## --armory=dps : damage per second of every gun on one big target, reloads included (--second does the other half)
func _dps(half: int) -> void:
	G.level.start_run(0, 5, {type = "test"}); await sec(0.3); G.level._clean(); G.level.zone = "test"; for k in Run.BASE: Run.s[k] = Run.BASE[k]
	var p = G.player; var gn = p.guns; p.god = true; p.respawn_at(G.level.A1 + Vector3(0, 0.3, 24)); p.yaw = 0; p.pitch = 0.02; await sec(0.4)
	for g in gn.DATA.size():
		if g % 2 != half: continue
		gn.give(g); gn.select(g); var e = G.level.spawn("brute", p.global_position + Vector3(0, 0.1, -9)); await till(func(): return e.state != "spawn"); e.freeze(true); e.hp = 1e6; e.maxhp = 1e6; gn.refill(1); gn.altcd = 99.0; await sec(0.2)
		gn.bot_fire = true; await sec(5.5); gn.bot_fire = false; await sec(0.4); print("DPS %-16s %4d" % [gn.DATA[g].name, (1e6 - e.hp) / 5.9]); e.queue_free(); G.shots.clear(); await sec(0.1)
	get_tree().quit()
## --armory=DIR : each arsenal gun at rest, firing and on right click (--second does the other half), plus its cards
func _armory(d: String, half: int) -> void:
	G.level.start_run(half, 5, {type = "test"}); await sec(0.3); G.level._clean(); G.level.room_c = G.level.A3; G.level.room_r = 34; G.level._sky("candy", 0.0); G.level._place(G.level.A3 + Vector3(0, 0.2, 20)); var p = G.player; p.god = true; var gn = p.guns; G.hud.card_t = 0.0; await sec(0.5)
	for g in range(6, gn.DATA.size()):
		if g % 2 != half: continue
		for i in 4: var e = G.level.spawn(["trooper", "skitter", "lobber", "brute"][i], p.global_position + Vector3(i * 3.0 - 4.5, 0.1, -10.0 - i % 2 * 3)); e.atk = 99; e.hp = 4000; e.maxhp = 4000
		gn.give(g); gn.altcd = 0; gn.refill(1); p.yaw = 0; p.pitch = -0.04; p.dash_t = 0; await sec(0.9); await shot(d + "/%02d_a.jpg" % g)
		gn.bot_fire = true; await sec(0.75 if g != 13 else 1.75); await shot(d + "/%02d_b.jpg" % g); gn.bot_fire = false; await sec(0.3)
		gn.bot_alt = true; await sec(0.12); gn.bot_alt = false; await sec({6: 0.35, 11: 2.2, 13: 0.7, 7: 0.75, 8: 0.7}.get(g, 0.8))
		if g == 6: gn.ars._beam(); await sec(0.08)
		await shot(d + "/%02d_c.jpg" % g)
		for x in get_tree().get_nodes_in_group("enemy"): x.queue_free()
		G.shots.clear(); for x in gn.ars.drones: x.t = 0.0
	if half == 1:
		for c in [["gun:6", "gun:7", "gun:8"], ["gun:9", "gun:10", "gun:11"], ["gun:12", "gun:13", "gun:14"], ["duck", "layer", "regen"], ["helper", "parcel", "gli"]]: G.hud.pick("PICK", c); G.hud._cards(); await sec(0.8); await shot(d + "/card_%s.jpg" % c[0].replace(":", "")); G.hud._choose(""); G.hud.menu.visible = false
	else:
		for i in 3: var e = G.level.spawn("trooper", p.global_position + Vector3(i * 2.2 - 2.2, 0.1, -5.5)); e.atk = 99
		await sec(0.8); for e in get_tree().get_nodes_in_group("enemy"): e.quack(9.0)
		await sec(0.5); await shot(d + "/ducks.jpg")
	get_tree().quit()
func _rooms(d: String) -> void:
	G.level.start_run(0, 1); await sec(0.5); var c := Camera3D.new(); c.fov = 62; c.far = 1600; add_child(c)
	for i in 9:
		G.level._clean(); G.level.make_room(); G.level._sky(["morning", "coral", "candy", "dusk", "night"][i % 5], 0.0); Fx.free_wave(G.level.AR, 200); Fx._freed[-1].r = 199.0; G.level.gates(G.level.AR, G.level.room_r)
		c.make_current(); c.look_at_from_position(G.level.AR + Vector3(22, 34, 52), G.level.AR + Vector3(0, 0, -4)); G.hud.view.visible = false; await sec(1.6); await shot(d + "/r%d.jpg" % i)
	get_tree().quit()

## Rules added with fusions, the grapple limits and the slower right clicks.
func _new(shooting: bool) -> void:
	if shooting: await _each_gun(); return
	var p = G.player; var top := 0.0; G.level._clean(); G.level.zone = "test"; G.level._place(G.level.A1 + Vector3(0, 1.7, 12)); await sec(0.3)
	for x in 3: # best case for height: jump, jump, hook straight up, let go with a jump
		p.grap_cd = 0.0; p.respawn_at(G.level.A1 + Vector3(0, 1.7, 9)); p.yaw = 0; p.pitch = 0.65; await sec(0.2); var y0: float = p.global_position.y; p.velocity.y = 13.0; await sec(0.35); p.velocity.y = 12.0; await tap(KEY_E); ok("hook catches an anchor in range", p.grap != null)
		for i in 60: await sec(0.03); top = maxf(top, p.global_position.y - y0); if i == 24: tap(KEY_SPACE)
	ok("grapple no longer slings you sky-high", top < 17.0, "highest %.1f m" % top); ok("grapple has a cooldown", p.grap_cd > 0.0 and p.hook() == null, p.grap_cd)
	p.respawn_at(G.level.A1 + Vector3(0, 0.3, 24)); p.guns.altcd = 0; p.guns.refill(1); btn(2, true); await sec(0.1); btn(2, false); var a: float = p.guns.altcd; Run.s.rate += 2.0; await sec(1.0); Run.s.rate -= 2.0; ok("right click cools down in real seconds, not faster with fire rate", a > 5.0 and absf(a - p.guns.altcd - 1.0) < 0.25, "%.1f then %.1f" % [a, p.guns.altcd])
	var o0: int = Run.order.size(); Run.take("burn"); var tw := Run.order.size(); Run.take("chill"); await sec(0.2); ok("two pieces fuse into one", Run.has("thermal") and "thermal" in Run.order and not "burn" in Run.order and Run.order.size() == tw, Run.order.slice(o0)); ok("fused pieces keep their stats", Run.s.burn > 0 and Run.s.chill > 0)
	await _rules(); await _odds()
func _each_gun() -> void:
	var p = G.player; G.level._clean(); G.level.zone = "test"; p.respawn_at(G.level.A1 + Vector3(0, 0.3, 24)); await sec(0.3)
	for g in range(4, p.guns.DATA.size()):
		p.guns.altcd = 0.0; p.guns.give(g); p.guns.select(g); await sec(0.6); var e = G.level.spawn("brute", p.global_position + Vector3(0, 0.1, -7)); e.atk = 99; await sec(0.3); p.yaw = 0; p.pitch = 0.05; var h: float = e.hp; btn(1, true); await sec(1.2); btn(1, false); await sec(0.5); ok(p.guns.DATA[g].name + " hurts what it hits", not is_instance_valid(e) or e.hp < h - 40, "%.0f of %.0f left" % [e.hp if is_instance_valid(e) else 0.0, h])
		if g == 9: var y = G.level.spawn("brute", p.global_position + Vector3(0, 0.1, -12)); y.atk = 99; await sec(0.6)
		btn(2, true); await sec(0.15); btn(2, false); await sec(0.8); ok(p.guns.DATA[g].name + " right click", p.guns.altcd > 0, p.guns.altcd); for x in get_tree().get_nodes_in_group("enemy"): x.queue_free()
		p.hp = p.maxhp; await sec(0.2)
func _odds() -> void:
	var gn = G.player.guns; gn.select(0); gn.owned.fill(false); gn.owned[0] = true; gn.slots = [0]     # back to a fresh hero
	var seen := {}; var bad := 0
	for i in 400: Run.begin(i % 4); seen[Run.bosses[0]] = true; seen[Run.final_boss] = true; if Run.bosses[0] == Run.bosses[1] or Run.mini_at[0] >= Run.mini_at[1]: bad += 1
	ok("runs draw from all five mini bosses and both finals", seen.size() == 7 and bad == 0, seen.keys())
	var guns := 0; for i in 400: Run.begin(0); for d in 6: if Run.gun_drop(0.04): guns += 1; break
	Run.begin(0); ok("other guns are rare", guns < 130, "%d of 400 runs from fights" % guns)

## The special rules of the guns from arsenal.gd, the silly states, and how varied the cards are.
func _foe(k: String, off: Vector3): var e = G.level.spawn(k, G.player.global_position + off); e.atk = 99; await till(func(): return e.state != "spawn"); return e
func till(f: Callable, most := 6.0) -> void: while not f.call() and most > 0.0: most -= 0.05; await sec(0.05)
func _none() -> void:
	for x in get_tree().get_nodes_in_group("enemy"): x.queue_free()
	for x in G.player.guns.ars.drones: x.t = 0.0
	G.shots.clear(); G.player.hp = G.player.maxhp; await sec(0.2)
func _rules() -> void:
	var p = G.player; var gn = p.guns; var A = gn.ars; for i in range(4, gn.DATA.size()): gn.give(i)
	await _none(); p.respawn_at(G.level.A1 + Vector3(0, 0.3, 24)); p.yaw = 0; p.pitch = 0; p.god = true; await sec(0.4)
	gn.select(6); gn.cd = 0; gn.altcd = 0; gn.refill(1); var e = await _foe("brute", Vector3(0, 0.1, -12)); e.freeze(true); var h: float = e.hp; A._orb(); await sec(0.62); A._beam(); await sec(0.1); ok("Pulsar: shooting the orb implodes it", h - e.hp > 90 and not G.shots.list.any(func(x): return x.kind == "pulse"), "%.0f damage" % (h - e.hp)); await _none()
	e = await _foe("brute", Vector3(0, 0.1, -9)); e.freeze(true); h = e.hp; var w: StaticBody3D = G.level.box(p.global_position + Vector3(0, 2, -5), Vector3(4, 4, 0.5), 1, G.level); await sec(0.1); gn.select(10); A._ghost(); await sec(0.05); ok("Ghostlight shoots through a wall", e.hp < h, h - e.hp); gn.select(6); h = e.hp; A._beam(); await sec(0.05); ok("Pulsar does not", e.hp == h); w.queue_free(); await _none()
	p.god = false; p.shield = 0; p.plate = false; p.inv = 0; gn.select(10); A._glass(); await sec(0.1); h = p.hp; G.shots.eshot(p.center() + Vector3(0, 0, -14), Vector3.BACK, 30, Color.RED, 10); await sec(0.8); ok("Glass Wall stops a bullet", p.hp == h and not G.shots.list.any(func(x): return x.enemy), p.hp); G.shots.clear(); G.shots.eshot(p.center() + Vector3(0, 0, -14), Vector3.BACK, 30, Color.RED, 10); await till(func(): return p.hp < h, 3.0); ok("the same bullet hurts without it", p.hp < h, p.hp); p.god = true
	gn.select(8); A._goo(); p.pitch = -0.5; await sec(0.1); A._goo(); await sec(1.4); var st: Array = G.shots.list.filter(func(x): return x.has("on")); ok("Gloop sticks and waits", st.size() >= 1, st.size()); if st: e = G.level.spawn("trooper", st[0].pos + Vector3(0, 0.1, 0)); e.atk = 99; h = e.hp; await sec(0.8); ok("then bursts under an enemy", not is_instance_valid(e) or e.hp < h)
	await _none(); p.pitch = 0.0; e = await _foe("skitter", Vector3(6, 0.1, -10)); e.hp = 5000; e.maxhp = 5000; gn.select(14); A._toys(); var t := 0.0; while e.hp >= 5000 and t < 5.0: t += 0.1; await sec(0.1)
	ok("a wind-up finds an enemy off to the side", e.hp < 5000, "after %.1f s" % t); await _none()
	e = await _foe("trooper", Vector3(5, 0.1, -9)); e.hp = 5000; A.tags = [{e = e, t = 9.0}]; gn.select(9); e.hits = 0; for i in 20: A._bee(); await sec(0.05)
	await sec(1.0); ok("Beeline darts turn toward the tag", e.hits >= 15, "%d of 20 hit" % e.hits); await _none()
	e = await _foe("trooper", Vector3(0, 0.1, -8)); e.party(1.0); e.atk = 0.0; await sec(0.5); ok("dancing enemies do not attack", e.dance_t > 0 and e.state == "move" and not G.shots.list.any(func(x): return x.enemy)); await sec(0.8); ok("and stop dancing", e.dance_t <= 0 and e.model.rotation == Vector3.ZERO)
	e.quack(1.0); await sec(0.2); h = e.hp; G.shots.damage(e, 5, e.center(), Vector3.UP, {dot = true}); ok("ducks take double damage", e._duck != null and not e.model.visible and absf(h - e.hp - 10) < 0.1, h - e.hp); await sec(1.2); ok("and turn back", e.model.visible and e.duck_t <= 0); await _none()
	e = await _foe("trooper", Vector3(0, 0.1, -8)); gn.select(11); p.pitch = -0.2; A._disco(); await till(func(): return not is_instance_valid(e) or e.dance_t > 0.0); ok("disco ball makes them dance", is_instance_valid(e) and e.dance_t > 0); await _none(); p.god = false
	var balls := 0
	for i in 8: p.pitch = -0.32 + i * 0.03; var was: int = G.shots.balls; A._disco(); await till(func(): return G.shots.balls > was, 2.0); balls += int(G.shots.balls > was)
	p.pitch = 0.0; ok("every disco shell opens, whatever it hits", balls == 8, "%d of 8" % balls)
	gn.select(13); gn.ammo[13] = 10.0; gn.cd = 0; btn(1, true); await sec(0.75); var n: int = A.loaded; gn.select(6); ok("putting the Choir away keeps loaded rockets", n >= 2 and gn.ammo[13] == 10.0 and A.loaded == 0, n); btn(1, false); await sec(0.1)
	await tap(KEY_1); ok("1 picks the first gun you carry", gn.cur == gn.slots[0], gn.slots); await tap(KEY_3); ok("3 picks the third", gn.cur == gn.slots[2])
	var got0: Dictionary = Run.got.duplicate(); p.hp = 30.0; p.inv = 0; p.plate = false; p.shield = 0; Run.s.nearmiss = 1.0; p.hurt(9999, Vector3.ZERO); ok("Close Call survives once", not p.dead and p.hp >= 1.0, p.hp); Run.s.nearmiss = 0.0; p.inv = 0; p.hp = p.maxhp; ok("nothing else was changed", Run.got == got0)
	# variety: two runs in a row should not see the same cards
	for g in 4: gn.give(g)
	var gone := {}; var rep := 0.0; var runs := 60; var last := {}
	for r in runs:
		Run.begin(r % 4); var c := {}
		for d in 14: Run.depth = d; for k in Run.offer(3): c[k] = true; gone[k] = true
		if last: rep += float(c.keys().filter(func(k): return last.has(k)).size()) / c.size()
		last = c
	var pool: int = Run.UP.keys().filter(func(k): return not Run.UP[k].has("pact") and k != "parcel").size(); gone.erase("parcel"); ok("every card can turn up", gone.size() == pool, "%d of %d" % [gone.size(), pool]); ok("most cards differ from the run before", rep / (runs - 1) < 0.45, "%.0f%% repeat" % (100 * rep / (runs - 1)))
	var bad := []; for k in Run.UP: for q in Run.UP[k].add: if not Run.BASE.has(q): bad.append(k)
	for x in Run.FUSE: for q in Run.FUSE[x].need: if not Run.UP.has(q): bad.append(x)
	ok("every upgrade and fusion is wired to a real stat", bad.is_empty(), bad)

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
	if OS.get_cmdline_user_args().has("--rules=guns") or OS.get_cmdline_user_args().has("--rules=special"): G.level.start_run(0, 5, {type = "test"}); await sec(0.5); await _new("--rules=guns" in OS.get_cmdline_user_args()); print("KEYS rules done"); get_tree().quit(); return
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
	Run.shards = 500; G.level.enter({type = "shop"}); await sec(1.6); await at(G.level.stalls[0].p + Vector3(0, 0.2, 1.8)); var n: int = Run.order.size(); await tap(KEY_E); ok("E buys", G.level.stalls[0].sold and Run.shards < 500 and Run.order.size() > n, Run.shards)
	h.pick("PICK AN UPGRADE", ["dmg", "rate", "jump"]); await sec(0.4); ok("cards pause the game", get_tree().paused); await tap(KEY_3); ok("3 picks the third card", h.picked == "jump" and not get_tree().paused)
	await sec(0.4); h.pick("PICK AN UPGRADE", ["dmg", "rate", "crit"]); await sec(0.5); await tap(KEY_ENTER); ok("Enter picks the focused card", h.picked == "dmg", h.picked)
	var d0: int = Run.depth; await at(G.level.doors[0].p + Vector3(0, -2.5, 4)); key(KEY_W, true); await sec(1.0); key(KEY_W, false); ok("walking into a gate enters the next room", Run.depth == d0 + 1, G.level.zone)
	p.charge = 100; await tap(KEY_Q); ok("Q starts the ultimate", p.over_t > 0); p.over_t = 0; p.inv = 0; p.plate = false; p.hurt(9999, Vector3.ZERO); ok("lethal hit kills", p.dead); await sec(2.8); ok("run-end screen", h._res and h.mode == "results", "light +%d" % Run.earned)
	G.test_step = 1; await tap(KEY_ENTER); await sec(3); print("KEYS FAIL  restart did not happen")
