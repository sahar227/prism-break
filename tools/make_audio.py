"""Synthesises every sound in PRISM BREAK. Run: python tools/make_audio.py"""
import numpy as np, subprocess, os, sys
from scipy.signal import butter, sosfilt, resample_poly
from scipy.io import wavfile
SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def sweep(f0, f1, d, k=4.0):
    x = t(d); f = f1 + (f0 - f1) * np.exp(-x * k / d)
    return 2 * np.pi * np.cumsum(f) / SR
def env(d, a=0.003, k=6.0):
    x = t(d); return np.minimum(x / a, 1) * np.exp(-x * k / d) * np.minimum((d - x) / 0.01, 1)
def filt(x, f, kind="low", o=2):
    return sosfilt(butter(o, np.clip(np.array(f) / (SR / 2), 1e-4, .99), kind, output="sos"), x)
def saw(ph): return 2 * ((ph / (2 * np.pi)) % 1) - 1
def sq(ph): return np.sign(np.sin(ph))
def mix(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[:len(x)] += x
    return o
def at(x, d): return np.concatenate([np.zeros(int(SR * d)), x])
def echo(x, d=0.09, fb=0.4, n=5, tail=True):
    o = np.zeros(len(x) + int(SR * d * n))
    for i in range(n + 1): s = int(SR * d * i); o[s:s + len(x)] += x * fb ** i
    return o
def drive(x, g): return np.tanh(x * g)
def verb(x, d=0.8, w=0.25):
    ir = noise(d) * np.exp(-t(d) * 6 / d); ir = filt(ir, 5000); ir /= np.sqrt((ir ** 2).sum())
    n = len(x) + len(ir); y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    o = np.zeros(n); o[:len(x)] = x; return o + y * w
def save(name, x, peak=0.85):
    x = np.asarray(x); x = x / (np.abs(x).max() + 1e-9) * peak
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (x * 32767).astype(np.int16))
def bell(f, d=0.6, k=6): 
    x = t(d); return (np.sin(2*np.pi*f*x + 2*np.sin(2*np.pi*f*2*x)*np.exp(-x*8/d)) ) * env(d, .002, k)

