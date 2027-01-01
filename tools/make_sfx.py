"""Synthétise les bruitages et la boucle de fin de partie dans assets/sfx/ (les autres musiques sont dans assets/music/), sans aucun échantillon. Usage : python3 tools/make_sfx.py (numpy requis)."""
import wave
from pathlib import Path
import numpy as np

SR = 32000
OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx"
rng = np.random.default_rng(7)


def t(d):
    return np.arange(int(SR * d)) / SR


def env(d, attack=0.002, decay=0.05):
    x = t(d)
    return np.minimum(1, x / attack) * np.exp(-np.maximum(0, x - attack) / decay)


def sweep(d, f0, f1, shape="sine"):
    k = np.linspace(0, 1, int(SR * d))
    phase = 2 * np.pi * np.cumsum(f0 * (f1 / f0) ** k) / SR
    s = np.sin(phase)
    return np.sign(s) * 0.6 if shape == "square" else (2 / np.pi * np.arcsin(s) if shape == "tri" else s)


def noise(d, lo, hi):
    n = int(SR * d)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    x = np.fft.irfft(spec, n)
    return x / np.abs(x).max()


def hump(d, peak):
    k = np.linspace(0, 1, int(SR * d))
    return np.where(k < peak, k / peak, (1 - k) / (1 - peak)) ** 1.6


def mix(*parts):
    n = max(len(p) + int(SR * at) for at, p in parts)
    x = np.zeros(n)
    for at, p in parts:
        i = int(SR * at)
        x[i:i + len(p)] += p
    return x


def save(name, x, level, drive=1.0):
    x = np.tanh(x / np.abs(x).max() * drive)
    fade = min(len(x), int(SR * 0.008))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x / np.abs(x).max() * level * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def bell(freqs, d):
    """Métal : partiels inharmoniques (fréquence, force, déclin)."""
    return sum(a * np.sin(2 * np.pi * f * t(d) + i) * env(d, .001, dec) for i, (f, a, dec) in enumerate(freqs))


def bronze(base, d=.5, bright=1.0):
    return bell([(base, 1, .12), (base * 1.59, .8, .09), (base * 2.32, .7, .07), (base * 3.38, .5 * bright, .05), (base * 4.42, .35 * bright, .03), (base * .5, .5, .14)], d)


def lowpass(x, f):
    n = len(x)
    s = np.fft.rfft(x)
    s *= 1 / (1 + (np.fft.rfftfreq(n, 1 / SR) / f) ** 4)
    return np.fft.irfft(s, n)


def crowd(d, vowels, men=26, base=(95, 150), spread=.05, glide=None):
    """Chœur d'hommes : dents de scie désaccordées, filtrées par des formants qui glissent d'une voyelle à l'autre."""
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    out = np.zeros(n)
    for _ in range(men):
        f = rng.uniform(*base) * (1 + .012 * np.sin(2 * np.pi * rng.uniform(4, 6) * t(d) + rng.uniform(0, 6)))
        if glide is not None:
            f = f * glide(k)
        ph = np.cumsum(f) / SR + rng.random()
        saw = (ph % 1) * 2 - 1
        late = int(rng.uniform(0, spread) * SR)
        out += np.concatenate([np.zeros(late), saw[:n - late]]) * rng.uniform(.6, 1)
    out += noise(d, 300, 3000) * np.abs(out).max() * .25
    size, hop = 1024, 256
    win = np.hanning(size)
    res = np.zeros(n + size)
    f = np.fft.rfftfreq(size, 1 / SR)
    for i in range(0, n - size, hop):
        u = i / n * (len(vowels) - 1)
        a, b = vowels[int(u)], vowels[min(int(u) + 1, len(vowels) - 1)]
        fm = [x + (y - x) * (u - int(u)) for x, y in zip(a, b)]
        h = sum(g * np.exp(-((f - c) / w) ** 2) for c, w, g in zip(fm, (110, 140, 260), (1, .7, .3))) + .02
        res[i:i + size] += np.fft.irfft(np.fft.rfft(out[i:i + size] * win) * h, size) * win
    res = res[:n]
    return res / np.abs(res).max()


