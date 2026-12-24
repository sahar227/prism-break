extends Node
## Everything roguelike: heroes, upgrades, the room plan of the current run, and what carries over between runs.

const HEROES := [
	{id = "nova", name = "NOVA", role = "THE RUNNER", model = "hero_nova", gun = 0, hp = 110.0, speed = 1.08, dash = 3, col = Color("12c8ff"), trim = Color("ff2e7e"), cost = 0,
		passive = "MOMENTUM", pdesc = "Three dashes. Every kill refills half of one.", ult = "OVERDRIVE", udesc = "7 seconds without reloading, plus speed and extra damage."},
	{id = "brick", name = "BRICK", role = "THE WALL OF SOUND", model = "hero_brick", gun = 1, hp = 150.0, speed = 0.94, dash = 2, col = Color("ff7a14"), trim = Color("ffd62e"), cost = 0,
		passive = "PLATING", pdesc = "A plate blocks one hit, then regrows in 9 s. Kicks hit twice as hard.", ult = "EARTHSHAKER", udesc = "Six huge shockwaves throw everything into the air."},
	{id = "vesper", name = "VESPER", role = "THE STILL HAND", model = "hero_vesper", gun = 2, hp = 90.0, speed = 1.04, dash = 2, col = Color("8a3dff"), trim = Color("ff5fe0"), cost = 60,
		passive = "HANG TIME", pdesc = "In the air: 25% more damage and 25% crit chance.", ult = "STILL LIFE", udesc = "Freezes every enemy and bullet for 4 seconds."},
	{id = "pop", name = "POP", role = "THE CANDY CHEMIST", model = "hero_pop", gun = 3, hp = 110.0, speed = 1.0, dash = 2, col = Color("2ee56a"), trim = Color("ff6cc0"), cost = 120,
		passive = "SUGAR RUSH", pdesc = "Blasts are 25% wider. Gumballs burst into two more.", ult = "GUMBALL RAIN", udesc = "5 seconds of gumballs falling on everyone else."}]

## One-off deals in a Mystery room.
const EVENTS := {
	gamble = {n = "COIN FLIP", d = "Heads: your shards double. Tails: you lose them all", i = "shard"},
	bleed = {n = "BLOOD PAINT", d = "Lose 30 health now. Pick a Prismatic upgrade", i = "heart"},
	trade = {n = "TRADE IN", d = "Give up a random Common upgrade. Get two Rare ones", i = "bolt"},
	dupe = {n = "COPY MACHINE", d = "A random upgrade you own counts once more", i = "star"},
	crate = {n = "ODD CRATE", d = "One in four holds a Legendary gun. The rest hold 50 shards", i = "gun"}}
