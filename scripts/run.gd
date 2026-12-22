extends Node
## Everything roguelike: heroes, upgrades, the room plan of the current run, and what carries over between runs.

const HEROES := [
	{id = "nova", name = "NOVA", role = "THE RUNNER", model = "hero_nova", gun = 0, hp = 100.0, speed = 1.08, dash = 3, col = Color("12c8ff"), trim = Color("ff2e7e"), cost = 0,
		passive = "MOMENTUM", pdesc = "Three dashes. Every kill refills half of one.", ult = "OVERDRIVE", udesc = "7 seconds without reloading, plus speed and extra damage."},
	{id = "brick", name = "BRICK", role = "THE WALL OF SOUND", model = "hero_brick", gun = 1, hp = 150.0, speed = 0.94, dash = 2, col = Color("ff7a14"), trim = Color("ffd62e"), cost = 0,
		passive = "PLATING", pdesc = "A plate blocks one hit, then regrows in 9 s. Kicks hit twice as hard.", ult = "EARTHSHAKER", udesc = "Six huge shockwaves throw everything into the air."},
	{id = "vesper", name = "VESPER", role = "THE STILL HAND", model = "hero_vesper", gun = 2, hp = 80.0, speed = 1.04, dash = 2, col = Color("8a3dff"), trim = Color("ff5fe0"), cost = 60,
		passive = "HANG TIME", pdesc = "In the air: 25% more damage and 25% crit chance.", ult = "STILL LIFE", udesc = "Freezes every enemy and bullet for 4 seconds."},
	{id = "pop", name = "POP", role = "THE CANDY CHEMIST", model = "hero_pop", gun = 3, hp = 110.0, speed = 1.0, dash = 2, col = Color("2ee56a"), trim = Color("ff6cc0"), cost = 120,
		passive = "SUGAR RUSH", pdesc = "Blasts are 25% wider. Gumballs burst into two more.", ult = "GUMBALL RAIN", udesc = "5 seconds of gumballs falling on everyone else."}]