def sfx():
    s = save
    s("pixie", mix(sq(sweep(1700, 380, .11, 5)) * env(.11) * .5, np.sin(sweep(900, 140, .13, 6)) * env(.13), filt(noise(.04), 4000, "high") * env(.04) * .5))
    s("pixie_alt", mix(*[at(np.sin(sweep(600 + i * 150, 1500 + i * 200, .12, 3)) * env(.12), i * .035) for i in range(8)]))
    s("boom", drive(mix(np.sin(sweep(260, 38, .5, 9)) * env(.5, k=6) * 1.6, filt(noise(.35), 2600) * env(.35, k=8), sq(sweep(400, 60, .16, 6)) * env(.16) * .4), 2.2))
    s("boom_alt", drive(verb(mix(np.sin(sweep(190, 28, .9, 8)) * env(.9, k=5) * 1.8, filt(noise(.6), 1500) * env(.6, k=6), saw(sweep(700, 50, .4, 6)) * env(.4) * .4), .9, .3), 2.4))
    x = t(1.0); s("lance_charge", (saw(sweep(110, 110, 1)) * 0 + np.sin(2*np.pi*np.cumsum(180 + 900 * x ** 2) / SR) + .4 * saw(2*np.pi*np.cumsum(90 + 450 * x ** 2) / SR)) * x * np.minimum((1 - x) / .02, 1), .5)
    s("lance", drive(verb(mix(saw(sweep(3200, 90, .45, 9)) * env(.45, k=5), np.sin(sweep(1400, 50, .6, 9)) * env(.6, k=5) * 1.3, filt(noise(.25), 3000, "high") * env(.25) * .7), 1.0, .35), 1.7))
    s("gum", mix(np.sin(sweep(180, 620, .16, -3)) * env(.16, k=4), np.sin(sweep(300, 70, .22, 6)) * env(.22)))
    s("gum_bounce", np.sin(sweep(300, 760, .13, 2)) * env(.13, k=5), .6)
    x = t(2.2); s("blackhole", drive(mix(np.sin(2*np.pi*np.cumsum(40 + 30 * np.sin(x * 9) + 60 * x) / SR) * np.minimum(x * 4, 1), filt(noise(2.2), [200, 1800], "band") * (x / 2.2) ** 2) * np.minimum((2.2 - x) / .05, 1), 1.5))
    s("explode", drive(verb(mix(np.sin(sweep(170, 30, .6, 8)) * env(.6, k=5) * 1.6, filt(noise(.7), 1900) * env(.7, k=6)), .7, .3), 2.0))
    s("explode_big", drive(verb(mix(np.sin(sweep(130, 22, 1.6, 8)) * env(1.6, k=4) * 1.8, filt(noise(1.8), 1300) * env(1.8, k=5), at(filt(noise(1.0), 3500) * env(1.0, k=7) * .5, .12)), 1.6, .45), 2.2))
    s("hit", mix(np.sin(sweep(2400, 1500, .05)) * env(.05), filt(noise(.02), 5000, "high") * env(.02) * .5), .5)
    s("crit", mix(bell(2093, .16), bell(3136, .16) * .6), .6)
    s("kill", verb(mix(filt(noise(.12), 2500) * env(.12, k=7), np.sin(sweep(500, 90, .16, 5)) * env(.16), at(np.sin(sweep(700, 1600, .1, 2)) * env(.1) * .6, .03)), .4, .2))
    s("hurt", drive(mix(np.sin(sweep(320, 70, .25, 5)) * env(.25), filt(noise(.15), 1200) * env(.15)), 2.5), .8)
    s("dash", filt(noise(.32), [500, 5000], "band") * np.sin(np.pi * t(.32) / .32) ** 2 + np.sin(sweep(200, 900, .32, 2)) * env(.32) * .25)
    s("jump", mix(np.sin(sweep(220, 520, .13, 2)) * env(.13), filt(noise(.08), 2000) * env(.08) * .3), .5)
    s("djump", mix(np.sin(sweep(380, 980, .17, 2)) * env(.17), np.sin(sweep(570, 1470, .17, 2)) * env(.17) * .5), .55)
    s("slide", filt(noise(.55), [900, 3500], "band") * env(.55, .03, 4), .5)
    s("land", mix(np.sin(sweep(130, 50, .14)) * env(.14), filt(noise(.06), 900) * env(.06)), .5)
    s("slam", drive(verb(mix(np.sin(sweep(240, 30, .6, 8)) * env(.6, k=5) * 1.7, filt(noise(.4), 1100) * env(.4)), .7, .3), 2.0))
    s("step", mix(filt(noise(.05), 1500) * env(.05), np.sin(sweep(160, 80, .05)) * env(.05)), .25)
    s("grapple", mix(saw(sweep(300, 1500, .2, 2)) * env(.2, k=4) * .5, at(bell(1200, .15), .12)), .6)
    s("pickup", mix(bell(880, .25), at(bell(1318, .3), .06)), .5)
    s("weapon_get", verb(mix(*[at(bell(f, .7), i * .08) for i, f in enumerate([523, 659, 784, 1046, 1318])]), 1.0, .3))
    s("eshoot", mix(saw(sweep(700, 160, .2, 4)) * env(.2) * .6, np.sin(sweep(420, 120, .2)) * env(.2)), .55)
    x = t(.9); s("ebeam_charge", np.sin(2*np.pi*np.cumsum(500 + 900 * x) / SR) * (.5 + .5 * np.sign(np.sin(x * x * 150))) * x, .5)
    s("ebeam", drive(mix(saw(sweep(1500, 120, .35, 6)) * env(.35), filt(noise(.2), 2500, "high") * env(.2) * .5), 1.8), .7)
    s("spawn", verb(mix(np.sin(sweep(1800, 200, .4, 4)) * env(.4, .05, 4), at(np.sin(sweep(140, 45, .3, 5)) * env(.3), .25)), .5, .25), .6)
    s("wave_clear", verb(mix(*[at(bell(f, 1.6, 4), i * .07) for i, f in enumerate([392, 494, 587, 784, 988, 1175, 1568])], np.sin(sweep(90, 40, 1.2, 5)) * env(1.2) * 1.5, at(filt(noise(1.4), 3000, "high") * np.sin(np.pi * t(1.4) / 1.4) * .25, .05)), 1.8, .5))
    s("pad", mix(np.sin(sweep(180, 1100, .35, 2)) * env(.35, k=4), sq(sweep(90, 550, .35, 2)) * env(.35) * .25), .7)
    s("ring", verb(mix(bell(784, .5), at(bell(1175, .5), .05), filt(noise(.3), 2500, "high") * env(.3) * .4), .6, .3), .7)
    s("ui_hover", np.sin(sweep(900, 1100, .05)) * env(.05), .3)
    s("ui_click", mix(bell(1046, .15), at(bell(1568, .2), .05)), .5)
    x = t(1.9); r = saw(2*np.pi*np.cumsum(70 + 35 * np.sin(x * 2.2) + 10 * np.sin(x * 31)) / SR) + .6 * saw(2*np.pi*np.cumsum(104 + 50 * np.sin(x * 2.2)) / SR) + .5 * noise(1.9)
    s("roar", drive(verb(filt(r, [90, 1500], "band") * np.sin(np.pi * np.minimum(x / 1.9, 1)) ** .6, 1.2, .5), 3.0))
    s("stomp", drive(mix(np.sin(sweep(110, 28, .5, 7)) * env(.5) * 1.6, filt(noise(.25), 700) * env(.25)), 2))
    s("shield", mix(bell(1500, .12), bell(2240, .1) * .7, filt(noise(.05), 6000, "high") * env(.05)), .5)
    s("overdrive", verb(mix(*[at(saw(sweep(f, f * 2, .9, 2)) * env(.9, .02, 3) * .4, 0) for f in (110, 165, 220, 277)], np.sin(sweep(60, 30, 1)) * env(1) * 1.5, at(bell(1760, 1), .15)), 1.4, .5))
    s("switch", mix(filt(noise(.03), 3000, "high") * env(.03), at(np.sin(sweep(500, 900, .06)) * env(.06), .03)), .4)
    s("empty", sq(sweep(240, 200, .06)) * env(.06), .3)
    s("crack", drive(verb(mix(filt(noise(.5), 2500, "high") * env(.5, k=10), *[at(bell(rng.uniform(1200, 4000), .25) * .5, rng.uniform(0, .5)) for _ in range(12)], np.sin(sweep(200, 30, .8, 8)) * env(.8) * 1.3), 1.2, .4), 1.6))
    s("combo", mix(bell(1318, .2), at(bell(1760, .3), .05)), .5)
    x = t(1.0); s("rail", filt(noise(1.0), [600, 2400], "band") * (.7 + .3 * np.sin(2*np.pi*20 * x)) + .5 * saw(2*np.pi*110 * x) * .3 + .3 * np.sin(2*np.pi*440 * x), .4)
    s("orb", np.sin(sweep(700, 300, .25, 3)) * env(.25) + .4 * np.sin(sweep(1050, 450, .25, 3)) * env(.25), .5)
    s("combine", verb(drive(np.sin(sweep(30, 1200, 2.4, -4)) * (t(2.4) / 2.4) ** 1.5, 2), .5, .3))

