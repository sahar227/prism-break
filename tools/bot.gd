extends Node
## Test autopilot. Flags (after --): --bot --hero=N --depth=N --room=TYPE --until=DEPTH --speed=K --god --snap=DIR --every=SEC --limit=SEC
var acc := 0.0
var every := 0.0
var dir := ""
var n := 0
var until := 99
var speed := 1.0
var swap := 0.0
var t := 0.0
var last := -1
var t0 := 0.0
var limit := 400.0
var god := false
var fps := []
var _z := ""
var _pt := 0.0
var _dc = null
var _low := 999.0
var pacifist := false   # --pacifist: never shoots; --watch: reports anything that stops moving
var watch := false
var all := "--allguns" in OS.get_cmdline_user_args()      # carry every gun
var all_ups := "--allups" in OS.get_cmdline_user_args()   # own one of every upgrade
var _w := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snap="): dir = a.trim_prefix("--snap=")
		if a.begins_with("--every="): every = float(a.trim_prefix("--every="))
		if a.begins_with("--until="): until = int(a.trim_prefix("--until="))
		if a.begins_with("--speed="): speed = float(a.trim_prefix("--speed="))
		if a.begins_with("--limit="): limit = float(a.trim_prefix("--limit="))
		if a == "--god": god = true
		if a == "--pacifist": pacifist = true
		if a == "--watch": watch = true
	if G.bot and G.level and G.player == null and not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--depth=")): G.level.start_run.call_deferred(randi() % 4)

## --bench: stands still and switches one costly feature off at a time, printing the frame time of each
const BENCH := ["base", "res 0.5", "no shadow", "no glow", "no sky", "no post", "no hud", "no towers", "no world", "no enemies", "base"]
var _bi := -2
var _bt := 0.0
var _bn := 0
var _bl := 0
func _bench() -> void:
	var now := Time.get_ticks_usec(); if _bl > 0: _bt += (now - _bl) / 1000.0; _bn += 1
	_bl = now; var lv = G.level; G.player.velocity = Vector3.ZERO
	get_tree().paused = lv.alive_count() > 4
	if not get_tree().paused: _bt = 0.0; _bn = 0; return
	if _bt < 2000.0: return
	if _bi >= 0: print("BENCH %-10s %6.1f ms   draws %d  prims %d  script+physics %.1f ms" % [BENCH[_bi], _bt / _bn, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0])
	_bi += 1; _bt = 0.0; _bn = 0; _bl = 0
	if _bi >= BENCH.size(): print("BENCH done"); bench = false; get_tree().paused = false; return
	var o: String = BENCH[maxi(_bi, 0)]; G.quality = 3; get_viewport().scaling_3d_scale = 0.5 if o == "res 0.5" else 1.0; lv.sun.shadow_enabled = o != "no shadow"; lv.env.glow_enabled = o != "no glow"; lv.env.background_mode = Environment.BG_COLOR if o == "no sky" else Environment.BG_SKY
	G.hud.get_child(0).visible = o != "no post"; G.hud.view.visible = o != "no hud"
	for m in lv.find_children("*", "MeshInstance3D", true, false):
		if o == "no towers" and m.global_position.y < -15: m.visible = false; m.set_meta("bh", 1)
		elif o == "no world" and m.material_override in lv.mats.values(): m.visible = false; m.set_meta("bh", 1)
		elif o == "no enemies" and m.owner == null and m.find_parent("*Enemy*"): m.visible = false; m.set_meta("bh", 1)
		elif m.has_meta("bh"): m.visible = true; m.remove_meta("bh")
var bench := "--bench" in OS.get_cmdline_user_args()
func _process(d: float) -> void:
	if bench and G.player: _bench()
	Engine.time_scale *= speed
	fps.append(Engine.get_frames_per_second())
	if every > 0 and dir != "":
		acc += d / maxf(0.01, Engine.time_scale)
		if acc > every: acc = 0; n += 1; get_viewport().get_texture().get_image().save_jpg("%s/s%02d_%03d.jpg" % [dir, Run.depth, n], 0.85)