const RARITY := ["COMMON", "RARE", "PRISMATIC"]
const RCOL := [Color("38c8ff"), Color("b05cff"), Color("ffb020")]
## add = stat changes. gun = only offered while you own that gun.
const UP := {
	dmg = {n = "LOUD PIGMENT", d = "+15% damage", r = 0, m = 5, i = "star", add = {dmg = 0.15}},
	rate = {n = "QUICK BRUSH", d = "+12% fire rate", r = 0, m = 5, i = "chev", add = {rate = 0.12}},
	ammo = {n = "DEEP WELL", d = "+33% magazine size", r = 0, m = 4, i = "drop", add = {ammo = 0.33}},
	reload = {n = "QUICK HANDS", d = "Reload 25% faster", r = 0, m = 4, i = "chev", add = {reload = 0.25}},
	hp = {n = "THICK COAT", d = "+25 max health, and heal 25", r = 0, m = 5, i = "heart", add = {hp = 25.0}},
	speed = {n = "WET PAINT", d = "+8% move speed", r = 0, m = 4, i = "chev", add = {speed = 0.08}},
	crit = {n = "HIGHLIGHT", d = "+10% crit chance. Crits deal double", r = 0, m = 5, i = "star", add = {crit = 0.10}},
	slam = {n = "HEAVY PIGMENT", d = "Slams hit 60% harder and 25% wider", r = 0, m = 3, i = "boom", add = {slam = 0.6}},
	kick = {n = "STEEL TOE", d = "+80% kick and parry damage", r = 0, m = 3, i = "boom", add = {kick = 0.8}},
	greed = {n = "MAGPIE", d = "+35% shards", r = 0, m = 3, i = "shard", add = {greed = 0.35}},
	mend = {n = "TOUCH-UP", d = "Heal 12 after every room", r = 0, m = 3, i = "heart", add = {mend = 12.0}},
	charge = {n = "SHORT FUSE", d = "Ultimate charges 25% faster", r = 0, m = 4, i = "bolt", add = {od = 0.25}},
	burn = {n = "HOT PINK", d = "Hits can set enemies on fire", r = 0, m = 4, i = "flame", add = {burn = 0.14}},
	chill = {n = "COLD WASH", d = "Hits can slow enemies by half", r = 0, m = 3, i = "drop", add = {chill = 0.16}},
	close = {n = "FINGER PAINT", d = "+25% damage within 9 m", r = 0, m = 3, i = "star", add = {close = 0.25}},
	far = {n = "LONG STROKE", d = "+25% damage beyond 20 m", r = 0, m = 3, i = "star", add = {far = 0.25}},
	armor = {n = "VARNISH", d = "Take 12% less damage", r = 0, m = 4, i = "shield", add = {armor = 0.12}},
	shock = {n = "ELECTRIC BLUE", d = "Hits can arc to three nearby enemies", r = 1, m = 3, i = "bolt", add = {shock = 0.14}},
	jump = {n = "AIRBRUSH", d = "+1 mid-air jump", r = 1, m = 2, i = "chev", add = {jump = 1.0}},
	dash = {n = "SECOND STROKE", d = "+1 dash", r = 1, m = 2, i = "chev", add = {dash = 1.0}},
	streak = {n = "STREAK", d = "Dashing through enemies deals 60", r = 1, m = 3, i = "bolt", add = {streak = 60.0}},
	popart = {n = "POP ART", d = "Kills have a 30% chance to explode", r = 1, m = 3, i = "boom", add = {popart = 0.3}},
	vamp = {n = "RED ABSORPTION", d = "Kills heal 2", r = 1, m = 3, i = "heart", add = {vamp = 2.0}},
	boom = {n = "WIDE SPLASH", d = "Explosions are 25% bigger", r = 1, m = 3, i = "boom", add = {boom = 0.25}},
	air = {n = "SKY WRITING", d = "+30% damage while airborne", r = 1, m = 3, i = "star", add = {air = 0.3}},
	low = {n = "BLEEDING EDGE", d = "+60% damage below 40% health", r = 1, m = 2, i = "heart", add = {low = 0.6}},
	parry = {n = "COLOR THEORY", d = "Parries set off a blast around you", r = 1, m = 2, i = "shield", add = {parry = 1.0}},
	missile = {n = "PAINT SWARM", d = "Every 6th kill fires 6 homing bolts", r = 1, m = 3, i = "bolt", add = {missile = 1.0}},
	pix = {n = "PIXIE: SPLIT TIP", d = "Fires one more bolt per shot", r = 1, m = 2, gun = 0, i = "gun", add = {pix = 1.0}},
	box = {n = "BOOMBOX: MORE BASS", d = "+5 pellets", r = 1, m = 2, gun = 1, i = "gun", add = {box = 1.0}},
	lan = {n = "LANCE: FINE CUT", d = "Charges 35% faster, refracts to 3 more", r = 1, m = 2, gun = 2, i = "gun", add = {lan = 1.0}},
	gum = {n = "GUMBALL: CLUSTER", d = "Gumballs burst into 2 more", r = 1, m = 2, gun = 3, i = "gun", add = {gum = 1.0}},
	revive = {n = "SECOND COAT", d = "Come back once at half health", r = 2, m = 1, i = "heart", add = {revive = 1.0}},
	plate = {n = "GLASS FRAME", d = "A plate blocks one hit every 12 s", r = 2, m = 1, i = "shield", add = {plate = 1.0}},
	glass = {n = "GLASS CANNON", d = "+70% damage, but 30% less max health", r = 2, m = 1, i = "star", add = {dmg = 0.7, hpk = -0.3}},
	wild = {n = "FULL SPECTRUM", d = "Fire, cold and shock all trigger more", r = 2, m = 1, i = "flame", add = {burn = 0.12, chill = 0.12, shock = 0.12}},
	tempo = {n = "FAST FORWARD", d = "+25% fire rate, +12% move speed", r = 2, m = 1, i = "chev", add = {rate = 0.25, speed = 0.12}},
	chain = {n = "CHAIN REACTION", d = "Kills always explode, but smaller", r = 2, m = 1, i = "boom", add = {popart = 1.0, boom = -0.1}}}

const PERKS := [
	{id = "hp", n = "PRIMER", d = "+10 max health", cost = [25, 50, 90]},
	{id = "dmg", n = "RICH INK", d = "+5% damage", cost = [30, 60, 100]},
	{id = "shards", n = "POCKET CHANGE", d = "Start with 25 more shards", cost = [20, 40, 70]},
	{id = "luck", n = "GOOD EYE", d = "Better odds of rare upgrades", cost = [35, 70, 110]},
	{id = "reroll", n = "TURPENTINE", d = "+1 free reroll per run", cost = [30, 60, 100]}]

const BASE := {dmg = 1.0, rate = 1.0, ammo = 1.0, reload = 1.0, hp = 0.0, hpk = 1.0, speed = 1.0, crit = 0.04, slam = 1.0, kick = 1.0, greed = 1.0, mend = 0.0, od = 1.0, burn = 0.0, chill = 0.0, shock = 0.0, close = 0.0, far = 0.0, armor = 0.0,
	jump = 0.0, dash = 0.0, streak = 0.0, popart = 0.0, vamp = 0.0, boom = 1.0, air = 0.0, low = 0.0, parry = 0.0, missile = 0.0, pix = 0.0, box = 0.0, lan = 0.0, gum = 0.0, revive = 0.0, plate = 0.0}
const ROOMS := 10