def voice(only=None):
    es = r"C:\Program Files (x86)\eSpeak\command_line\espeak.exe"
    if not os.path.exists(es): print("eSpeak missing, skipping voice"); return
    lines = dict(v_welcome="Welcome to the prism break", v_boom="Boom box acquired", v_lance="Prism lance acquired",
        v_gum="Gum ball acquired", v_clear="Color restored", v_rampart="Warning. Rampart incoming", v_wyrm="Warning. Null worm incoming",
        v_boss="The A chromat has awoken", v_vivid="Vivid", v_blazing="Blazing", v_prismatic="Prismatic", v_over="Overdrive",
        v_win="The city is free", v_launch="Three. Two. One. Launch", v_low="Shields critical", v_lock="Sector locked",
        v_halo="Halo acquired", v_sun="Sun spray acquired", v_brood="Warning. Brood queen incoming", v_whirl="Warning. Whirly gig incoming",
        v_double="Warning. That one looks like you", v_eclipse="The eclipse has begun", v_fusion="Fusion",
        v_pulse="Pulsar acquired", v_flak="Confetti cannon acquired", v_goo="Gloop acquired", v_bee="Bee line acquired", v_ghost="Ghost light acquired",
        v_disco="Glitter ball acquired", v_volt="Live wire acquired", v_choir="Rocket choir acquired", v_toy="Toy box acquired")
    if only: lines = {k: lines[k] for k in only}
    tmp = os.path.join(os.environ.get("TEMP", "."), "pb_v.wav")
    for k, txt in lines.items():
        subprocess.run([es, "-v", "en-us+f3", "-s", "150", "-p", "58", "-w", tmp, txt], check=True)
        sr, x = wavfile.read(tmp); x = x.astype(float) / 32768
        x = resample_poly(x, SR, sr); n = np.arange(len(x)) / SR
        d1 = np.roll(x, int(.011 * SR)); d2 = np.roll(x, int(.019 * SR))
        y = x + .6 * d1 + .4 * d2 + .5 * x * np.sin(2 * np.pi * 180 * n)
        save(k, verb(drive(filt(y, 180, "high"), 1.8), .9, .3), .9)