func _physics_process(d: float) -> void:
	var p = G.player
	if not G.bot or p == null: return
	t += d; swap -= d; p.god = god
	if all: all = false; for i in p.guns.DATA.size(): p.guns.give(i)
	if all_ups:
		all_ups = false; for k in Run.UP: if Run.UP[k].get("h", Run.hero.id) == Run.hero.id and not Run.UP[k].has("pact") and k != "parcel": Run.take(k)
	if Run.depth != last:
		if last >= 0: print("BOT room %d %s done in %.1fs  hp=%d/%d low=%d kills=%d shards=%d ups=%s" % [last, _z, t - t0, p.hp, p.maxhp, _low, G.kills, Run.shards, Run.got])
		last = Run.depth; _z = "%s %s r%.0f" % [G.level.zone, G.level.arena_name, G.level.room_r]; t0 = t; _low = 999.0
		if last > until: _end("reached"); return
	if G.hud._res: print("BOT over: hero=%s depth=%d zone=%s kills=%d time=%.0f earned=%d best=%s guns=%s" % [Run.hero.id, Run.depth, G.level.zone, G.kills, G.time, Run.earned, G.RANKS[G.best_rank], p.guns.owned]); _end("RESULTS"); return
	if t > limit: print("BOT TIMEOUT depth=%d zone=%s wave=%s alive=%d boss=%s goal=%s pos=%s hp=%d" % [Run.depth, G.level.zone, G.level.wave_txt, G.level.alive_count(), G.level.boss, G.level.goal, p.global_position, p.hp]); _end("timeout"); return
	if G.hud.picking:
		_pt += d
		if _pt > 0.4 and "--nobuild" in OS.get_cmdline_user_args(): _pt = 0.0; G.hud._choose(""); return
		if _pt > 0.4: _pt = 0.0; G.hud._choose(G.level._smart(G.hud._ids))
		return
	_low = minf(_low, p.hp)
	if watch: _watch(d)
	if p.dead: return
	var inp: Dictionary = p.input
	for k in ["jump", "dash", "slide", "grapple", "kick", "over"]: inp[k] = false
	var e = null; var bd := 1e9
	for x in get_tree().get_nodes_in_group("enemy"):
		var dd: float = x.center().distance_to(p.center()) - x.radius()
		if x.has_method("bar") and G.level.boss and x.hp > 0: dd = minf(dd, 12)
		if dd < bd: bd = dd; e = x
	if G.level.boss and G.level.boss.has_method("bar") and G.level.boss.waiting: G.shots.damage(G.level.boss, 1, Vector3.ZERO, Vector3.UP, {})
	var g = G.level.goal; var gn = p.guns
	if G.level.doors:
		if _dc == null or not _dc in G.level.doors: _dc = G.level.doors[randi() % G.level.doors.size()]; for st in G.level.stalls: if Run.shards >= st.cost and not st.sold and (st.id == "heal" or not "--nobuild" in OS.get_cmdline_user_args()): p.global_position = st.p + Vector3(0, 0.3, 1.5); G.level.use()
		g = _dc.p
	if e != null and (g == null or bd < 14):
		var c: Vector3 = e.center() + e.velocity * bd * 0.004 + Vector3(sin(t * 2.3), sin(t * 3.1) * 0.5, cos(t * 1.9)) * 0.5; var v: Vector3 = c - p.eye()
		p.yaw = lerp_angle(p.yaw, atan2(-v.x, -v.z), 1 - exp(-d * 9)); p.pitch = lerpf(p.pitch, atan2(v.y, Vector2(v.x, v.z).length()), 1 - exp(-d * 9))
		gn.bot_fire = p.look().dot(v.normalized()) > 0.97 and not pacifist; gn.bot_alt = fmod(t, 3.0) < 0.1 and gn.cur != 2 and not pacifist
		var ctr: Vector3 = G.level.room_c if not G.level.zone in ["wind", "rail", "arrival"] else Vector3.ZERO
		var mv := Vector2(sin(t * 0.9), -0.6 if bd > 16 else (0.7 if bd < 6 else 0.0))
		var ring: bool = is_instance_valid(G.level.zone_n) and G.level.zone_n != null and not G.level.zone_n.is_queued_for_deletion(); if ring: ctr = G.level.zone_n.global_position
		if ctr != Vector3.ZERO and Vector2(p.global_position.x - ctr.x, p.global_position.z - ctr.z).length() > (5 if ring else (11 if G.level.zone == "ascent" else 22)): var w: Vector3 = Basis(Vector3.UP, -p.yaw) * (ctr - p.global_position); mv = Vector2(w.x, w.z).normalized()
		inp.move = mv; inp.jump = randf() < d * 1.1; inp.dash = randf() < d * 0.5; inp.kick = bd < 2.5 and not pacifist; inp.over = p.charge >= 100 and not pacifist
		if swap <= 0:
			swap = randf_range(2, 4); gn.select(gn.slots.pick_random())
	else:
		gn.bot_fire = false; gn.bot_alt = false; inp.move = Vector2.ZERO
		if g != null and p.rail == null and p.launch_t <= 0:   # noclip walk, about running pace
			var v: Vector3 = g + Vector3.DOWN * 1.4 - p.global_position; p.yaw = lerp_angle(p.yaw, atan2(-v.x, -v.z), d * 5); p.pitch = lerpf(p.pitch, 0, d * 4)
			var far := Vector2(v.x, v.z).length() > 1.2
			p.collision_mask = 0 if far else 9
			if far: p.velocity = Vector3.ZERO; p.global_position += v.normalized() * 9.5 * d
		else: p.collision_mask = 9
	if e != null and (g == null or bd < 14): p.collision_mask = 9

func _end(why: String) -> void:
	fps.sort(); print("BOT END %s total=%.0fs fps median=%d low5=%d" % [why, t, fps[fps.size() / 2], fps[int(fps.size() * 0.05)]]); G.bot = false; get_tree().quit()

func _watch(d: float) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.kind == "pylon": continue   # reactors never move
		var w: Dictionary = _w.get_or_add(e.get_instance_id(), {p = e.global_position, t = 0.0, said = 0.0})
		if not e.global_position.is_finite(): print("BOT STUCK NaN ", e.kind, " ", e.state); get_tree().quit(); return
		w.t += d
		if e.global_position.distance_to(w.p) > 1.2: w.p = e.global_position; w.t = 0.0
		elif w.t > 5.0 + w.said: w.said += 10.0; var pp: Vector3 = G.player.global_position; print("BOT STUCK %s %s state=%s for %.0fs at=%s vel=%s floor=%s player=%s room=%s frozen=%.1f internals=%s" % [e.kind, e.get("mod"), e.state, w.t, (e.global_position - G.level.room_c).snappedf(0.1), e.velocity.snappedf(0.1), e.is_on_floor(), (pp - G.level.room_c).snappedf(0.1), G.level.arena_name, G.frozen, [e.get("n"), e.stt, e.get("pos_"), e.get("vel"), e.alive, e.hp, e.maxhp, e.process_mode, e.is_physics_processing(), e.get("_a"), e.get("_b"), e.get("origin")]])
