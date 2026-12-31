"""Synthétise les bruitages dans assets/sfx/. Usage : python3 tools/make_sfx.py (numpy requis)."""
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


OUT.mkdir(parents=True, exist_ok=True)
save("swing", noise(.13, 700, 2600) * hump(.13, .35), .45)
save("swing_heavy", noise(.22, 350, 1700) * hump(.22, .45), .55)
save("hit", mix((0, sweep(.13, 230, 62) * env(.13, .001, .045) * 1.1), (0, noise(.08, 900, 5200) * env(.08, .001, .016) * .8),
                (.006, noise(.1, 250, 1100) * env(.1, .002, .03) * .5)), .85, 1.8)
save("hit_heavy", mix((0, sweep(.3, 190, 38) * env(.3, .001, .1) * 1.3), (0, noise(.13, 700, 6000) * env(.13, .001, .028) * .9),
                      (.012, noise(.24, 120, 800) * env(.24, .003, .07) * .7)), .95, 2.4)
save("death", mix((0, sweep(.15, 420, 110, "tri") * env(.15, .002, .045) * .7), (.012, noise(.13, 500, 2600) * env(.13, .004, .035))), .6, 1.3)
clang = sum(a * np.sin(2 * np.pi * f * t(.65)) * env(.65, .001, dec) for f, a, dec in
            [(1180, 1, .16), (1873, .8, .12), (2741, .7, .09), (3987, .5, .06), (590, .5, .2), (5210, .35, .03)])
save("parry", mix((0, clang), (0, noise(.05, 2000, 9000) * env(.05, .001, .012) * 1.6), (0, sweep(.18, 260, 70) * env(.18, .001, .06) * 1.6)), .9, 1.5)
save("parry_try", noise(.09, 1500, 5000) * hump(.09, .2) * .6 + np.sin(2 * np.pi * 900 * t(.09)) * env(.09, .001, .02), .3)
save("dodge", mix((0, noise(.22, 400, 3400) * hump(.22, .25)), (0, sweep(.18, 240, 620) * env(.18, .01, .05) * .25)), .5)
save("warn_parry", mix((0, sweep(.12, 660, 660, "square") * env(.12, .002, .06)), (.12, sweep(.24, 990, 990, "square") * env(.24, .002, .09))), .42)
save("warn_dodge", mix((0, sweep(.42, 210, 105, "square") * env(.42, .01, .2)), (0, sweep(.42, 317, 156, "square") * env(.42, .01, .2) * .6)), .5)
save("flash", np.sin(2 * np.pi * 2350 * t(.09)) * env(.09, .001, .028), .4)
wob = np.sin(2 * np.pi * np.cumsum(520 * np.exp(-1.6 * t(.6)) * (1 + .18 * np.sin(2 * np.pi * 11 * t(.6)))) / SR)
save("stun", mix((0, wob * env(.6, .004, .25)), (0, sweep(.22, 150, 45) * env(.22, .001, .08) * 1.5)), .75, 1.4)
save("hurt", mix((0, sweep(.17, 170, 70, "tri") * env(.17, .001, .06)), (0, noise(.1, 200, 1300) * env(.1, .001, .03) * .8)), .7, 1.6)
save("level", mix(*[(i * .075, (np.sin(2 * np.pi * f * t(.3)) + .3 * np.sin(4 * np.pi * f * t(.3))) * env(.3, .003, .1))
                    for i, f in enumerate([523, 659, 784, 1047])]), .5)
horn = sum(np.sin(2 * np.pi * 73.4 * k * t(1.5) + .4 * np.sin(2 * np.pi * 5 * t(1.5))) / k for k in range(1, 9))
save("tide", mix((0, horn * hump(1.5, .25)), (0, noise(1.5, 80, 420) * hump(1.5, .5) * 1.2)), .75, 1.5)
save("slam", mix((0, sweep(.5, 120, 30) * env(.5, .001, .17) * 1.4), (0, noise(.36, 90, 1100) * env(.36, .001, .09))), .95, 2.0)
save("charge", mix((0, noise(.7, 250, 1800) * hump(.7, .3)), (0, sweep(.7, 160, 330, "tri") * hump(.7, .3) * .5)), .65)
save("elite_death", mix((0, sweep(.8, 260, 32) * env(.8, .001, .28) * 1.3), (0, noise(.7, 200, 2400) * env(.7, .002, .18)), (.05, clang * .35)), .95, 1.8)
save("lost", mix(*[(i * .2, (sweep(.6, f, f * .94, "tri")) * env(.6, .01, .22)) for i, f in enumerate([330, 262, 196])]), .6)
chords = [(0, [262, 330, 392]), (.22, [349, 440, 523]), (.44, [392, 494, 587, 784]), (.8, [523, 659, 784, 1047])]
save("victory", mix(*[(at, sum(sweep(1.1 if at == .8 else .34, f, f, "tri") for f in fs) * env(1.1 if at == .8 else .34, .005, .4 if at == .8 else .13))
                      for at, fs in chords]), .7)
save("ui", sweep(.05, 700, 900, "square") * env(.05, .001, .014), .28)
print(sum(f.stat().st_size for f in OUT.glob("*.wav")) // 1024, "Ko")