A, O, OU, E = (730, 1100, 2450), (480, 880, 2400), (310, 700, 2250), (480, 1750, 2500)


def reverb(x, d=1.2, wet=.3, lo=200, hi=2600):
    n = int(SR * d)
    ir = noise(d, lo, hi) * np.exp(-np.linspace(0, 6, n))
    m = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    y /= np.abs(y).max()
    out = np.zeros(m)
    out[:len(x)] = x / np.abs(x).max()
    return out + y * wet


OUT.mkdir(parents=True, exist_ok=True)
for old in OUT.glob("*.wav"):
    old.unlink()

# --- Mêlée
save("swing", noise(.13, 700, 2600) * hump(.13, .35), .45)
save("swing_heavy", noise(.26, 260, 1500) * hump(.26, .45), .6)
save("hit", mix((0, sweep(.11, 210, 70) * env(.11, .001, .035)), (0, noise(.07, 900, 4200) * env(.07, .001, .013) * .7), (.004, bronze(1500, .12) * .12)), .8, 1.6)
save("hit_king", mix((0, sweep(.16, 230, 55) * env(.16, .001, .055) * 1.2), (0, noise(.09, 800, 5200) * env(.09, .001, .018) * .8), (.003, bronze(1050, .25) * .22),
                     (.008, noise(.12, 200, 900) * env(.12, .002, .035) * .6)), .9, 1.9)
save("hit_heavy", mix((0, sweep(.32, 180, 36) * env(.32, .001, .11) * 1.3), (0, noise(.13, 600, 5000) * env(.13, .001, .028) * .8), (.006, bronze(620, .4) * .22),
                      (.012, noise(.26, 110, 700) * env(.26, .003, .08) * .7)), .95, 2.3)
save("block", mix((0, bronze(760, .3, .6)), (0, sweep(.09, 200, 90) * env(.09, .001, .03) * 1.0), (0, noise(.03, 1500, 6000) * env(.03, .001, .007) * .7)), .7, 1.2)
save("block_king", mix((0, bronze(520, .5, .8)), (0, sweep(.16, 190, 60) * env(.16, .001, .06) * 1.5), (0, noise(.05, 1200, 7000) * env(.05, .001, .012))), .85, 1.5)
save("arrow_block", mix((0, bronze(1700, .16, .7) * .8), (0, noise(.03, 1800, 7000) * env(.03, .001, .006)), (.002, sweep(.05, 420, 180, "tri") * env(.05, .001, .016))), .6, 1.2)
save("shield_break", mix((0, bronze(430, .5, 1.2) * .8), (0, noise(.3, 500, 4000) * env(.3, .001, .06)), (.05, noise(.2, 400, 2500) * env(.2, .001, .04) * .7)), .8, 1.6)
save("death", mix((0, crowd(.24, [A, O], 2, (120, 170), .01, lambda k: 1.15 - .45 * k) * env(.24, .008, .07)), (.05, noise(.12, 150, 900) * env(.12, .002, .03) * .8)), .6, 1.2)
save("ally_death", mix((0, crowd(.42, [A, O, OU], 2, (100, 125), .01, lambda k: 1.1 - .4 * k) * env(.42, .01, .14)), (.16, bronze(640, .3, .5) * .25), (.14, noise(.16, 120, 700) * env(.16, .002, .05) * .7)), .7, 1.2)
save("king_death", reverb(mix((0, bronze(210, 1.2, .6) * 1.1), (0, sweep(.9, 110, 32) * env(.9, .001, .32) * 1.4), (.02, crowd(.9, [A, O, OU], 14, (90, 130), .1, lambda k: 1.05 - .3 * k) * hump(.9, .2) * .8)), 1.4, .4), .9, 1.5)
save("new_king", reverb(mix((0, bronze(392, .9) * .8), (.16, bronze(587, .9) * .8), (.32, crowd(.7, [A, OU], 20, (110, 165)) * hump(.7, .25))), 1.0, .3), .8, 1.2)
save("disc", mix((0, noise(.3, 900, 3800) * hump(.3, .3) * (1 + .6 * np.sin(2 * np.pi * 26 * t(.3)))), (.02, bronze(980, .3) * .3)), .6)
save("bow", mix((0, sweep(.2, 190, 120, "tri") * env(.2, .001, .06)), (0, noise(.05, 900, 4000) * env(.05, .001, .012)), (.02, noise(.2, 1500, 5000) * hump(.2, .2) * .5)), .7, 1.3)
save("dash", mix((0, noise(.24, 300, 2600) * hump(.24, .25)), (0, sweep(.16, 130, 60) * env(.16, .004, .06) * .6)), .55)
clang = bell([(1180, 1, .26), (1873, .8, .20), (2741, .7, .15), (3987, .5, .10), (590, .6, .32), (5210, .35, .05), (295, .4, .3)], 1.0)
save("parry", reverb(mix((0, clang), (0, noise(.05, 2000, 9000) * env(.05, .001, .012) * 1.6), (0, sweep(.22, 240, 48) * env(.22, .001, .08) * 1.9)), .9, .22, 800, 6000), .92, 1.5)