const RARITY := ["COMMON", "RARE", "PRISMATIC", "SIGNATURE", "FUSION", "PACT", "LEGENDARY"]
const RCOL := [Color("38c8ff"), Color("b05cff"), Color("ffb020"), Color("ff2e7e"), Color("ff4fd8"), Color("e0283c"), Color("ff8a1f")]
## add = stat changes. gun = only offered while you own that gun. h = only that hero ever sees it. pact = only from a Mystery room.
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
	mend = {n = "TOUCH-UP", d = "Heal 8 after every room", r = 0, m = 3, i = "heart", add = {mend = 8.0}},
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
	chain = {n = "CHAIN REACTION", d = "Kills always explode, but smaller", r = 2, m = 1, i = "boom", add = {popart = 1.0, boom = -0.1}},
	opener = {n = "FIRST IMPRESSION", d = "+50% damage to enemies at full health", r = 0, m = 3, i = "star", add = {opener = 0.5}},
	last = {n = "LAST DROP", d = "+35% damage with the last quarter of a magazine", r = 0, m = 3, i = "drop", add = {last = 0.35}},
	alt = {n = "DOUBLE DIP", d = "Right click recharges 30% faster", r = 0, m = 3, i = "bolt", add = {alt = 0.3}},
	guard = {n = "FRESH CANVAS", d = "Start every room with 20 shield", r = 0, m = 3, i = "shield", add = {guard = 20.0}},
	rich = {n = "OLD MONEY", d = "+1% damage for every 10 shards you hold, up to 25%", r = 1, m = 2, i = "shard", add = {rich = 1.0}},
	skid = {n = "WET FLOOR", d = "Sliding into enemies deals 45 and trips them", r = 1, m = 2, i = "bolt", add = {skid = 45.0}},
	bungee = {n = "BUNGEE", d = "Grapple recharges 35% faster. Hooked enemies take 60", r = 1, m = 2, i = "chev", add = {bungee = 1.0}},
	erase = {n = "ERASER", d = "Enemies below 14% health are wiped out", r = 1, m = 2, i = "boom", add = {erase = 0.14}},
	flair = {n = "SHOWMANSHIP", d = "+6% damage for each style rank", r = 1, m = 2, i = "star", add = {flair = 0.06}},
	luck = {n = "HAPPY ACCIDENT", d = "Better odds of rare upgrades this run", r = 1, m = 2, i = "shard", add = {luck = 0.12}},
	twice = {n = "DOUBLE EXPOSURE", d = "Each new upgrade has a 30% chance to count twice", r = 2, m = 1, i = "star", add = {twice = 0.3}},
	hal = {n = "HALO: LONG ORBIT", d = "Discs bounce twice more and hit 25% harder", r = 1, m = 2, gun = 4, i = "gun", add = {hal = 1.0}},
	sun = {n = "SUNSPRAY: HEATWAVE", d = "Reaches 30% further and sets fire more often", r = 1, m = 2, gun = 5, i = "gun", add = {sun = 1.0}},
	pix2 = {n = "PIXIE: HOT TIPS", d = "Every 10th shot adds a bolt that explodes for 32", r = 1, m = 2, gun = 0, i = "gun", add = {pix2 = 1.0}},
	box2 = {n = "BOOMBOX: FRONT ROW", d = "+35% Boombox damage within 6 m", r = 1, m = 2, gun = 1, i = "gun", add = {box2 = 1.0}},
	lan2 = {n = "LANCE: AFTERGLOW", d = "Full charge shots explode for 60 where they hit", r = 1, m = 2, gun = 2, i = "gun", add = {lan2 = 1.0}},
	gum2 = {n = "GUMBALL: SUPER BOUNCE", d = "Two more bounces, and each one adds 25% damage", r = 1, m = 2, gun = 3, i = "gun", add = {gum2 = 1.0}},
	pul = {n = "PULSAR: CRITICAL MASS", d = "Implosions are 35% bigger and drag enemies in", r = 1, m = 2, gun = 6, i = "gun", add = {pul = 1.0}},
	con = {n = "CONFETTI: BIG PARTY", d = "4 more shards, and they bounce once more", r = 1, m = 2, gun = 7, i = "gun", add = {con = 1.0}},
	glo = {n = "GLOOP: EXTRA THICK", d = "Globs hit 30% harder, last longer and slow enemies", r = 1, m = 2, gun = 8, i = "gun", add = {glo = 1.0}},
	bee = {n = "BEELINE: SWARM MIND", d = "Tags 2 more enemies near the first", r = 1, m = 2, gun = 9, i = "gun", add = {bee = 2.0}},
	gho = {n = "GHOSTLIGHT: HAUNTING", d = "+30% damage, and the Glass Wall stands 4 s longer", r = 1, m = 2, gun = 10, i = "gun", add = {gho = 1.0}},
	gli = {n = "GLITTERBALL: ENCORE", d = "2 more bounces, and the disco lasts 2 s longer", r = 1, m = 2, gun = 11, i = "gun", add = {gli = 1.0}},
	liv = {n = "LIVEWIRE: OVERLOAD", d = "Reaches 25% further and jumps to 2 more", r = 1, m = 2, gun = 12, i = "gun", add = {liv = 1.0}},
	enc = {n = "ROCKET CHOIR: SEPTET", d = "Loads 2 more rockets, 30% faster", r = 1, m = 2, gun = 13, i = "gun", add = {enc = 1.0}},
	toy = {n = "TOYBOX: TWINS", d = "Every shot throws one more wind-up", r = 1, m = 2, gun = 14, i = "gun", add = {toy = 1.0}},
	# --- the second box of paints
	stunt = {n = "PARKOUR", d = "+30% damage while sliding, dashing or wall-running", r = 0, m = 3, i = "chev", add = {stunt = 0.3}},
	layer = {n = "LAYERING", d = "Each hit makes the next on that enemy 1% stronger, up to 20%", r = 0, m = 3, i = "star", add = {layer = 0.01}},
	finish = {n = "FINISHING TOUCH", d = "+30% damage to enemies below 40% health", r = 0, m = 3, i = "star", add = {finish = 0.3}},
	big = {n = "GIANT KILLER", d = "+20% damage to elites, brutes and bosses", r = 0, m = 3, i = "boom", add = {big = 0.2}},
	fresh = {n = "FULL TUBE", d = "+30% damage with the first quarter of a magazine", r = 0, m = 3, i = "drop", add = {fresh = 0.3}},
	critd = {n = "SHARP CONTRAST", d = "Crits deal 50% more", r = 0, m = 3, i = "star", add = {critd = 0.5}},
	acid = {n = "ACID GREEN", d = "Hits can corrode enemies. They take 25% more damage", r = 0, m = 3, i = "drop", add = {acid = 0.14}},
	krush = {n = "SECOND WIND", d = "Kills give 20% move speed for 3 s", r = 0, m = 3, i = "chev", add = {krush = 0.2}},
	ktempo = {n = "UPTEMPO", d = "Kills give 20% fire rate for 3 s", r = 0, m = 3, i = "chev", add = {ktempo = 0.2}},
	kalt = {n = "KICKBACK", d = "Kills take 0.6 s off your right click", r = 0, m = 3, i = "bolt", add = {kalt = 0.6}},
	thrift = {n = "LUCKY PULL", d = "15% chance that a shot costs no ammo", r = 0, m = 3, i = "drop", add = {thrift = 0.15}},
	regen = {n = "SLOW DRY", d = "Go 4 s without a hit and you heal 1.5 a second in fights", r = 0, m = 3, i = "heart", add = {regen = 1.5}},
	snack = {n = "PICK-ME-UP", d = "Health drops heal 60% more and charge your ultimate", r = 0, m = 2, i = "heart", add = {snack = 0.6}},
	interest = {n = "SAVINGS", d = "Cleared arenas pay 10% of your shards, up to 25", r = 0, m = 2, i = "shard", add = {interest = 1.0}},
	coupon = {n = "COUPON", d = "Markets are 20% cheaper", r = 0, m = 2, i = "shard", add = {coupon = 0.2}},
	dodge = {n = "SMUDGE", d = "10% chance to slip past any hit", r = 1, m = 3, i = "shield", add = {dodge = 0.1}},
	mixer = {n = "COLOR MIXER", d = "+30% damage for 3 s after you swap guns", r = 1, m = 2, i = "gun", gi = 9, multi = true, add = {mixer = 0.3}},
	orbit = {n = "SATELLITES", d = "Two paint moons circle you and hit for 24", r = 1, m = 3, i = "star", add = {orbit = 1.0}},
	thorn = {n = "SPIKY FRAME", d = "Getting hit sends out a shockwave for 60", r = 1, m = 2, i = "shield", add = {thorn = 1.0}},
	clap = {n = "ROUND OF APPLAUSE", d = "Finishing a reload hits everything near you for 45", r = 1, m = 2, i = "boom", add = {clap = 1.0}},
	split = {n = "SPLATTER", d = "Kills throw 5 bouncing paint shards", r = 1, m = 3, i = "boom", add = {split = 1.0}},
	litter = {n = "LITTERBUG", d = "Mid-air jumps drop a sticky mine", r = 1, m = 2, i = "drop", add = {litter = 1.0}},
	again = {n = "DOUBLE COAT", d = "Hits have a 12% chance to land twice", r = 1, m = 3, i = "bolt", add = {again = 0.12}},
	side = {n = "SIDE PROJECT", d = "Every 4 s a homing rocket flies at someone", r = 1, m = 3, i = "bolt", add = {side = 1.0}},
	groove = {n = "GROOVY", d = "Hits can make enemies stop and dance", r = 1, m = 2, i = "star", add = {groove = 0.06}},
	lam = {n = "LAMINATE", d = "Kills give 3 shield, up to 30", r = 1, m = 3, i = "shield", add = {lam = 1.0}},
	shatter = {n = "COLD SNAP", d = "Slowed enemies shatter when they die and slow the rest", r = 1, m = 2, i = "drop", add = {shatter = 1.0}},
	wildfire = {n = "WILDFIRE", d = "Burning enemies pass the fire on when they die", r = 1, m = 2, i = "flame", add = {wildfire = 1.0}},
	curtain = {n = "CURTAIN CALL", d = "Your ultimate also heals 30", r = 1, m = 2, i = "heart", add = {curtain = 30.0}},
	prep = {n = "WARM-UP ACT", d = "Enter every room with at least 35% ultimate charge", r = 1, m = 2, i = "flame", add = {prep = 35.0}},
	duck = {n = "RUBBER DUCK", d = "Hits can turn an enemy into a duck. Ducks take double damage", r = 2, m = 1, i = "duck", add = {duck = 0.05}},
	helper = {n = "LITTLE HELPER", d = "A drone follows you all run and shoots", r = 2, m = 1, i = "gun", gi = 14, add = {helper = 1.0}},
	nearmiss = {n = "CLOSE CALL", d = "Once per room, a killing blow leaves you at 1 health", r = 2, m = 1, i = "heart", add = {nearmiss = 1.0}},
	master = {n = "MASTERPIECE", d = "+2% damage for every upgrade you own", r = 2, m = 1, i = "star", add = {master = 0.02}},
	shutter = {n = "SLOW SHUTTER", d = "Enemy bullets fly 25% slower", r = 2, m = 1, i = "shield", add = {shutter = 0.25}},
	parcel = {n = "SURPRISE PARCEL", d = "A random gun you do not own", r = 2, m = 2, i = "gun", gi = 14, parcel = true, add = {}},
	# --- signature upgrades, one set per hero
	n_trail = {n = "AFTERIMAGE", d = "Dashing leaves a double that explodes for 45", h = "nova", r = 3, m = 3, i = "boom", add = {n_trail = 1.0}},
	n_vel = {n = "VELOCITY", d = "The faster you move, the harder you hit. Up to +35%", h = "nova", r = 3, m = 2, i = "chev", add = {n_vel = 0.35}},
	n_ric = {n = "RICOCHET", d = "Pixie bolts have a 45% chance to jump to another enemy", h = "nova", r = 3, m = 2, i = "bolt", add = {n_ric = 0.45}},
	n_slip = {n = "SLIPSTREAM", d = "Dashing loads 25% of your magazine", h = "nova", r = 3, m = 2, i = "drop", add = {n_slip = 0.25}},
	n_od = {n = "NO BRAKES", d = "Overdrive lasts 3 s longer and dashes are free during it", h = "nova", r = 3, m = 1, i = "flame", add = {n_od = 3.0}},
	b_shrap = {n = "SHRAPNEL PLATE", d = "Your plate explodes for 90 when it breaks", h = "brick", r = 3, m = 2, i = "shield", add = {b_shrap = 1.0}},
	b_crowd = {n = "CROWD PLEASER", d = "+7% damage for each enemy within 10 m", h = "brick", r = 3, m = 3, i = "star", add = {b_crowd = 0.07}},
	b_after = {n = "AFTERSHOCK", d = "Slams send out another shockwave", h = "brick", r = 3, m = 2, i = "boom", add = {b_after = 1.0}},
	b_feed = {n = "FEEDBACK LOOP", d = "Every 4th Boombox shot adds a free bass wave", h = "brick", r = 3, m = 2, i = "gun", gi = 1, add = {b_feed = 1.0}},
	b_bul = {n = "BULWARK", d = "Plate regrows 3 s sooner. Kick kills restore it", h = "brick", r = 3, m = 1, i = "shield", add = {b_bul = 1.0}},
	v_glide = {n = "FEATHERFALL", d = "Hold jump to glide. +15% damage in the air", h = "vesper", r = 3, m = 1, i = "chev", add = {v_glide = 1.0, air = 0.15}},
	v_mark = {n = "DEATH MARK", d = "Lance hits mark enemies: they take 30% more for 5 s", h = "vesper", r = 3, m = 2, i = "star", add = {v_mark = 0.3}},
	v_refund = {n = "CLEAN CUT", d = "Lance kills give back the shot and half a dash", h = "vesper", r = 3, m = 1, i = "drop", add = {v_refund = 1.0}},
	v_echo = {n = "ECHO", d = "Full charge shots repeat at 35% strength", h = "vesper", r = 3, m = 2, i = "gun", gi = 2, add = {v_echo = 0.35}},
	v_still = {n = "BORROWED TIME", d = "Still Life lasts 2 s longer and adds 50% damage", h = "vesper", r = 3, m = 1, i = "bolt", add = {v_still = 2.0}},
	p_stick = {n = "STICKY SWEETS", d = "Gumballs slow enemies. +20% damage to slowed enemies", h = "pop", r = 3, m = 2, i = "drop", add = {p_stick = 0.2}},
	p_jaw = {n = "JAWBREAKER", d = "Every 4th gumball is huge and hits twice as hard", h = "pop", r = 3, m = 2, i = "gun", gi = 3, add = {p_jaw = 1.0}},
	p_candy = {n = "CANDY DROP", d = "Kills have a 15% chance to drop healing candy", h = "pop", r = 3, m = 3, i = "heart", add = {p_candy = 0.15}},
	p_high = {n = "SUGAR HIGH", d = "Kills add 5% damage for 6 s, up to 5 times", h = "pop", r = 3, m = 2, i = "flame", add = {p_high = 1.0}},
	p_left = {n = "LEFTOVERS", d = "A gumball falls on a random enemy every 3 s", h = "pop", r = 3, m = 1, i = "boom", add = {p_left = 1.0}},
	n_static = {n = "STATIC", d = "Dashing zaps three enemies nearby for 35", h = "nova", r = 3, m = 2, i = "bolt", add = {n_static = 1.0}},
	n_hot = {n = "HOT STREAK", d = "Kills add 5% fire rate for 4 s, up to 6 times", h = "nova", r = 3, m = 2, i = "flame", add = {n_hot = 0.05}},
	b_amp = {n = "AMPLIFIER", d = "+20% damage while your plate is up", h = "brick", r = 3, m = 2, i = "shield", add = {b_amp = 0.2}},
	b_dive = {n = "STAGE DIVE", d = "Slams heal 2 for every enemy they hit", h = "brick", r = 3, m = 2, i = "heart", add = {b_dive = 2.0}},
	v_calm = {n = "PATIENCE", d = "+5% damage for each second you go unhit, up to 30%", h = "vesper", r = 3, m = 2, i = "star", add = {v_calm = 0.05}},
	v_prism = {n = "SPLIT LIGHT", d = "Refracted beams hit 50% harder and slow", h = "vesper", r = 3, m = 2, i = "gun", gi = 2, add = {v_prism = 1.0}},
	p_shell = {n = "CANDY SHELL", d = "Gumball kills give 5 shield, up to 40", h = "pop", r = 3, m = 2, i = "shield", add = {p_shell = 5.0}},
	p_sour = {n = "SOUR CENTER", d = "Gumballs corrode. Corroded enemies take 25% more damage", h = "pop", r = 3, m = 1, i = "drop", add = {p_sour = 1.0}},
	# --- pacts: big gain, real cost
	x_hunger = {n = "HUNGER", d = "Kills heal 4. In fights you lose 1.5 health a second", pact = true, r = 5, m = 1, i = "heart", add = {vamp = 4.0, hunger = 1.5}},
	x_lead = {n = "LEAD SHOES", d = "Take 35% less damage. 15% slower and one dash fewer", pact = true, r = 5, m = 1, i = "shield", add = {armor = 0.35, speed = -0.15, dash = -1.0}},
	x_trick = {n = "ONE TRICK", d = "+55% damage. Right click recharges half as fast", pact = true, r = 5, m = 1, i = "star", add = {dmg = 0.55, alt = -0.5}},
	x_dice = {n = "LOADED DICE", d = "+35% crit chance. Everything hits 20% weaker", pact = true, r = 5, m = 1, i = "star", add = {crit = 0.35, dmg = -0.2}},
	x_blood = {n = "BLOOD OATH", d = "+45% damage. Clearing rooms no longer heals you", pact = true, r = 5, m = 1, i = "heart", add = {dmg = 0.45, noheal = 1.0}},
	x_gold = {n = "GILDED CAGE", d = "Double shards. You take 25% more damage", pact = true, r = 5, m = 1, i = "shard", add = {greed = 1.0, armor = -0.25}},
	x_paper = {n = "PAPER WINGS", d = "+2 dashes and +1 jump. 30% less max health", pact = true, r = 5, m = 1, i = "chev", add = {dash = 2.0, jump = 1.0, hpk = -0.3}},
	x_rush = {n = "RUSH JOB", d = "+45% fire rate. Magazines are 35% smaller", pact = true, r = 5, m = 1, i = "bolt", add = {rate = 0.45, ammo = -0.35}},
	x_slab = {n = "SLAB HANDS", d = "+80% damage. 25% slower fire rate and reload", pact = true, r = 5, m = 1, i = "star", add = {dmg = 0.8, rate = -0.25, reload = -0.25}},
	x_star = {n = "STAR PUPIL", d = "Ultimate charges 70% faster. You can no longer parry", pact = true, r = 5, m = 1, i = "flame", add = {od = 0.7, noparry = 1.0}}}