# ---------- music ----------
def midi(n): return 440 * 2 ** ((n - 69) / 12)
class Track:
    def __init__(s, bpm, bars):
        s.b = 60 / bpm; s.n = int(round(SR * s.b * 4 * bars)); s.L = np.zeros(s.n); s.R = np.zeros(s.n); s.bars = bars
    def add(s, x, beat, g=1.0, pan=0.0, r=None):
        i = int(round(beat * s.b * SR)) % s.n; idx = (i + np.arange(len(x))) % s.n   # wrap tails: seamless loop
        np.add.at(s.L, idx, x * g * min(1, 1 - pan)); np.add.at(s.R, idx, (x if r is None else r) * g * min(1, 1 + pan))
    def duck(s, amt=.6):
        ph = (np.arange(s.n) / SR / s.b) % 1; g = 1 - amt * np.exp(-ph * 7); s.L *= g; s.R *= g
    def save(s, name, others=(), g=1.0):
        L, R = s.L.copy(), s.R.copy()
        for o in others: L += o.L; R += o.R
        m = np.stack([L, R], 1); m = np.tanh(m * g / np.percentile(np.abs(m), 99.7) * 1.1) * .82
        wavfile.write(os.path.join(OUT, name + ".wav"), SR, (m * 32767).astype(np.int16))
def supersaw(f, d, cut, a=.01, k=1.2, seed=0):
    r = np.random.default_rng(seed + int(f)); x = t(d); o = [np.zeros(len(x)), np.zeros(len(x))]
    for i, det in enumerate([-.11, -.06, 0, .05, .12]):
        w = saw(2 * np.pi * f * 2 ** (det / 12) * x + r.uniform(0, 6)); o[i % 2] += w; o[1 - i % 2] += w * .45
    e = np.minimum(x / a, 1) * np.exp(-x * k / d) * np.minimum((d - x) / .03, 1)
    return filt(o[0], cut) * e, filt(o[1], cut) * e
def pluck(f, d=.25, cut=3000): 
    x = t(d); w = saw(2*np.pi*f*x) + .5 * sq(2*np.pi*f*x*1.003); return (filt(w, cut) * np.exp(-x * 14) + filt(w, 700) * np.exp(-x * 8)) * np.minimum((d - x) / .01, 1)
KICK = drive(mix(np.sin(sweep(190, 44, .32, 9)) * env(.32, .001, 5) * 1.5, noise(.006) * .4), 1.8)
SNARE = mix(filt(noise(.2), 1500, "high") * env(.2, k=7), np.sin(sweep(280, 170, .12)) * env(.12) * .9)
CLAP = mix(*[at(filt(noise(.14), [900, 6000], "band") * env(.14, k=9), i * .011) for i in range(3)])
HAT = filt(noise(.05), 8000, "high") * env(.05); OHAT = filt(noise(.2), 7000, "high") * env(.2, k=5)
CRASH = filt(noise(1.8), 4500, "high") * env(1.8, k=5)
def bassnote(f, d, cut, g=2.0):
    x = t(d); w = saw(2*np.pi*f*x) + saw(2*np.pi*f*1.008*x) + np.sin(2*np.pi*f*x) * 1.4
    return drive(filt(w, cut), g) * np.minimum(x / .004, 1) * np.minimum((d - x) / .01, 1) * np.exp(-x * 1.5 / d)

def boss_music():
    bpm, bars = 156, 32
    P = [(33, [57, 60, 64]), (33, [57, 60, 65]), (29, [57, 60, 65]), (31, [55, 59, 62])]
    Q = [(33, [57, 60, 64]), (36, [55, 60, 64]), (29, [53, 57, 60]), (28, [56, 59, 64])]
    prog = P * 4 + Q * 4; d_, m_ = Track(bpm, bars), Track(bpm, bars); b = d_.b
    for bar in range(bars):
        root, ch = prog[bar]; o = bar * 4; drop = bar >= 16
        kicks = [0, 1.5, 2.5] if not drop else [0, 1, 2, 3]
        for k in kicks: d_.add(KICK, o + k, .6)
        for q in (1, 3): d_.add(SNARE, o + q, .6); d_.add(CLAP, o + q, .35)
        if not drop: d_.add(SNARE, o + 2.25, .2); d_.add(SNARE, o + 3.75, .25)
        for s in range(16): d_.add(HAT, o + s / 4, .15 * (1 + .7 * (s % 2)), .3 * (-1) ** s)
        if bar % 8 == 0: d_.add(CRASH, o, .5)
        if bar % 8 == 7:
            for i in range(8): d_.add(SNARE, o + 2 + i / 4, .15 + .05 * i)
        for s in range(16):
            if s % 8 in (0, 1, 3, 4, 6): m_.add(bassnote(midi(root + (12 if s % 8 == 3 else 0)), b * .24, 500 + 1500 * abs(np.sin(s * .7 + bar)), 3.5), o + s / 4, .33)
        seq = [ch[0] + 12, ch[1] + 12, ch[2] + 12, ch[1] + 24, ch[2] + 12, ch[1] + 12]
        for s in range(16): m_.add(echo(pluck(midi(seq[s % 6]), .18, 5000), b * .75, .3, 2), o + s / 4, .15, .5 * (-1) ** s)
        for i, n in enumerate(ch):
            l, r = supersaw(midi(n - 12), b * 4, 1800, a=.02, k=.7, seed=i); m_.add(l, o, .10, 0, r)
            if drop:
                for p in (0, .75, 1.5, 2.25, 3, 3.5): l, r = supersaw(midi(n + 12), b * .5, 5500, k=2.2, seed=i); m_.add(l, o + p, .09, 0, r)
    lead = [(0, 81, 3), (3, 79, 1), (4, 77, 3), (7, 76, 1), (8, 77, 2), (10, 81, 2), (12, 79, 2), (14, 83, 2)]
    for rep in (2, 3, 6, 7):
        for p, n, d in lead:
            l, r = supersaw(midi(n), b * d * .97, 4500, a=.02, k=.5, seed=9); m_.add(l, rep * 16 + p, .13, 0, r)
    m_.duck(.5); d_.save("mus_boss", [m_], 1.1)