# --- Troupe
save("posture", mix(*[(rng.uniform(0, .07), bronze(rng.uniform(420, 700), .3, .5) * rng.uniform(.3, .6)) for _ in range(12)],
                    (.02, sweep(.2, 120, 50) * env(.2, .002, .07) * 1.6), (0, crowd(.24, [O, A], 16, (100, 150), .02) * env(.24, .02, .09) * .9)), .85, 1.4)
save("line", mix(*[(k * .13 + rng.uniform(0, .03), noise(.09, 90, 700) * env(.09, .001, .03)) for k in range(3) for _ in range(5)], (.26, crowd(.22, [O, OU], 14, (100, 150), .02) * env(.22, .01, .09) * 1.2)), .75, 1.3)
save("volley", mix(*[(rng.uniform(0, .22), noise(.34, 700, 3600) * hump(.34, .22) * rng.uniform(.3, .8)) for _ in range(16)], (0, crowd(.34, [E, A], 18, (110, 160), .04) * env(.34, .02, .14) * 1.3)), .85, 1.2)
save("arrows", mix(*[(rng.uniform(0, .16), sweep(.06, 260, 150, "tri") * env(.06, .001, .015) * .5) for _ in range(6)], *[(.03 + rng.uniform(0, .16), noise(.42, 1400, 5200) * hump(.42, .3) * rng.uniform(.2, .5)) for _ in range(8)]), .5)
save("land", mix((0, noise(.05, 300, 2400) * env(.05, .001, .012)), (0, sweep(.06, 300, 130, "tri") * env(.06, .001, .016) * .7)), .5)
# « Alala », le cri de guerre grec : trois syllabes, séparées par deux creux.
lala = 1 - .8 * sum(np.exp(-((t(.95) - c) / .035) ** 2) for c in (.27, .52))
alala = mix((0, crowd(.95, [A, A, A, A], 40, (92, 150), .06, lambda k: 1 + .12 * np.sin(np.pi * k)) * hump(.95, .22) * lala), (0, sweep(.4, 95, 38) * env(.4, .001, .16) * .9),
           *[(rng.uniform(0, .05), bronze(rng.uniform(300, 520), .4, .4) * .10) for _ in range(8)])
save("warcry", reverb(alala, 1.3, .35), .95, 1.7)