## Own every piece and they fuse into something better, on the spot.
const FUSE := {
	thermal = {n = "THERMAL SHOCK", d = "Burning and slowed enemies burst for 90", need = ["burn", "chill"], i = "flame"},
	storm = {n = "STORM CELL", d = "Arcs hit six enemies for double damage", need = ["shock", "rate"], i = "bolt"},
	nova = {n = "SUPERNOVA", d = "Kill explosions are huge and can chain", need = ["popart", "boom"], i = "boom"},
	redline = {n = "RED LINE", d = "Bleeding Edge works below 75% health. Kills heal 2 more", need = ["vamp", "low"], i = "heart"},
	deadeye = {n = "DEADEYE", d = "Crits deal triple damage", need = ["crit", "far"], i = "star"},
	comet = {n = "COMET", d = "Slams launch six homing bolts", need = ["slam", "air"], i = "boom"},
	needle = {n = "NEEDLEPOINT", d = "Dash hits deal double and refill a third of a dash", need = ["dash", "streak"], i = "chev"},
	mirror = {n = "MIRROR FINISH", d = "Getting hit fires eight homing bolts back", need = ["armor", "parry"], i = "shield"},
	endless = {n = "BOTTOMLESS", d = "Every kill loads 12% of your magazine", need = ["ammo", "reload"], i = "drop"},
	knock = {n = "KNOCKOUT", d = "Kicks explode for 80", need = ["kick", "close"], i = "boom"},
	works = {n = "FIREWORKS", d = "Splatter shards explode", need = ["split", "again"], i = "boom"},
	melt = {n = "MELTDOWN", d = "Corroded enemies burst for 70 and corrode the rest", need = ["acid", "layer"], i = "drop"},
	loud = {n = "STANDING OVATION", d = "Applause and Spiky Frame hit twice as hard and start a dance", need = ["thorn", "clap"], i = "boom"},
	solar = {n = "SOLAR SYSTEM", d = "Two more moons, and all of them hit twice as hard", need = ["orbit", "side"], i = "star"},
	flow = {n = "FLOW STATE", d = "Second Wind and Uptempo double and last 8 s", need = ["ktempo", "krush"], i = "chev"},
	floor = {n = "DANCE FLOOR", d = "Dancing enemies always take critical hits", need = ["groove", "critd"], i = "star"},
	hedge = {n = "HEDGE FUND", d = "Savings and Old Money pay out twice as much", need = ["rich", "interest"], i = "shard"},
	frost = {n = "FROSTBURN", d = "Every kill spreads both fire and cold", need = ["shatter", "wildfire"], i = "flame"},
	phoenix = {n = "PHOENIX", d = "Close Call heals you to 40% and sets everyone on fire", need = ["nearmiss", "regen"], i = "flame"},
	goose = {n = "GOLDEN GOOSE", d = "Ducks pay 10 shards when they die", need = ["duck", "greed"], i = "duck"},
	storm2 = {n = "THUNDERCLAP", d = "Static hits six enemies for double damage", need = ["n_static", "n_hot"], h = "nova", i = "bolt"},
	head = {n = "HEADLINER", d = "Slams that hit someone restore your plate", need = ["b_amp", "b_dive"], h = "brick", i = "shield"},
	clear = {n = "CLARITY", d = "At full Patience, the Lance always crits", need = ["v_calm", "v_prism"], h = "vesper", i = "star"},
	sour = {n = "SOUR PATCH", d = "Gumballs hit corroded enemies 40% harder", need = ["p_shell", "p_sour"], h = "pop", i = "drop"},
	light = {n = "LIGHTSPEED", d = "+60% damage for 1.5 s after a dash", need = ["n_trail", "n_vel"], h = "nova", i = "chev"},
	fest = {n = "WALKING FESTIVAL", d = "A beat pulses around you, dealing 28 to everything near", need = ["b_shrap", "b_after"], h = "brick", i = "boom"},
	horizon = {n = "EVENT HORIZON", d = "Marked enemies strike three others for 90 when they die", need = ["v_mark", "v_echo"], h = "vesper", i = "star"},
	crash = {n = "SUGAR CRASH", d = "Jawbreakers burst into six more gumballs", need = ["p_jaw", "p_stick"], h = "pop", i = "boom"}}