# Two action songs. Each renders a drive layer (menus, market, between fights: drums, bass, muted guitar) and a combat
# layer that plays in sync on top (full kit, open guitars, growl bass, lead). Sections: R riff, H hook, B build.
def beats(*bars):   # each bar is [(note, length), ...] and must add up to 4 beats
    out = []
    for i, b in enumerate(bars):
        q = 0
        for n, d in b: out.append((i * 4 + q, n, d)); q += d
        assert abs(q - 4) < 1e-6, (i, q)
    return out
SONGS = {
    "a": dict(bpm=174, dnb=True, form="RHHBHH", prog=[(40, 0), (40, 0), (36, 1), (36, 1), (43, 1), (43, 1), (38, 1), (38, 1)],   # Em C G D: heroic drum & bass
        hook=beats([(76, .5), (79, .5), (83, 1), (81, .5), (83, .5), (86, 1)], [(83, .75), (81, .75), (79, .5), (76, 1), (79, .5), (81, .5)],
                   [(84, 1), (83, .5), (79, .5), (76, 1), (79, 1)], [(84, .75), (86, .75), (84, .5), (83, 1), (79, 1)],
                   [(83, .5), (86, .5), (91, 1), (90, .5), (86, .5), (83, 1)], [(86, .75), (83, .75), (81, .5), (79, 1), (81, .5), (83, .5)],
                   [(81, 1), (78, .5), (81, .5), (86, 1.5), (84, .5)], [(83, .75), (81, .75), (78, .5), (81, 1), (78, 1)])),
    "b": dict(bpm=150, dnb=False, form="RHBHH", prog=[(45, 0), (41, 1), (36, 1), (43, 1)] * 2,   # Am F C G: four-on-the-floor electro-rock
        hook=beats([(81, .5), (81, .5), (84, .5), (88, 1), (86, .5), (84, 1)], [(84, .75), (81, .75), (77, .5), (81, 1), (84, 1)],
                   [(88, .5), (88, .5), (86, .5), (84, 1), (79, .5), (84, 1)], [(86, .75), (83, .75), (79, .5), (83, 1), (86, 1)],
                   [(81, .5), (81, .5), (84, .5), (88, 1), (91, .5), (88, 1)], [(89, .75), (88, .75), (84, .5), (81, 1), (84, 1)],
                   [(88, .5), (91, .5), (88, .5), (84, 1), (86, .5), (88, 1)], [(86, .75), (88, .75), (86, .5), (83, 1), (79, 1)]))}
def guitar(root, d, mute, seed=0):   # power chord through an amp: root, fifth, octave, all driven together, then a cabinet
    x = t(d); r = np.random.default_rng(seed); o = np.zeros(len(x))
    for n, g in ((0, 1), (7, .8), (12, .6)):
        for det in (-.07, .06): o += g * saw(2 * np.pi * midi(root + n + det) * x + r.uniform(0, 6))
    e = np.exp(-x * (22 if mute else 1.6)); y = drive(filt(o * e, 1500 if mute else 5000), 4.5)
    return filt(filt(y, 95, "high"), 2600 if mute else 4600) * np.minimum(x / .002, 1) * np.minimum((d - x) / .012, 1) * (np.exp(-x * 7) if mute else 1)
def growl(f, d, rate, g=3.5):   # detuned saws with a moving filter: the drum & bass reese
    x = t(d); w = saw(2*np.pi*f*x) + saw(2*np.pi*f*1.012*x) + saw(2*np.pi*f*.991*x); m = .5 + .5 * np.sin(2*np.pi*rate*x - 1.3)
    return (drive(filt(w, 450) * (1 - m) + filt(w, 2600) * m, g) * .8 + np.sin(2*np.pi*f*x) * .7) * np.minimum(x / .004, 1) * np.minimum((d - x) / .012, 1)