# --- Monde
save("thunder", mix((0, noise(.12, 1200, 9000) * env(.12, .001, .03) * 1.6), (0, noise(1.3, 40, 700) * env(1.3, .004, .32) * 1.4), (.09, noise(.5, 200, 3000) * env(.5, .002, .1) * .8), (0, sweep(.6, 110, 30) * env(.6, .001, .2))), .92, 2.0)
save("fire", mix((0, noise(.9, 90, 1500) * env(.9, .02, .24) * 1.2), (0, sweep(.3, 150, 40) * env(.3, .001, .1)), (0, bronze(1900, .12) * .25), *[(rng.uniform(.05, .7), noise(.02, 1500, 7000) * env(.02, .001, .005) * rng.uniform(.2, .6)) for _ in range(20)]), .8, 1.5)
save("slam", mix((0, sweep(.6, 115, 26) * env(.6, .001, .2) * 1.5), (0, noise(.5, 70, 900) * env(.5, .001, .13)), *[(rng.uniform(.08, .4), noise(.05, 400, 2600) * env(.05, .001, .012) * rng.uniform(.1, .35)) for _ in range(12)]), .95, 2.0)
save("boom", mix((0, sweep(.22, 130, 45) * env(.22, .001, .07)), (0, noise(.2, 150, 1800) * env(.2, .001, .05) * .8)), .75, 1.6)
growl = lowpass(crowd(1.5, [OU, O, A, OU], 6, (38, 52), .02, lambda k: 1 + .5 * np.sin(np.pi * k)), 1500)
save("boss", reverb(mix((0, growl * hump(1.5, .3) * 1.3), (0, sweep(.9, 60, 28) * env(.9, .01, .4)), (.05, noise(1.4, 60, 420) * hump(1.4, .4) * .5)), 1.3, .4), .95, 2.0)
save("charge", mix(*[(k * .11, mix((0, sweep(.14, 100, 42) * env(.14, .001, .05)), (0, noise(.09, 100, 900) * env(.09, .001, .03) * .7)) * (.5 + k * .08)) for k in range(7)]), .85, 1.6)
save("boss_death", reverb(mix((0, growl[::-1] * hump(1.5, .1)), (.55, sweep(.9, 110, 24) * env(.9, .001, .3) * 1.8), (.55, noise(.8, 60, 1200) * env(.8, .001, .2) * 1.2)), 1.4, .35), .95, 1.9)
save("build", mix(*[(k * .10 + rng.uniform(0, .03), mix((0, noise(.12, 90, 900) * env(.12, .001, .035)), (0, sweep(.1, 140, 60) * env(.1, .001, .035)))) for k in range(5)], (.44, sweep(.3, 100, 36) * env(.3, .001, .1) * 1.4)), .8, 1.5)
save("collapse", mix(*[(rng.uniform(0, .6) ** 1.3, noise(.16, 110, 1500) * env(.16, .001, .04) * rng.uniform(.4, 1)) for _ in range(26)], (0, sweep(.6, 105, 30) * env(.6, .002, .2) * 1.6)), .88, 1.7)
save("leap", mix((0, crowd(.2, [O, E], 2, (70, 95), .01, lambda k: 1 + .5 * k) * env(.2, .01, .07)), (0, noise(.2, 500, 2200) * hump(.2, .4) * .5)), .6, 1.4)

# --- Signes et interface
lyre = lambda f, d=.7: sum(np.sin(2 * np.pi * f * k * t(d)) * env(d, .002, .22 / k ** .7) / k ** 1.3 for k in range(1, 7))
save("drop", mix((0, lyre(880)), (.07, lyre(1175) * .8), (.14, lyre(1760) * .6)), .5)
save("pickup", reverb(mix((0, lyre(587)), (.05, lyre(880)), (.10, lyre(1175)), (0, noise(.4, 1500, 7000) * hump(.4, .3) * .3)), .7, .2, 800, 6000), .65)
save("denied", mix((0, sweep(.12, 175, 150, "tri") * env(.12, .003, .04)), (.10, sweep(.18, 140, 116, "tri") * env(.18, .003, .06))), .6, 1.4)
save("ui", mix((0, sweep(.05, 520, 380, "tri") * env(.05, .001, .013)), (0, noise(.02, 900, 4000) * env(.02, .001, .004) * .5)), .4)
save("buy", mix((0, bronze(1320, .3) * .7), (.06, bronze(1760, .3) * .6), (0, sweep(.08, 260, 160, "tri") * env(.08, .001, .025))), .6)
save("boon", reverb(mix(*[(i * .09, lyre(f, 1.1)) for i, f in enumerate([293.7, 440, 587.3, 698.5, 880])], (.1, crowd(1.2, [OU, O], 16, (145, 149), .1) * hump(1.2, .4) * .35)), 1.2, .3), .7)
save("unlock", reverb(mix(*[(i * .11, lyre(f, 1.0) + bronze(f * 2, 1.0) * .12) for i, f in enumerate([440, 587.3, 740, 880])], (.44, sweep(.3, 110, 50) * env(.3, .001, .1))), 1.0, .28), .75)