const PERKS := [
	{id = "hp", n = "PRIMER", d = "+10 max health", cost = [25, 50, 90]},
	{id = "dmg", n = "RICH INK", d = "+5% damage", cost = [30, 60, 100]},
	{id = "shards", n = "POCKET CHANGE", d = "Start with 25 more shards", cost = [20, 40, 70]},
	{id = "luck", n = "GOOD EYE", d = "Better odds of rare upgrades", cost = [35, 70, 110]},
	{id = "reroll", n = "TURPENTINE", d = "+1 free reroll per run", cost = [30, 60, 100]}]

const BASE := {dmg = 1.0, rate = 1.0, ammo = 1.0, reload = 1.0, hp = 0.0, hpk = 1.0, speed = 1.0, crit = 0.04, slam = 1.0, kick = 1.0, greed = 1.0, mend = 0.0, od = 1.0, burn = 0.0, chill = 0.0, shock = 0.0, close = 0.0, far = 0.0, armor = 0.0,
	jump = 0.0, dash = 0.0, streak = 0.0, popart = 0.0, vamp = 0.0, boom = 1.0, air = 0.0, low = 0.0, parry = 0.0, missile = 0.0, pix = 0.0, box = 0.0, lan = 0.0, gum = 0.0, revive = 0.0, plate = 0.0,
	opener = 0.0, last = 0.0, alt = 1.0, guard = 0.0, rich = 0.0, skid = 0.0, bungee = 0.0, erase = 0.0, flair = 0.0, luck = 0.0, twice = 0.0, hal = 0.0, sun = 0.0, noheal = 0.0, noparry = 0.0,
	pix2 = 0.0, box2 = 0.0, lan2 = 0.0, gum2 = 0.0, pul = 0.0, con = 0.0, glo = 0.0, bee = 0.0, gho = 0.0, gli = 0.0, liv = 0.0, enc = 0.0, toy = 0.0,
	stunt = 0.0, layer = 0.0, finish = 0.0, big = 0.0, fresh = 0.0, critd = 0.0, acid = 0.0, krush = 0.0, ktempo = 0.0, kalt = 0.0, thrift = 0.0, regen = 0.0, snack = 0.0, interest = 0.0, coupon = 0.0,
	dodge = 0.0, mixer = 0.0, orbit = 0.0, thorn = 0.0, clap = 0.0, split = 0.0, litter = 0.0, again = 0.0, side = 0.0, groove = 0.0, lam = 0.0, shatter = 0.0, wildfire = 0.0, curtain = 0.0, prep = 0.0,
	duck = 0.0, helper = 0.0, nearmiss = 0.0, master = 0.0, shutter = 0.0, hunger = 0.0,
	n_static = 0.0, n_hot = 0.0, b_amp = 0.0, b_dive = 0.0, v_calm = 0.0, v_prism = 0.0, p_shell = 0.0, p_sour = 0.0,
	n_trail = 0.0, n_vel = 0.0, n_ric = 0.0, n_slip = 0.0, n_od = 0.0, b_shrap = 0.0, b_crowd = 0.0, b_after = 0.0, b_feed = 0.0, b_bul = 0.0, v_glide = 0.0, v_mark = 0.0, v_refund = 0.0, v_echo = 0.0, v_still = 0.0, p_stick = 0.0, p_jaw = 0.0, p_candy = 0.0, p_high = 0.0, p_left = 0.0}