# saved
var light := 0
var unlocked := ["nova", "brick"]
var perks := {}
var runs := 0
var wins := 0
var best := 0
var last_hero := 0
# this run
var hero: Dictionary = HEROES[0]
var s: Dictionary = BASE.duplicate()
var got := {}
var order := []
var depth := 0
var shards := 0
var rerolls := 0
var bosses := []
var used := {}
var earned := 0
var _mk := 0

func _ready() -> void:
	var c := ConfigFile.new()
	if not G.bot and not "--keys" in OS.get_cmdline_user_args() and c.load("user://progress.cfg") == OK:
		for k in ["light", "unlocked", "perks", "runs", "wins", "best", "last_hero"]: set(k, c.get_value("p", k, get(k)))
func save() -> void:
	if G.bot or G.test: return
	var c := ConfigFile.new()
	for k in ["light", "unlocked", "perks", "runs", "wins", "best", "last_hero"]: c.set_value("p", k, get(k))
	c.save("user://progress.cfg")

func begin(i: int) -> void:
	hero = HEROES[i]; last_hero = i; s = BASE.duplicate(); got = {}; order = []; depth = 0; used = {}; earned = 0; _mk = 0
	shards = 25 * perks.get("shards", 0); rerolls = 1 + int(perks.get("reroll", 0)); s.hp += 10.0 * perks.get("hp", 0); s.dmg += 0.05 * perks.get("dmg", 0)
	bosses = ["rampart", "wyrm"]; bosses.shuffle(); runs += 1; save()
	s.speed *= hero.speed
	match hero.id:
		"brick": s.kick += 1.0; s.plate = 1.0
		"pop": s.boom += 0.25; s.gum += 1.0

func maxhp() -> float: return maxf(20.0, (hero.hp + s.hp) * s.hpk)
func dashes() -> float: return hero.dash + s.dash
func plate_cd() -> float: return 9.0 if hero.id == "brick" else 12.0
func foe_hp() -> float: return 1.0 + 0.10 * maxi(0, depth - 1)
func foe_dmg() -> float: return 1.0 + 0.07 * maxi(0, depth - 1)
func boss_hp() -> float: return 0.75 + 0.065 * depth

func add_shards(n: float) -> void: shards += int(ceil(n * s.greed))

# ------------------------------------------------------------------ upgrades
func can(id: String) -> bool:
	var u: Dictionary = UP[id]
	if got.get(id, 0) >= u.m: return false
	if u.has("gun") and not G.player.guns.owned[u.gun]: return false
	if id == "plate" and hero.id == "brick": return false
	return true
## n different upgrades. minr = lowest rarity allowed.
func offer(n: int, minr := 0) -> Array:
	var out := []; var luck: float = perks.get("luck", 0) * 0.05 + depth * 0.012
	for i in 200:
		if out.size() >= n: break
		var x := randf() + luck; var r := 2 if x > 0.94 else (1 if x > 0.62 else 0); r = maxi(r, minr)
		var ids := UP.keys().filter(func(k): return UP[k].r == r and can(k) and not k in out)
		if ids.is_empty(): ids = UP.keys().filter(func(k): return can(k) and not k in out)
		if ids.is_empty(): break
		out.append(ids[randi() % ids.size()])
	return out
func take(id: String) -> void:
	if id.begins_with("gun:"): G.player.guns.give(int(id.substr(4))); return
	var u: Dictionary = UP[id]; got[id] = got.get(id, 0) + 1
	if not id in order: order.append(id)
	for k in u.add: s[k] += u.add[k]
	var p = G.player; p.maxhp = maxhp(); if u.add.has("hp"): p.hp += u.add.hp
	p.hp = minf(p.hp, p.maxhp)
func info(id: String) -> Dictionary:
	if id.begins_with("gun:"): var d: Dictionary = G.player.guns.DATA[int(id.substr(4))]; return {n = d.name, d = "New gun. Right click: " + d.alt.capitalize(), r = 1, i = "gun", col = d.col}
	var u: Dictionary = UP[id].duplicate(); u.col = RCOL[u.r]; return u
func price(id: String) -> int: return [45, 80, 130][info(id).r]