def horn(f, d, swell=.2):
    """Salpinx : cuivre droit, attaque lente, souffle."""
    vib = 1 + .006 * np.sin(2 * np.pi * 5.2 * t(d)) * np.minimum(1, t(d) / .5)
    ph = 2 * np.pi * np.cumsum(f * vib * (1 - .06 * np.exp(-t(d) / .04))) / SR
    e = np.minimum(1, t(d) / .06) * np.minimum(1, (d - t(d)) / .18)
    b = np.minimum(1, t(d) / swell)
    return sum(np.sin(ph * k) / k ** (1.7 - .6 * b) for k in range(1, 14)) * e + noise(d, 500, 2500) * e * .05


save("wave_start", reverb(mix((0, horn(146.8, .5)), (.5, horn(146.8, .22)), (.74, horn(220, 1.3) * 1.1), (.74, horn(146.8, 1.3) * .5), (.74, sweep(.5, 90, 36) * env(.5, .001, .18) * 1.5)), 1.5, .4), .85, 1.3)
save("wave_won", reverb(mix((0, horn(220, .22)), (.22, horn(293.7, .22)), (.44, horn(440, 1.1)), (.44, horn(293.7, 1.1) * .6), (.44, alala * .9)), 1.4, .35), .85, 1.4)
save("defeat", reverb(mix((0, horn(146.8, .9)), (.8, horn(138.6, .9)), (1.6, horn(110, 1.9)), (1.6, horn(73.4, 1.9) * .7), (1.6, sweep(1.0, 70, 26) * env(1.0, .001, .4) * 1.6)), 1.8, .5), .8, 1.2)