const ROOMS := 14
const MINIS := {rampart = "RAMPART", wyrm = "NULL WYRM", brood = "BROOD QUEEN", whirl = "WHIRLIGIG", double = "THE UNDERSTUDY"}
const FINALS := {achromat = "THE ACHROMAT", eclipse = "THE ECLIPSE"}
## Fight rules a room can carry. They pay extra shards.
const TWISTS := {lowg = "LOW GRAVITY", giants = "GIANTS", swarm = "SWARM", volatile = "VOLATILE AIR", dark = "BLACKOUT", rain = "PAINT RAIN", frenzy = "DOUBLE TIME"}

# saved
var light := 0
var unlocked := ["nova", "brick"]
var perks := {}
var runs := 0
var wins := 0
var best := 0
var last_hero := 0
var last_minis := []
var last_final := ""
var last_ups := []       # what the previous run was built from, so this one leans elsewhere
const SAVED := ["light", "unlocked", "perks", "runs", "wins", "best", "last_hero", "last_minis", "last_final", "last_ups"]
# this run
var hero: Dictionary = HEROES[0]
var s: Dictionary = BASE.duplicate()
var got := {}
var order := []
var depth := 0
var shards := 0
var rerolls := 0
var bosses := []         # the three mini bosses of this run
var final_boss := "achromat"
var mini_at := [4, 8, 12]    # which rooms they wait in
var last_leg := "ascent"
var cast := []           # special enemies, in the order this run introduces them
var fused := []
var sugar := 0           # Sugar High stacks
var sugar_t := 0.0
var boost_t := 0.0       # Lightspeed
var _shots := 0
var swap_t := 0.0        # Color Mixer
var tempo_t := 0.0       # Uptempo
var rush_t := 0.0        # Second Wind
var hot := 0             # Hot Streak
var hot_t := 0.0
var calm_t := 0.0        # seconds since the last hit taken
var shown := {}          # how often each upgrade has been offered this run
var _lo := [3, 0, ""]
var used := {}
var earned := 0
var _mk := 0

func _ready() -> void:
	var c := ConfigFile.new()
	if not G.bot and not "--keys" in OS.get_cmdline_user_args() and c.load("user://progress.cfg") == OK:
		for k in SAVED: set(k, c.get_value("p", k, get(k)))
func save() -> void:
	if G.bot or G.test: return
	var c := ConfigFile.new()
	for k in SAVED: c.set_value("p", k, get(k))
	c.save("user://progress.cfg")

func begin(i: int) -> void:
	if got.size() > 2: last_ups = got.keys()
	shown = {}; swap_t = 0.0; tempo_t = 0.0; rush_t = 0.0; hot = 0; calm_t = 0.0
	hero = HEROES[i]; last_hero = i; s = BASE.duplicate(); got = {}; order = []; depth = 0; used = {}; earned = 0; _mk = 0
	shards = 25 * perks.get("shards", 0); rerolls = 1 + int(perks.get("reroll", 0)); s.hp += 10.0 * perks.get("hp", 0); s.dmg += 0.05 * perks.get("dmg", 0)
	fused = []; sugar = 0; sugar_t = 0.0; boost_t = 0.0; _shots = 0
	bosses = MINIS.keys(); bosses.shuffle(); bosses.sort_custom(func(a, b): return not a in last_minis and b in last_minis); bosses = bosses.slice(0, 3); bosses.shuffle(); last_minis = bosses.duplicate()   # fresh faces first
	final_boss = "achromat" if runs == 0 or (last_final == "eclipse" and randf() < 0.75) or (last_final == "" and randf() < 0.5) else ("eclipse" if last_final == "achromat" and randf() < 0.75 or last_final == "" else last_final); last_final = final_boss
	for q in OS.get_cmdline_user_args(): if q.begins_with("--final="): final_boss = q.trim_prefix("--final=")
	mini_at = [[4, 4, 5].pick_random(), [8, 8, 9].pick_random(), 12]; last_leg = ["ascent", "gauntlet"].pick_random()
	cast = ["wisp", "lancer", "lobber", "warden", "roller"]; cast.shuffle(); runs += 1; save()
	s.speed *= hero.speed
	match hero.id:
		"brick": s.kick += 1.0; s.plate = 1.0
		"pop": s.boom += 0.25; s.gum += 1.0

func maxhp() -> float: return maxf(20.0, (hero.hp + s.hp) * s.hpk)
func dashes() -> float: return hero.dash + s.dash
func plate_cd() -> float: return (9.0 if hero.id == "brick" else 12.0) - 3.0 * s.b_bul
## The difficulty curve. Gentle at first, then it accelerates: past the middle it outgrows a hero who has not built anything.
func _x() -> float: return maxf(0.0, depth - 1)
func foe_hp() -> float: return 0.8 + 0.07 * _x() + 0.0165 * _x() * _x()      # room 1 0.8, 7 1.8, 14 4.5
func foe_dmg() -> float: return 0.7 + 0.055 * _x() + 0.005 * _x() * _x()      # 0.7, 1.2, 2.3
func boss_hp() -> float: return 0.7 + 0.05 * _x() + 0.0105 * _x() * _x()      # first mini 0.9, last 2.5, final 3.1
func foe_pace() -> float: return 0.75 + 0.05 * _x()                           # how often drones attack: 0.75 to 1.4
func foe_shot() -> float: return (0.85 + 0.025 * _x()) * (1.0 - s.shutter)                          # bullet speed: 0.85 to 1.18
func drops(close: bool) -> float: return clampf(0.95 - 0.055 * _x(), 0.3, 1.0) * (1.0 if close else 0.45)   # chance a kill drops health: staying alive late takes upgrades
func tokens() -> int: return 2 + depth / 3                                    # how many may attack at once: 2 to 6

func add_shards(n: float) -> void: shards += int(ceil(n * s.greed))
func has(f: String) -> bool: return f in fused
func _physics_process(dt: float) -> void:
	boost_t -= dt; sugar_t -= dt; if sugar_t <= 0.0: sugar = 0
	swap_t -= dt; tempo_t -= dt; rush_t -= dt; hot_t -= dt; calm_t += dt; if hot_t <= 0.0: hot = 0