# ------------------------------------------------------------------ the route
func room_boss(d: int) -> bool: return d in [4, 8]
## Doors offered for room `d`.
func doors(d: int) -> Array:
	if d == 4 or d == 8: var b: String = bosses[0 if d == 4 else 1]; return [{type = "boss", boss = b, t = "RAMPART" if b == "rampart" else "NULL WYRM", sub = "MINI BOSS", col = Color("ff4a3d")}]
	if d == 9: return [{type = "ascent", t = "ASCENT", sub = "RIDE THE LIFT", col = Color("a86bff")}]
	if d >= 10: return [{type = "final", t = "THE WHITE THRONE", sub = "FINAL BOSS", col = Color("ffffff")}]
	var fights := [["shards", "60 SHARDS", Color("ffd23f")], ["heart", "+20 MAX HEALTH", Color("ff5d8f")], ["heal", "HEAL 40", Color("38c8ff")]]
	if G.player.guns.owned.has(false): fights.append(["gun", "NEW GUN", Color("59ff9c")])
	fights.shuffle(); if d == 2: fights.sort_custom(func(a, _b): return a[0] == "gun")
	var out := []; for f in fights.slice(0, 2): out.append({type = "fight", reward = f[0], t = f[1], sub = "FIGHT", col = f[2]})
	var sp := [{type = "elite", reward = "shards", t = "RARE UPGRADE", sub = "ELITE FIGHT", col = Color("ff9a1f")}]
	if not used.has("rail"): sp.append({type = "rail", t = "THE RAIL", sub = "GRIND FOR SHARDS", col = Color("ff6ae6")})
	if not used.has("wind"): sp.append({type = "wind", t = "WINDWALK", sub = "BEAT THE CLOCK", col = Color("28ffd0")})
	if d in [3, 7]: sp = [{type = "shop", t = "MARKET", sub = "SPEND SHARDS", col = Color("ffd23f")}]
	out.append(sp[randi() % sp.size()]); return out

# ------------------------------------------------------------------ combat hooks
func hit_mult(own, info_: Dictionary) -> float:
	var p = G.player; if p == null: return 1.0
	var k: float = s.dmg; var d: float = own.center().distance_to(p.global_position) - own.radius()
	if d < 9: k += s.close
	if d > 20: k += s.far
	var up: bool = not p.is_on_floor() and p.rail == null
	if up: k += s.air + (0.25 if hero.id == "vesper" else 0.0)
	if p.hp < p.maxhp * 0.4: k += s.low
	info_.rc = randf() < s.crit + (0.25 if up and hero.id == "vesper" else 0.0)
	return k * (2.0 if info_.rc else 1.0)
func on_hit(own, dmg: float, pos: Vector3) -> void:
	if not is_instance_valid(own) or not own.alive: return
	if s.burn > 0 and randf() < s.burn: own.burn_t = 3.0; own.burn_d = maxf(own.burn_d, 8.0 + dmg * 0.18)
	if s.chill > 0 and randf() < s.chill:
		if own.chill_t <= 0: Fx.ring(own.center(), Color(0.5, 0.9, 1), 2.0, 0.3)
		own.chill_t = 2.5
	if s.shock > 0 and randf() < s.shock:
		var n := 0; Sfx.at("crit", pos, -6, 1.6)
		for e in get_tree().get_nodes_in_group("enemy"):
			if e == own or n >= 3 or e.near(pos) > 10: continue
			n += 1; Fx.beam(pos, e.center(), Color(0.5, 0.8, 1), 0.07, 0.2); G.shots.damage(e, 14 + dmg * 0.4, e.center(), Vector3.UP, {dot = true})
func on_kill(e, info_: Dictionary) -> void:
	var p = G.player; if p == null: return
	var c: Vector3 = e.center()
	add_shards({skitter = 1, trooper = 2, wisp = 2, lancer = 3, brute = 5}.get(e.kind, 2) * (4 if e.get("mod") else 1))
	if hero.id == "nova": p.dashes = minf(dashes(), p.dashes + 0.5)
	if s.vamp > 0: p.heal(s.vamp)
	if s.popart > 0 and randf() < s.popart and not info_.get("pop", false): _pop.call_deferred(c)
	if s.missile > 0:
		_mk += 1
		if _mk % 6 == 0:
			for i in int(6 * s.missile): var d := Vector3(sin(i * 1.05), 1.2, cos(i * 1.05)).normalized(); G.shots.fire(c, d * 30, G.RAINBOW[i % 7], {dmg = 26.0, r = 0.1, life = 2.4, home = _near(c), turn = 6.0, long = 2.5, boom = 1.4})
func _near(c: Vector3):
	var b = null; var bd := 50.0
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: float = e.near(c); if d < bd and randf() < 0.7: bd = d; b = e
	return b
func _pop(c: Vector3) -> void: G.shots.blast(c, 3.6, 38, G.RAINBOW[randi() % 7], {pop = true, tag = ""})

# ------------------------------------------------------------------ end of a run
func finish(win: bool) -> int:
	earned = depth * 6 + G.kills / 4 + (80 if win else 0); light += earned; best = maxi(best, depth); if win: wins += 1
	save(); return earned
func buy_hero(i: int) -> bool:
	if light < HEROES[i].cost: return false
	light -= HEROES[i].cost; unlocked.append(HEROES[i].id); save(); return true
func buy_perk(i: int) -> bool:
	var p: Dictionary = PERKS[i]; var l: int = perks.get(p.id, 0)
	if l >= 3 or light < p.cost[l]: return false
	light -= p.cost[l]; perks[p.id] = l + 1; save(); return true