# --- Le héros, le build, le podium. Hasard à part : les sons d'avant restent identiques au bit près.
_kept, rng = rng, np.random.default_rng(21)
chime = lambda f, d=.6: bell([(f, 1, .22), (f * 2.01, .5, .14), (f * 3.02, .25, .08)], d)
thud = lambda d=.3, f=150, low=34: mix((0, sweep(d, f, low) * env(d, .001, d * .33) * 1.5), (0, noise(.1, 120, 1800) * env(.1, .001, .025) * .8))
save("swing2", mix((0, noise(.15, 900, 3400) * hump(.15, .6)), (.02, bronze(1400, .12) * .06)), .48)
save("finish", mix((0, noise(.22, 400, 3000) * hump(.22, .3)), (.06, thud(.3, 190, 44)), (.06, bronze(840, .4) * .45)), .85, 1.6)
save("riposte", reverb(mix((0, chime(1480, .6) * .8), (0, noise(.12, 1400, 7000) * env(.12, .001, .03)), (.03, thud(.24, 220, 52))), .6, .2, 800, 6000), .88, 1.5)
save("charge_up", mix((0, sweep(.75, 90, 260, "tri") * hump(.75, .9) * .8), (0, noise(.75, 200, 1400) * hump(.75, .92) * .5)), .5, 1.2)
save("charge_ready", mix((0, chime(988, .5)), (.05, chime(1480, .5) * .7)), .6)
save("heavy_spear", mix((0, noise(.34, 500, 4200) * hump(.34, .2)), (.04, thud(.3, 210, 46)), (.05, bronze(1180, .3) * .3)), .88, 1.7)
save("heavy_sword", mix((0, noise(.42, 800, 5200) * hump(.42, .45) * (1 + .5 * np.sin(2 * np.pi * 9 * t(.42)))), (.08, bell([(1900, 1, .2), (3120, .6, .12)], .4) * .35), (.1, thud(.22, 180, 55) * .7)), .82, 1.5)
save("heavy_club", mix((0, noise(.16, 200, 1200) * hump(.16, .7) * .6), (.10, thud(.7, 130, 24) * 1.5), *[(rng.uniform(.14, .5), noise(.05, 300, 2200) * env(.05, .001, .014) * rng.uniform(.2, .5)) for _ in range(16)]), .95, 2.2)
save("heavy_disc", mix((0, noise(.5, 1100, 4600) * hump(.5, .2) * (1 + .7 * np.sin(2 * np.pi * 34 * t(.5)))), (.02, bronze(1240, .5) * .5), (.16, bronze(1480, .4) * .3), (.3, bronze(1660, .3) * .2)), .72, 1.3)
save("heavy_bow", mix(*[(k * .016, sweep(.22, 210 - k * 8, 110, "tri") * env(.22, .001, .06)) for k in range(5)], (.02, noise(.4, 1500, 6000) * hump(.4, .18) * .8)), .8, 1.5)
save("shield_bash", mix((0, bronze(330, .6, .7) * 1.1), (0, thud(.34, 200, 42)), (.02, noise(.26, 250, 2200) * hump(.26, .15) * .7)), .92, 1.9)
save("spear_throw", reverb(mix((0, noise(.7, 900, 6500) * hump(.7, .12)), (0, sweep(.5, 900, 220) * env(.5, .004, .16) * .4), (0, thud(.26, 190, 50))), .8, .25), .9, 1.7)
save("king_leap", mix((0, noise(.42, 250, 2600) * hump(.42, .35)), (0, thud(.2, 140, 60) * .8), (.02, crowd(.3, [O, A], 3, (105, 140), .01, lambda k: 1 + .3 * k) * env(.3, .02, .1) * .6)), .75, 1.4)
save("royal_guard", reverb(mix((0, horn(293.7, .7) * .7), (.06, chime(587, .9) * .5), (.1, crowd(.8, [OU, O, A], 24, (100, 155), .05) * hump(.8, .3)), (0, thud(.3, 120, 40))), 1.0, .3), .85, 1.4)
save("whirlwind", mix(*[(k * .24, noise(.34, 500, 3400) * hump(.34, .5) * (1 - k * .05)) for k in range(9)], (0, sweep(2.2, 120, 90) * hump(2.2, .2) * .3)), .7, 1.3)
save("banner", reverb(mix((0, thud(.4, 120, 36)), (.05, noise(.5, 300, 1800) * hump(.5, .3) * .5), (.12, horn(220, .3)), (.40, horn(330, .9))), 1.2, .35), .88, 1.5)
save("ignite", mix((0, noise(.35, 300, 2600) * hump(.35, .2)), *[(rng.uniform(.03, .3), noise(.015, 1800, 7000) * env(.015, .001, .004) * .5) for _ in range(7)]), .55)
save("rank_up", mix((0, bronze(1046, .3) * .6), (.07, bronze(1568, .3) * .5)), .5)
save("banish", mix((0, noise(.3, 600, 4200) * hump(.3, .1)), (.1, noise(.25, 400, 3000) * hump(.25, .2) * .8), (.02, sweep(.3, 180, 70) * env(.3, .002, .1))), .7, 1.4)
save("oath", reverb(mix((0, thud(.8, 100, 28)), (0, bronze(196, 1.2, .5)), (.1, crowd(1.3, [OU, O, A], 34, (97, 148), .08) * hump(1.3, .3) * 1.2), *[(.12 + k * .09, chime(f, 1.0) * .4) for k, f in enumerate([587, 880, 1175])]), 1.5, .4), .92, 1.5)
save("reveal_0", mix((0, noise(.09, 500, 3000) * hump(.09, .3)), (.03, sweep(.08, 240, 130, "tri") * env(.08, .001, .025))), .5)
save("reveal_1", mix((0, noise(.09, 500, 3000) * hump(.09, .3) * .7), (.03, chime(784, .5) * .8)), .58)
save("reveal_2", reverb(mix((0, chime(784, .7)), (.07, chime(988, .7)), (.14, chime(1318, .7)), (0, thud(.2, 130, 50) * .5)), .7, .25), .68)
save("reveal_3", reverb(mix((0, thud(.6, 110, 28)), *[(k * .06, chime(f, 1.0) * .8) for k, f in enumerate([587, 740, 880, 1175, 1480, 1760])], (.05, crowd(1.1, [O, A], 26, (110, 148), .05) * hump(1.1, .3) * .9)), 1.3, .4), .88, 1.4)
save("podium", mix((0, thud(.34, 120, 38)), (.02, bronze(300, .3, .4) * .4)), .8, 1.6)
save("champion", reverb(mix((0, thud(.5, 110, 32)), (.02, horn(440, .8) * .8), (.02, horn(293.7, .8) * .6), (.08, alala * .8)), 1.2, .35), .88, 1.5)
rng = _kept