func rate() -> float: return maxf(0.25, s.rate + (s.ktempo * _flow() if tempo_t > 0.0 else 0.0) + hot * s.n_hot)
func speed() -> float: return s.speed + (s.krush * _flow() if rush_t > 0.0 else 0.0)
func _flow() -> float: return 2.0 if has("flow") else 1.0

# ------------------------------------------------------------------ upgrades
func can(id: String) -> bool:
	var u: Dictionary = UP[id]
	if got.get(id, 0) >= u.m or u.get("h", hero.id) != hero.id or u.has("pact"): return false
	if u.has("gun") and not G.player.guns.owned[u.gun]: return false
	if id == "plate" and hero.id == "brick": return false
	if u.has("multi") and G.player.guns.slots.size() < 2: return false
	if u.has("parcel") and not false in G.player.guns.owned: return false
	return true
func _any(f: Callable, out: Array) -> String:
	var ids := UP.keys().filter(func(k): return can(k) and not k in out and f.call(k))
	var sum := 0.0; for k in ids: sum += _fresh(k)
	var x := randf() * sum
	for k in ids:
		x -= _fresh(k); if x <= 0.0: return k
	return ids[-1] if ids else ""
## Variety: a card you have already been shown this run comes up less, and so does one from your last build.
func _fresh(k: String) -> float: return (1.0 if got.has(k) else 1.0 / (1.0 + 1.5 * shown.get(k, 0))) * (0.5 if k in last_ups and not got.has(k) else 1.0)
## Pieces that would move a half-finished fusion along.
func _piece(k: String) -> bool: return FUSE.keys().any(func(f): return not f in fused and k in FUSE[f].need and not got.has(k) and FUSE[f].need.any(func(q): return got.has(q)))
## n different upgrades. minr = lowest rarity allowed. only = "hero" for signature upgrades first.
func offer(n: int, minr := 0, only := "") -> Array:
	_lo = [n, minr, only]; var out := []; var luck: float = perks.get("luck", 0) * 0.05 + depth * 0.010 + s.luck
	var sig := func(k): return UP[k].has("h")
	for i in (n if only == "hero" else (1 if randf() < 0.6 else 0)): var k := _any(sig, out); if k: out.append(k)
	if out.size() < n and randf() < 0.4: var k := _any(func(q): return not UP[q].has("h") and UP[q].r >= minr and _piece(q), out); if k: out.append(k)
	for i in 200:
		if out.size() >= n: break
		var x := randf() + luck; var r := 2 if x > 0.94 else (1 if x > 0.62 else 0); r = maxi(r, minr)
		var k := _any(func(q): return UP[q].r == r, out); if k == "": k = _any(func(_q): return true, out)
		if k == "": break
		out.append(k)
	for k in out: shown[k] = shown.get(k, 0) + 1
	out.shuffle(); return out
func reoffer() -> Array: return offer(_lo[0], _lo[1], _lo[2])
## A gun you do not carry yet. Free ones are rare; markets are the usual way to get one.
func gun_drop(chance: float) -> String:
	var l := []; for i in G.player.guns.DATA.size(): if not G.player.guns.owned[i]: l.append("gun:%d" % i)
	return l.pick_random() if l and randf() < chance else ""
func pacts() -> Array: var l := UP.keys().filter(func(k): return UP[k].has("pact") and not got.has(k)); l.shuffle(); return l.slice(0, 3)
func take(id: String) -> void:
	if id == "": return
	if id.begins_with("gun:"): G.player.guns.give(int(id.substr(4))); return
	var u: Dictionary = UP[id]; var p = G.player
	for q in (2 if s.twice > 0 and not u.has("pact") and randf() < s.twice else 1):
		if q == 1: G.hud.toast("DOUBLE EXPOSURE: %s counts twice" % u.n, 3)
		got[id] = got.get(id, 0) + 1
		for k in u.add: s[k] += u.add[k]
		if u.has("parcel"): var pg := gun_drop(1.0); if pg: G.player.guns.give(int(pg.substr(4))); G.hud.weapon_card(int(pg.substr(4)))
		p.maxhp = maxhp(); if u.add.has("hp"): p.hp += u.add.hp
	if not id in order and not fused.any(func(f): return id in FUSE[f].need): order.append(id)
	p.hp = minf(p.hp, p.maxhp); _fuse(id)
## Lose one copy of an upgrade.
func drop(id: String) -> void:
	for k in UP[id].add: s[k] -= UP[id].add[k]
	got[id] -= 1; if got[id] <= 0: got.erase(id); order.erase(id)
	G.player.maxhp = maxhp(); G.player.hp = minf(G.player.hp, G.player.maxhp)
func _fuse(id: String) -> void:
	for f in FUSE:
		var x: Dictionary = FUSE[f]
		if f in fused or not id in x.need or not x.need.all(func(k): return got.has(k)): continue
		fused.append(f); for k in x.need: order.erase(k)
		order.append(f); G.hud.fusion(f)
## What a card would fuse into, for the line at its foot.
func hint(id: String) -> String:
	var best_ := ""
	for f in FUSE:
		var x: Dictionary = FUSE[f]
		if not id in x.need or f in fused or got.has(id) or x.get("h", hero.id) != hero.id: continue
		var miss: Array = x.need.filter(func(k): return k != id and not got.has(k))
		if miss.is_empty(): return "COMPLETES  " + x.n
		best_ = "+ %s = %s" % [UP[miss[0]].n, x.n]
	return best_
func info(id: String) -> Dictionary:
	if id.begins_with("gun:"): var d: Dictionary = G.player.guns.DATA[int(id.substr(4))]; return {n = d.name, d = "%s. Right click: %s" % [d.get("d", "Another gun to carry"), d.alt.capitalize()], r = 6, i = "gun", col = d.col, tier = "LEGENDARY"}
	if id.begins_with("ev:"): var e: Dictionary = EVENTS[id.substr(3)].duplicate(); e.r = 5; e.col = Color("a86bff"); e.tier = "DEAL"; return e
	if FUSE.has(id): var f: Dictionary = FUSE[id].duplicate(); f.r = 4; f.col = RCOL[4]; f.tier = "FUSION"; return f
	var u: Dictionary = UP[id].duplicate(); u.col = RCOL[u.r]; u.tier = RARITY[u.r]
	if u.has("h"): u.col = hero.col; u.tier = hero.name + " ONLY"
	return u
func price(id: String) -> int: return int([45, 80, 130, 75, 0, 0, 150][info(id).r] * (1.0 + 0.03 * depth * float(not id.begins_with("gun:"))) * (1.0 - s.coupon))