def song(k):
    S = SONGS[k]; form = S["form"]; bars = 8 * len(form); dr, hot, gtr, bas, lead = [Track(S["bpm"], bars) for _ in range(5)]; low, b = Track(S["bpm"], bars), dr.b; dnb = S["dnb"]
    hk = drive(mix(KICK, filt(noise(.012), 3000, "high") * .8), 1.6); sn = drive(mix(SNARE, CLAP * .6, np.sin(sweep(330, 190, .1)) * env(.1) * .7), 1.7); ride = filt(noise(.25), 6000, "high") * env(.25, k=6)
    tom = lambda f: drive(np.sin(sweep(f * 1.8, f, .25, 6)) * env(.25, .002, 5) * 1.4, 1.5); ck = {}
    G = lambda r, d, m, s: ck.setdefault((r, round(d, 3), m, s), guitar(r, d, m, s))
    for bar in range(bars):
        sec = form[bar // 8]; root, major = S["prog"][bar % 8]; o = bar * 4; fill = bar % 8 == 7; third = 4 if major else 3
        kicks = ([0, 2.5] if bar % 2 == 0 else [0, 1.5, 2.5]) if dnb else [0, 1, 2, 3]
        if sec == "B": kicks = [0, 2] if bar % 8 < 4 else [0, 1, 2, 3]
        # drive layer: always pushing, just without the top end
        for q in kicks: dr.add(hk, o + q, .62)
        for q in (1, 3): dr.add(sn, o + q, .30)
        for q in range(8): dr.add(HAT, o + q / 2, .26 if q % 2 else .16, .2)
        for q in range(8): low.add(bassnote(midi(root - 12 if root > 40 else root), b * .42, 900, 2.6), o + q / 2, .30)
        for q in range(4):
            for h in (0, .5, .75): low.add(G(root, b * .24, True, 1), o + q + h, .13, -.35); low.add(G(root, b * .24, True, 2), o + q + h, .13, .35)
        # combat layer: kit
        for q in kicks: hot.add(hk, o + q, .5)
        if sec != "B" or bar % 8 < 4:
            for q in (1, 3): hot.add(sn, o + q, .72)
            if dnb:
                for q in (1.75, 2.25, 3.75): hot.add(sn, o + q, .16)
        else:
            step = {4: 1, 5: .5, 6: .25, 7: .25}[bar % 8]
            for i in range(int(4 / step)): hot.add(sn, o + i * step, .2 + .4 * ((bar % 8 - 4) * 4 + i * step) / 16)
            hot.add(filt(noise(b * 4), [600 + 900 * (bar % 8 - 3), 9000], "band") * np.linspace(.2, 1, int(SR * b * 4)), o, .05 * (bar % 8 - 3))
        for q in range(16): hot.add(HAT, o + q / 4, .17 * (1.7 if q % 4 == 2 else 1), .35 * (-1) ** q)
        if sec == "H":
            for q in range(4): hot.add(ride, o + q, .20, -.3)
        if bar % 8 == 0 or (sec == "H" and bar % 4 == 0): hot.add(CRASH, o, .5, .2)
        if fill and sec != "B":
            for i, f in enumerate((210, 210, 160, 160, 120, 120, 90, 90)): hot.add(tom(f), o + 2 + i / 4, .5, .5 - i / 8)
        # combat layer: guitars, bass, lead
        if sec == "H": hits = [(0, 1.4), (1.5, .9), (2.5, .9), (3.5, .45)] if not dnb else [(0, 1.9), (2, 1.4), (3.5, .45)]
        elif sec == "R": hits = [(0, .7), (1.5, .45), (2.75, .7), (3.5, .45)]
        else: hits = [(0, 3.8)]
        for p_, d in hits:
            for s_, pan in ((3, -.6), (4, .6)): gtr.add(G(root, b * d, False, s_), o + p_, .20, pan)
            for i, n in enumerate((0, third, 7)): l, r = supersaw(midi(root + 24 + n), b * min(d, 1.2), 6500, a=.003, k=1.8, seed=i); gtr.add(l, o + p_, .075, 0, r)
        if sec != "B":
            for p_, d, rt in ([(0, .7, 4), (.75, .7, 6), (1.5, .95, 8), (2.5, .7, 6), (3.25, .7, 12)] if dnb else [(q / 2, .45, 5) for q in range(8)]):
                f = midi(root - 12 if root > 40 else root); bas.add(growl(f, b * d, rt / b / 4), o + p_, .30)
        if sec == "R":   # riff: fast minor-pentatonic arpeggio, hard and dry
            for q in range(16):
                n = root + 24 + [0, 7, 12, 7, third + 12, 12, 7, 12][q % 8]
                if q % 8 != 6: lead.add(echo(drive(pluck(midi(n), .16, 6000), 2.2), b * .75, .22, 2), o + q / 4, .11, .4 * (-1) ** q)
        if sec == "H":
            for p_, n, d in S["hook"]:
                if p_ // 4 == bar % 8:
                    q = bar // 8 * 32 + p_; l, r = supersaw(midi(n), b * d * .96, 7500, a=.003, k=.7, seed=5); l, r = drive(l, 1.6), drive(r, 1.6); lead.add(echo(l, b * .75, .22, 2), q, .20, 0, echo(r, b * .75, .22, 2))
                    x = t(b * d * .92); lead.add(filt(sq(2 * np.pi * midi(n - 12) * x), 3200) * np.exp(-x * 2) * np.minimum((b * d * .92 - x) / .02, 1), q, .09)
    for x, a in ((low, .5), (gtr, .4), (bas, .5), (lead, .2)): x.duck(a)
    dr.save("mus_%s_calm" % k, [low], 1.1); hot.save("mus_%s_hot" % k, [gtr, bas, lead], 1.25)

def extra():
    click = lambda f, d: mix(filt(noise(d), [f, f * 3], "band") * env(d, .001, 9), np.sin(2 * np.pi * f * .5 * t(d)) * env(d, .001, 12) * .6)
    save("reload_out", mix(click(1800, .07), at(click(900, .09), .06), at(filt(noise(.16), 2500, "high") * env(.16, .05, 5) * .4, .05)), .6)
    save("reload_in", mix(click(700, .11), at(click(2400, .06), .09), at(np.sin(sweep(500, 1100, .12)) * env(.12) * .35, .1)), .7)
    beat = lambda g: np.sin(sweep(95, 42, .2, 7)) * env(.2, .004, 5) * g
    save("heart", mix(beat(1.0), at(beat(.7), .17)), .9)

os.makedirs(OUT, exist_ok=True)
def update():   # sounds added with the second pair of guns, the new bosses and fusions
    save("halo", mix(filt(noise(.3), [1200, 5000], "band") * env(.3, .02, 5) * .5, np.sin(sweep(520, 1400, .3, 2)) * env(.3, k=6) * .7, bell(1568, .3) * .4), .6)
    n = int(1.0 * SR); y = filt(noise(1.2), [300, 2600], "band")[:n + 4800]; f = np.linspace(0, 1, 4800); y[:4800] = y[:4800] * f + y[n:n + 4800] * (1 - f); y = y[:n]; q = np.arange(n) / SR
    save("sun", y * (.75 + .25 * np.sin(2 * np.pi * 14 * q)) + .25 * np.sin(2 * np.pi * 90 * q), .5)
    save("fusion", verb(mix(*[at(bell(z, 1.2, 4), i * .06) for i, z in enumerate([392, 523, 659, 784, 1046, 1318, 1568])], np.sin(sweep(60, 240, .5, -2)) * env(.5) * 1.2), 1.4, .4))
    voice(["v_halo", "v_sun", "v_brood", "v_whirl", "v_double", "v_eclipse", "v_fusion"])

def arsenal():   # the nine guns inspired by arena shooters and toy-box shooters
    save("pulse", drive(mix(saw(sweep(2400, 240, .28, 7)) * env(.28, k=6) * .6, np.sin(sweep(900, 110, .3, 7)) * env(.3), bell(1864, .2) * .25), 1.6), .7)
    x = t(.45); save("pulse_orb", mix(np.sin(2*np.pi*np.cumsum(220 + 90 * np.sin(x * 60)) / SR) * env(.45, .01, 4), np.sin(sweep(140, 420, .45, -2)) * env(.45) * .6), .7)
    save("pulse_boom", drive(verb(mix(np.sin(sweep(90, 700, .25, -3)) * env(.25, .01, 1) * .7, at(np.sin(sweep(240, 26, 1.1, 8)) * env(1.1, k=5) * 1.8, .2), at(filt(noise(.8), 2400) * env(.8, k=6), .2), at(bell(622, 1.0) * .4, .2)), 1.2, .4), 2.0))
    save("flak", drive(mix(np.sin(sweep(320, 45, .35, 9)) * env(.35) * 1.4, filt(noise(.3), 4200) * env(.3, k=9), *[at(filt(noise(.03), 5000, "high") * env(.03) * .5, .03 + i * .022) for i in range(7)]), 2.0))
    save("goo", mix(np.sin(sweep(140, 520, .14, -4)) * env(.14, k=3), filt(noise(.12), [300, 1200], "band") * env(.12) * .6, at(np.sin(sweep(420, 160, .1)) * env(.1) * .6, .08)), .7)
    save("goo_stick", mix(filt(noise(.12), [200, 900], "band") * env(.12), np.sin(sweep(260, 90, .12)) * env(.12)), .5)
    x = t(.1); save("bee", mix(saw(sweep(980, 420, .1, 3)) * env(.1) * .5, sq(2 * np.pi * 230 * x) * env(.1) * .25, filt(noise(.03), 5000, "high") * env(.03) * .5), .55)
    save("tag", mix(bell(1318, .12), at(bell(1318, .12), .09), at(bell(1976, .3), .18)), .6)
    x = t(.3); save("ghost", verb(mix(np.sin(2*np.pi*np.cumsum(1300 * np.exp(-x * 5) + 260 + 40 * np.sin(x * 90)) / SR) * env(.3, k=5), filt(noise(.2), [1500, 6000], "band") * env(.2) * .35), .6, .4), .65)
    save("glass", verb(mix(*[at(bell(z, .8, 5), i * .03) for i, z in enumerate([1568, 2093, 2637, 3136])]), .9, .35), .6)
    save("glitter", mix(*[at(bell(z, .22, 7) * (1 - i * .12), i * .028) for i, z in enumerate([2637, 2093, 2349, 1760])], np.sin(sweep(1200, 200, .16, 6)) * env(.16)), .6)
    n = int(.8 * SR); x = np.arange(n) / SR; b = np.sign(np.sin(2*np.pi*100*x)) * .5 + saw(2*np.pi*205*x) * .4 + filt(rng.uniform(-1, 1, n), 3000, "high") * (np.sin(2*np.pi*50*x) > .3) * .9
    fd = np.minimum(np.minimum(x, x[::-1]) / .004, 1); save("volt", b * fd, .5)
    x = t(.7); save("volt_ball", drive(mix(saw(2*np.pi*np.cumsum(110 + 70 * np.sin(x * 40)) / SR) * env(.7, .02, 3), filt(noise(.7), 3500, "high") * (rng.uniform(0, 1, len(x)) > .6) * env(.7, .01, 4)), 1.5), .7)
    save("rocket", drive(mix(filt(noise(.5), [250, 2600], "band") * env(.5, .01, 4), np.sin(sweep(260, 60, .3, 6)) * env(.3) * 1.2), 1.8), .75)
    save("nuke", drive(verb(mix(filt(noise(1.2), [120, 1600], "band") * env(1.2, .05, 2.5), saw(sweep(60, 180, 1.2, -1)) * env(1.2, .05, 2.5) * .5, at(bell(523, .5), .05) * .5), .8, .3), 1.8))
    tick = lambda: mix(filt(noise(.02), 3500, "high") * env(.02), np.sin(sweep(1800, 900, .02)) * env(.02) * .5)
    save("toy", mix(*[at(tick(), i * .035) for i in range(6)], at(np.sin(sweep(240, 720, .2, -2)) * env(.2, k=4), .06)), .65)
    save("toy_hop", np.sin(sweep(420, 900, .08, 2)) * env(.08, k=4), .4)
    save("drone", mix(sq(sweep(1500, 700, .07, 3)) * env(.07) * .4, np.sin(sweep(1100, 500, .08)) * env(.08)), .4)
    x = t(.26); q = saw(2*np.pi*np.cumsum(330 - 130 * x / .26 + 25 * np.sin(x * 150)) / SR); save("quack", drive(filt(q, [700, 2600], "band") * np.sin(np.pi * np.minimum(x / .26, 1)) ** .5, 3.0), .8)
    riff = [(0, 220), (.13, 220), (.26, 440), (.39, 330), (.52, 392), (.65, 440)]
    save("disco", verb(mix(*[at(mix(np.sin(sweep(150, 45, .13, 8)) * env(.13) * 1.2, filt(saw(2*np.pi*f*t(.12)), 1800) * env(.12, k=4) * .7), z) for z, f in riff], *[at(filt(noise(.05), 7000, "high") * env(.05) * .5, .065 + i * .13) for i in range(6)]), .5, .2), .8)
    voice(["v_pulse", "v_flak", "v_goo", "v_bee", "v_ghost", "v_disco", "v_volt", "v_choir", "v_toy"])

JOBS = {"update": update, "arsenal": arsenal, "sfx": sfx, "voice": voice, "extra": extra, "boss": boss_music, "song_a": lambda: song("a"), "song_b": lambda: song("b")}   # pass names to render only those
for j in sys.argv[1:] or JOBS: JOBS[j]()
print(len(os.listdir(OUT)), "files")