# --- Tambours de guerre : boucles exactes (les queues débordent sur le début)
SR = 24000


def drum(low=1.0, d=.6):
    return mix((0, sweep(d, 105 * low, 44 * low) * env(d, .001, .17) * 1.3), (0, noise(.1, 100, 900) * env(.1, .001, .022) * .7))


def tom(f=150, d=.3):
    return mix((0, sweep(d, f * 1.5, f) * env(d, .001, .08)), (0, noise(.05, 300, 2400) * env(.05, .001, .012) * .5))


def rim():
    return mix((0, noise(.05, 900, 4500) * env(.05, .001, .010)), (0, sweep(.05, 620, 430, "tri") * env(.05, .001, .012) * .7))


def clash():
    return bronze(820, .25, .7) * .8


def loop(name, bpm, bars, tracks, bed, level, drive=1.2):
    step = 60 / bpm / 4
    n = int(round(SR * step * 16 * bars))
    x = np.zeros(n)
    for hit, pattern, gain in tracks:
        cells = "".join(pattern.split())
        for i in range(16 * bars):
            c = cells[i % len(cells)]
            if c == ".":
                continue
            v = gain * {"X": 1.0, "x": .62, "o": .35}[c] * rng.uniform(.9, 1.08)
            p = hit() * v
            at = (int((i * step + rng.uniform(0, .006)) * SR) + np.arange(len(p))) % n
            np.add.at(x, at, p)
    x += bed(n)
    # Réverbération circulaire : la boucle est sans couture.
    ir = np.zeros(n)
    m = min(n, int(SR * 1.3))
    ir[:m] = noise(1.4, 90, 1500)[:m] * np.exp(-np.linspace(0, 6.5, m))
    y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir), n)
    x = x + y / np.abs(y).max() * np.abs(x).max() * .30
    x = np.tanh(x / np.abs(x).max() * drive)
    data = (x / np.abs(x).max() * level * 32767).astype("<i2")
    with wave.open(str(OUT / f"music_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def drone(notes, gain, breath=2):
    """Bourdon dont toutes les périodes tombent juste sur la boucle."""
    def make(n):
        k = np.arange(n) / n
        out = np.zeros(n)
        for f in notes:
            for h in range(1, 7):
                c = round(f * h * n / SR)
                out += np.sin(2 * np.pi * c * k + h) / h ** 1.6 * (.6 + .4 * np.sin(2 * np.pi * breath * k + f))
        return out / np.abs(out).max() * gain
    return make


def melody(notes, bpm, bars, gain, inst):
    """notes : (temps en noires, fréquence)."""
    def make(n):
        x = np.zeros(n)
        for b, f in notes:
            p = inst(f) * gain
            np.add.at(x, (int(b * 60 / bpm * SR) + np.arange(len(p))) % n, p)
        return x
    return make


def beds(*fs):
    return lambda n: sum(f(n) for f in fs)


D2, A2, D3, E3, F3, G3, A3, BB3, C4, D4 = 73.4, 110, 146.8, 164.8, 174.6, 196, 220, 233.1, 261.6, 293.7
soft = lambda f: lyre(f, 1.6)
loop("over", 54, 4, [(drum, "x............... ................", .7)],
     beds(drone([D2, A2, F3 / 2], .40), melody([(0, D3), (2, F3), (4, E3), (6, D3), (8, BB3 / 2 * 1.0), (10, D3), (12, A2)], 54, 4, .30, soft)), .5)
print(len(list(OUT.glob("*.wav"))), "sons,", sum(f.stat().st_size for f in OUT.glob("*.wav")) // 1024, "Ko")