# ------------------------------------------------------------------ the route
func room_boss(d: int) -> bool: return d in mini_at or d == ROOMS
## Doors offered for room `d`.
func doors(d: int) -> Array:
	if d in mini_at: return [{type = "boss", boss = bosses[mini_at.find(d)], t = "???", sub = "MINI BOSS", col = Color("ff4a3d")}]
	if d == ROOMS - 1: return [{type = "ascent", t = "ASCENT", sub = "RIDE THE LIFT", col = Color("a86bff")}] if last_leg == "ascent" else [{type = "gauntlet", t = "GAUNTLET", sub = "NO WAY AROUND", col = Color("a86bff")}]
	if d >= ROOMS: return [{type = "final", t = "THE WHITE THRONE", sub = "FINAL BOSS", col = Color("ffffff")}]
	var fights := [["shards", "60 SHARDS", Color("ffd23f")], ["heart", "+15 MAX HEALTH", Color("ff5d8f")], ["heal", "HEAL 25", Color("38c8ff")], ["hero", hero.name + " UPGRADE", hero.col], ["reroll", "+2 REROLLS", Color("59ff9c")]]
	fights.shuffle(); var tw := TWISTS.keys(); tw.shuffle(); var out := []
	for f in fights.slice(0, 2):
		var t: String = tw.pop_back() if d > 1 and randf() < 0.45 else ""; out.append({type = "fight", reward = f[0], t = f[1], sub = TWISTS[t] if t else "FIGHT", col = f[2], twist = t})
	var sp := [{type = "elite", reward = "shards", t = "RARE UPGRADE", sub = "ELITE FIGHT", col = Color("ff9a1f")}]
	if not used.has("rail"): sp.append({type = "rail", t = "THE RAIL", sub = "GRIND FOR SHARDS", col = Color("ff6ae6")})
	if not used.has("wind"): sp.append({type = "wind", t = "WINDWALK", sub = "BEAT THE CLOCK", col = Color("28ffd0")})
	if not used.has("mystery"): sp.append({type = "mystery", t = "MYSTERY", sub = "WHO KNOWS", col = Color("e0283c")})
	if d + 1 in mini_at: sp = [{type = "shop", t = "MARKET", sub = "SPEND SHARDS", col = Color("ffd23f")}]
	out.append(sp.pick_random()); out.shuffle(); return out

# ------------------------------------------------------------------ combat hooks
func hit_mult(own, info_: Dictionary) -> float:
	var p = G.player; if p == null: return 1.0
	var k: float = s.dmg; var d: float = own.center().distance_to(p.global_position) - own.radius()
	if d < 9: k += s.close
	if d > 20: k += s.far
	var up: bool = not p.is_on_floor() and p.rail == null
	if up: k += s.air + (0.25 if hero.id == "vesper" else 0.0)
	if p.hp < p.maxhp * (0.75 if has("redline") else 0.4): k += s.low
	if s.n_vel > 0: k += s.n_vel * clampf((Vector2(p.velocity.x, p.velocity.z).length() - 8.0) / 16.0, 0, 1)
	if s.b_crowd > 0: k += s.b_crowd * mini(6, get_tree().get_nodes_in_group("enemy").filter(func(e): return e.near(p.global_position) < 10).size())
	if own.mark_t > 0: k += s.v_mark
	if own.chill_t > 0: k += s.p_stick
	if own.hp >= own.maxhp * 0.99: k += s.opener
	if s.last > 0 and p.guns.ammo[p.guns.cur] <= p.guns.mag(p.guns.cur) * 0.26: k += s.last
	if boost_t > 0: k += 0.6
	if p.sliding or p.wallrunning or p.dash_t > 0.0: k += s.stunt
	k += s.layer * mini(20, own.hits) + s.master * _count()
	if own.hp < own.maxhp * 0.4: k += s.finish
	if s.big > 0 and (own.kind == "brute" or not own.has_method("init") or own.mod != ""): k += s.big
	if s.fresh > 0 and p.guns.ammo[p.guns.cur] >= p.guns.mag(p.guns.cur) * 0.74: k += s.fresh
	if swap_t > 0.0: k += s.mixer
	if own.acid_t > 0.0: k += 0.25 + (0.4 if has("sour") and info_.get("weapon", -1) == 3 else 0.0)
	if p.plate: k += s.b_amp
	if info_.get("weapon", -1) == 1 and d < 6: k += 0.35 * s.box2
	k += s.v_calm * minf(6.0, calm_t)
	if G.frozen > 0 and s.v_still > 0: k += 0.5
	k += sugar * 0.05 + minf(0.25 * s.rich, shards * 0.001 * s.rich) * (2.0 if has("hedge") else 1.0) + s.flair * G.rank
	info_.rc = randf() < s.crit + (0.25 if up and hero.id == "vesper" else 0.0)
	if has("floor") and (own.get("dance_t") if own.has_method("party") else 0.0) > 0.0: info_.rc = true
	if has("clear") and calm_t >= 6.0 and info_.get("weapon", -1) == 2: info_.rc = true
	return maxf(0.2, k) * (((3.0 if has("deadeye") else 2.0) + s.critd) if info_.rc else 1.0)
func _count() -> int:
	var n := 0
	for k in got: n += got[k]
	return n
func on_hit(own, dmg: float, pos: Vector3, info_ := {}) -> void:
	if not is_instance_valid(own) or not own.alive: return
	var w: int = info_.get("weapon", -1)
	if w == 2 and s.v_mark > 0: own.mark_t = 5.0; Fx.ring(own.center(), hero.trim, 1.8, 0.3)
	if w == 3 and s.p_stick > 0: own.chill_t = 2.5
	if w == 3 and s.p_sour > 0: own.acid_t = 4.0
	if w == 8 and s.glo > 0: own.chill_t = 2.0
	own.hits += 1; var heavy := clampf(dmg / 40.0, 0.2, 1.6)     # big slow hits roll harder than a stream of small ones
	if s.acid > 0 and randf() < s.acid: own.acid_t = 4.0
	if s.duck > 0 and own.has_method("quack") and randf() < s.duck * heavy: own.quack(5.0)
	if s.groove > 0 and own.has_method("party") and randf() < s.groove * heavy: own.party(2.0)
	if s.again > 0 and randf() < s.again: G.shots.damage(own, dmg * 0.7, pos, Vector3.UP, {dot = true, weapon = w}); if not own.alive: return
	if s.erase > 0 and own.has_method("init") and own.hp < own.maxhp * s.erase: Fx.ring(own.center(), Color.WHITE, 3, 0.3); own.hp = 0; own._die(Vector3.UP, {tag = "ERASED"}); return
	if s.burn > 0 and randf() < s.burn: own.burn_t = 3.0; own.burn_d = maxf(own.burn_d, 8.0 + dmg * 0.18)
	if s.chill > 0 and randf() < s.chill:
		if own.chill_t <= 0: Fx.ring(own.center(), Color(0.5, 0.9, 1), 2.0, 0.3)
		own.chill_t = 2.5
	if has("thermal") and own.burn_t > 0 and own.chill_t > 0: own.burn_t = 0.0; own.chill_t = 0.0; _burst.call_deferred(own.center(), 5.0, 90, Color(1, 0.6, 0.9))
	if s.shock > 0 and randf() < s.shock:
		var n := 0; Sfx.at("crit", pos, -6, 1.6)
		for e in get_tree().get_nodes_in_group("enemy"):
			if e == own or n >= (6 if has("storm") else 3) or e.near(pos) > 10: continue
			n += 1; Fx.beam(pos, e.center(), Color(0.5, 0.8, 1), 0.07, 0.2); G.shots.damage(e, (14 + dmg * 0.4) * (2.0 if has("storm") else 1.0), e.center(), Vector3.UP, {dot = true})
func on_kill(e, info_: Dictionary) -> void:
	var p = G.player; if p == null: return
	var c: Vector3 = e.center()
	add_shards({skitter = 1, trooper = 2, wisp = 2, lancer = 3, lobber = 3, roller = 3, warden = 4, brute = 5}.get(e.kind, 2) * (4 if e.get("mod") else 1))
	if hero.id == "nova": p.dashes = minf(dashes(), p.dashes + 0.5)
	if s.vamp > 0: p.heal(s.vamp + (2.0 if has("redline") else 0.0))
	if has("endless"): p.guns.load_part(0.12)
	if s.v_refund > 0 and info_.get("weapon", -1) == 2: p.guns.ammo[2] = minf(p.guns.mag(2), p.guns.ammo[2] + 1); p.dashes = minf(dashes(), p.dashes + 0.5)
	if s.b_bul > 0 and info_.get("kick", false): p.plate = true
	if s.p_candy > 0 and randf() < s.p_candy: G.level.drop(c, 2)
	if s.p_high > 0: sugar = mini(int(5 * s.p_high), sugar + 1); sugar_t = 6.0
	if has("horizon") and e.mark_t > 0: _strike3.call_deferred(c)
	if s.popart > 0 and randf() < s.popart * (0.35 if info_.get("pop", false) else 1.0) and (has("nova") or not info_.get("pop", false)): _pop.call_deferred(c)
	if s.krush > 0: rush_t = 8.0 if has("flow") else 3.0
	if s.ktempo > 0: tempo_t = 8.0 if has("flow") else 3.0
	if s.n_hot > 0: hot = mini(6, hot + 1); hot_t = 4.0
	if s.kalt > 0: p.guns.altcd -= s.kalt
	if s.lam > 0: p.shield = maxf(p.shield, minf(30.0, p.shield + 3.0 * s.lam))
	if s.p_shell > 0 and info_.get("weapon", -1) == 3: p.shield = maxf(p.shield, minf(40.0, p.shield + s.p_shell))
	if has("goose") and (e.get("duck_t") if e.has_method("quack") else 0.0) > 0.0: add_shards(10)
	if s.split > 0 and not info_.get("shard", false) and info_.get("weapon", -1) != -2:
		for i in 4 + int(s.split): var a := randf() * TAU; G.shots.fire(c, Vector3(sin(a), 0.35, cos(a)).normalized() * 34, G.RAINBOW[i % 7], {dmg = 20.0, r = 0.09, life = 1.4, grav = 16.0, bounce = 2, long = 1.6, weapon = -2, boom = 1.8 if has("works") else 0.0})
	if s.shatter > 0 and (has("frost") or e.chill_t > 0): _spread.call_deferred(c, "cold")
	if s.wildfire > 0 and (has("frost") or e.burn_t > 0): _spread.call_deferred(c, "fire")
	if has("melt") and e.acid_t > 0: _spread.call_deferred(c, "acid")
	if s.missile > 0:
		_mk += 1
		if _mk % 6 == 0:
			for i in int(6 * s.missile): var d := Vector3(sin(i * 1.05), 1.2, cos(i * 1.05)).normalized(); G.shots.fire(c, d * 30, G.RAINBOW[i % 7], {dmg = 26.0, r = 0.1, life = 2.4, home = _near(c), turn = 6.0, long = 2.5, boom = 1.4})
## What a dying enemy leaves on its neighbours.
func _spread(c: Vector3, kind: String) -> void:
	var col: Color = {cold = Color(0.5, 0.9, 1), fire = Color(1, 0.4, 0.2), acid = Color(0.6, 1, 0.1)}[kind]; Fx.ring(c, col, 6, 0.35); Fx.burst(c, col, 12, 12)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.near(c) > 6.0: continue
		match kind:
			"cold": e.chill_t = 2.5; G.shots.damage(e, 26.0 * s.shatter, e.center(), Vector3.UP, {dot = true})
			"fire": e.burn_t = 3.0; e.burn_d = maxf(e.burn_d, 9.0 * s.wildfire)
			"acid": e.acid_t = 4.0; G.shots.damage(e, 70, e.center(), Vector3.UP, {dot = true})
## A shockwave around the player. No fireball, so it never blocks the view.
func pulse(c: Vector3, r: float, d: float, col: Color, tag: String) -> void:
	var k := 2.0 if has("loud") else 1.0; Fx.ring(c + Vector3.DOWN * 0.8, col, r * 1.2, 0.35); Fx.ring(c, Color.WHITE, r, 0.25); Sfx.at("stomp", c, 0, 1.5)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.near(c) < r: G.shots.damage(e, d * k, e.center(), (e.center() - c).normalized() + Vector3.UP * 0.3, {push = 9.0, tag = tag}); if has("loud") and e.has_method("party"): e.party(1.5)
## Lightning from a point to the closest few.
func strike(c: Vector3, n: int, d: float, r: float, col: Color) -> void:
	var l := get_tree().get_nodes_in_group("enemy").filter(func(e): return e.near(c) < r); l.sort_custom(func(a, b): return a.near(c) < b.near(c))
	for e in l.slice(0, n): Fx.beam(c, e.center(), col, 0.08, 0.2); G.shots.damage(e, d, e.center(), Vector3.UP, {tag = ""})
	if l: Sfx.at("crit", c, -4, 1.6)
func _near(c: Vector3):
	var b = null; var bd := 50.0
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: float = e.near(c); if d < bd and randf() < 0.7: bd = d; b = e
	return b
func _strike3(c: Vector3) -> void:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if n >= 3 or e.near(c) > 22: continue
		n += 1; Fx.beam(c, e.center(), hero.trim, 0.14, 0.35); G.shots.damage(e, 90, e.center(), (e.center() - c).normalized(), {tag = "HORIZON"})
func _burst(c: Vector3, r: float, d: float, col: Color) -> void: G.shots.blast(c, r, d, col, {tag = ""})
## Homing bolts used by several upgrades.
func bolts(c: Vector3, n: int, d := 26.0) -> void:
	for i in n: var a := i * TAU / n; G.shots.fire(c, Vector3(sin(a), 1.1, cos(a)).normalized() * 30, G.RAINBOW[i % 7], {dmg = d, r = 0.1, life = 2.4, home = _near(c), turn = 6.0, long = 2.5, boom = 1.4})
func _pop(c: Vector3) -> void: G.shots.blast(c, 5.4 if has("nova") else 3.6, 75 if has("nova") else 38, G.RAINBOW[randi() % 7], {pop = true, tag = ""})

# ------------------------------------------------------------------ end of a run
func finish(win: bool) -> int:
	last_ups = got.keys(); earned = depth * 6 + G.kills / 4 + (80 if win else 0); light += earned; best = maxi(best, depth); if win: wins += 1
	save(); return earned
func buy_hero(i: int) -> bool:
	if light < HEROES[i].cost: return false
	light -= HEROES[i].cost; unlocked.append(HEROES[i].id); save(); return true
func buy_perk(i: int) -> bool:
	var p: Dictionary = PERKS[i]; var l: int = perks.get(p.id, 0)
	if l >= 3 or light < p.cost[l]: return false
	light -= p.cost[l]; perks[p.id] = l + 1; save(); return true
