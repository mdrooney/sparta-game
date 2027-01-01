#!/usr/bin/env python3
"""Assemble art/pixellab/out/ à partir des images brutes de art/pixellab/raw/.

  tools/build_art.py starts   images de départ des animations (retouche + marge) -> raw/<nom>_start.png
  tools/build_art.py          planches finales + manifest.json -> out/
"""
import colorsys
import json
import random
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent / "art/pixellab"
RAW, OUT = ROOT / "raw", ROOT / "out"


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def load(name):
    im = Image.open(RAW / (name + ".png")).convert("RGBA")
    im.putdata([(p[0], p[1], p[2], 255) if p[3] >= 128 else (0, 0, 0, 0) for p in im.get_flattened_data()])
    return im


def swap(im, table):
    t = {rgb(a): rgb(b) for a, b in table.items()}
    im.putdata([t.get(p, p) for p in im.get_flattened_data()])
    return im


def hoplite():
    """Bouclier bois -> bronze, lance redessinée droite derrière le casque."""
    im = load("hoplite_small")
    for y in range(8, 11):                      # l'ancienne pointe, collée au visage
        for x in range(22, 27):
            im.putpixel((x, y), (0, 0, 0, 0))
    disc = {"#9b502b": "#b98a3e", "#fee848": "#e6c27a", "#fbd930": "#e6c27a", "#623022": "#8a5f28", "#5a2d21": "#7b4d1e",
            "#723726": "#8a5f28", "#cd7450": "#f6d47d", "#db9b16": "#b98a3e", "#4a251a": "#683d1a"}
    t = {rgb(a): rgb(b) for a, b in disc.items()}
    for y in range(13, 29):
        for x in range(13, 30):
            im.putpixel((x, y), t.get(im.getpixel((x, y)), im.getpixel((x, y))))
    big = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
    big.paste(im, (12, 11))
    spear = {"k": rgb("#050404"), "s": rgb("#89a1ae"), "d": rgb("#566876"), "w": rgb("#8a5a34")}
    rows = [".k..", "ksk.", "ksdk", "ksdk", "ksdk", "kwk."] + ["kwk."] * 14 + ["kwk."] * 16
    under = Image.new("RGBA", big.size, (0, 0, 0, 0))
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            if c != ".":
                under.putpixel((35 + i, 8 + j), spear[c])
    under.alpha_composite(big)
    return under


def king():
    im = load("king_v2")
    big = Image.new("RGBA", (72, 56), (0, 0, 0, 0))
    big.paste(im, (10, 7))
    under = Image.new("RGBA", big.size, (0, 0, 0, 0))
    k, s, d, w, g = (rgb(c) for c in ("#050404", "#c8d2d8", "#7f909b", "#8a5a34", "#e6c27a"))
    rows = [(0, k, 0)] + [(k, s, k)] + [(k, s, d, k)] * 5 + [(k, g, k)] + [(k, w, k)] * 43
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            if c:
                under.putpixel((45 + i, 3 + j), c)
    under.alpha_composite(big)
    return under

# Armes du roi dessinées en vecteurs puis ramenées à la grille : même main, même corps, seule l'arme change.
# Repère de l'arme : u le long de l'axe (0 = la main), v en travers. Chaque forme : (couleur, polygone ou disque).
def leaf(pts):
    return pts + [(u, -v) for u, v in reversed(pts)]


WEAPONS = {
    "sword": [("#8a5a34", leaf([(-4, 1), (1, 1)])), ("#e6c27a", leaf([(-6, 1.6), (-4, 1.6)])), ("#e6c27a", leaf([(1, 3.2), (3, 3.2)])),
              ("#7f909b", leaf([(3, 1.4), (8, 1.7), (14, 2.7), (18, 2), (22, .2)])), ("#dfe8ec", [(3, -1.4), (8, -1.7), (14, -2.7), (18, -2), (22, -.2), (21, .1), (3, .1)])],
    "club": [("#6b4526", leaf([(-5, 1.3), (4, 1.5), (9, 2.6), (14, 4), (20, 4.6), (24, 3.6), (26, 1.4)])),
             ("#9a6a3c", [(-5, -1.3), (4, -1.5), (9, -2.6), (14, -4), (20, -4.6), (24, -3.6), (25, -1.6), (18, -1), (4, -.3)]),
             ("#c48c52", [(12, -3), (17, -3.9), (21, -3.5), (20, -2.2), (13, -1.9)]),
             ("#3d2515", (13, .8, 1)), ("#3d2515", (20, 1.9, 1.1)), ("#3d2515", (23, -1, .8)),
             ("#e6c27a", leaf([(8, 2.4), (10, 2.9)])), ("#b98a3e", leaf([(-6, 1.9), (-4.4, 1.9)]))],
    "disc": [("#8a5f28", (5, 0, 6.6)), ("#d9cfa8", (5, 0, 5.6)), ("#a9703c", (5, 0, 4.4)), ("#e6c27a", (5, 0, 2.5)), ("#8a5f28", (5, 0, 1.3))],
}


def weapon(name, at, angle, size, flip=1):
    """Arme tournée de `angle` degrés (0 = vers la droite, 90 = vers le haut), main en `at`, contour noir d'un pixel."""
    n = 6
    yy, xx = np.mgrid[0:size[1] * n, 0:size[0] * n]
    xx, yy = (xx + .5) / n - at[0] - .5, at[1] + .5 - (yy + .5) / n
    c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
    u, v = xx * c + yy * s, (xx * s - yy * c) * flip
    ids = np.zeros(u.shape, int)
    shapes = WEAPONS[name]
    for k, (_, g) in enumerate(shapes, 1):
        if isinstance(g, tuple):
            ids[(u - g[0]) ** 2 + (v - g[1]) ** 2 <= g[2] ** 2] = k
        else:
            m = np.zeros(u.shape, bool)
            for (u0, v0), (u1, v1) in zip(g, g[1:] + g[:1]):
                if v0 != v1:
                    m ^= ((v0 > v) != (v1 > v)) & (u < (u1 - u0) * (v - v0) / (v1 - v0) + u0)
            ids[m] = k
    return ink(votes(ids, [c for c, _ in shapes], n))


def votes(ids, colors, n):
    """Chaque pixel prend la couleur majoritaire de ses n×n sous-pixels, ou rien."""
    h, w = ids.shape[0] // n, ids.shape[1] // n
    b = ids.reshape(h, n, w, n).swapaxes(1, 2).reshape(h, w, -1)
    count = np.stack([(b == k).sum(-1) for k in range(len(colors) + 1)], -1)
    on = count[..., 0] < n * n * .5
    out = np.zeros((h, w, 4), np.uint8)
    out[on] = np.array([rgb(c) for c in colors], np.uint8)[count[..., 1:].argmax(-1)[on]]
    return out


def ink(a, color="#050404"):
    on = a[..., 3] > 0
    p = np.pad(on, 1)
    near = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    a[near & ~on] = rgb(color)
    return Image.fromarray(a)


def bow(at, size, pull=0., lean=0., arrow=False, h=17):
    """Arc doré à double courbure, corde tirée de `pull` pixels vers la gauche, tourné de `lean` degrés vers le haut."""
    n = 6
    yy, xx = np.mgrid[0:size[1] * n, 0:size[0] * n]
    xx, yy = (xx + .5) / n - at[0] - .5, at[1] + .5 - (yy + .5) / n
    c, s = np.cos(np.radians(lean)), np.sin(np.radians(lean))
    u, v = xx * c + yy * s, -xx * s + yy * c
    t = np.clip(np.abs(v) / h, 0, 1)
    bend = -(3 + pull * .35) * t ** 2 * 1.9 + 3.2 * np.maximum(t - .78, 0) * 6
    wide = 1.7 - .8 * t
    ids = np.zeros(u.shape, int)
    inside = np.abs(v) <= h
    ids[inside & (np.abs(u - bend) < wide)] = 1
    ids[inside & (u - bend < -.1) & (u - bend > -wide)] = 2
    ids[np.abs(v) < 2.4] = np.where(np.abs(u[np.abs(v) < 2.4]) < 1.9, 3, 0)
    wood = ink(votes(ids, ["#b98a3e", "#f6d47d", "#8f1d1d"], n))
    tip = -(3 + pull * .35) * 1.9 + 3.2 * .22 * 6
    string = np.abs(u - (tip - pull * (1 - np.abs(v) / h))) < .5
    line = votes((string & (np.abs(v) < h - 1)).astype(int), ["#f3e9d2"], n)
    if arrow:
        nock = tip - pull
        g = np.zeros(u.shape, int)
        g[(np.abs(v) < .55) & (u > nock) & (u < nock + 20)] = 1
        g[(u >= nock + 19) & (u < nock + 24) & (np.abs(v) < (nock + 24 - u) * .55)] = 2
        g[(np.abs(v) < 1.6) & (u > nock) & (u < nock + 3)] = 3
        shaft = ink(votes(g, ["#a9703c", "#dfe8ec", "#c23a2b"], n))
    out = Image.fromarray(line)
    out.alpha_composite(wood)
    if arrow:
        out.alpha_composite(shaft)
    return out


KING_AT = (30, 20)          # coin de king_v2 dans la grande toile des armes
KING_SIZE = (116, 76)


def king_with(name):
    im = load("king_v2")
    size = KING_SIZE
    if name == "spear":
        big = Image.new("RGBA", size, (0, 0, 0, 0))
        big.paste(king(), (KING_AT[0] - 10, KING_AT[1] - 7))
        return big
    held = {"sword": lambda: weapon("sword", (66, 42), 68, size), "club": lambda: weapon("club", (66, 43), 66, size),
            "disc": lambda: weapon("disc", (67, 38), 62, size), "bow": lambda: bow((71, 42), size)}[name]()
    held.alpha_composite(im, KING_AT)
    return held


def enemy(name, size, dx=0, extra=None):
    """Palette ennemie : bleus et violets -> indigo sourd, rouges -> brun. Marge pour les gestes, sol à 3 px du bas."""
    im = load(name)
    px = []
    for p in im.get_flattened_data():
        if p[3]:
            h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in p[:3]))
            deg = h * 360
            if 205 <= deg < 325 and s > .22:
                h, s, v = 233 / 360, min(s * .75, .5), v * .8
            elif (deg < 14 or deg >= 325) and s > .45 and v > .25:
                h, s, v = 28 / 360, s * .6, v * .85
            if extra:
                h, s, v = extra(deg, h, s, v)
            p = tuple(round(c * 255) for c in colorsys.hsv_to_rgb(h, s, v)) + (255,)
        px.append(p)
    im.putdata(px)
    im = im.crop(im.getbbox())
    big = Image.new("RGBA", size, (0, 0, 0, 0))
    big.paste(im, ((size[0] - im.width) // 2 + dx, size[1] - 3 - im.height))
    return big


def verdigris(deg, h, s, v):
    return (155 / 360, min(s * .45, .32), v * .95) if 90 <= deg <= 170 else (h, s, v)


def cyclops():
    im = enemy("cyclops_v2", (176, 132))
    eye = [(x, y) for y in range(132) for x in range(90) if im.getpixel((x, y))[3]
           and im.getpixel((x, y))[0] > 215 and 25 < y < 60 and im.getpixel((x, y))[2] < 215]
    cx, cy = (sum(c) / len(c) for c in zip(*eye))
    for y in range(-4, 5):
        for x in range(-2, 3):
            if abs(x) * 2 + abs(y) <= 5:
                im.putpixel((round(cx) + 2 + x, round(cy) + y), rgb("#1f1a24"))
    return im


def alchemist():
    im = enemy("alchemist_raw", (64, 48))
    for y in range(48):                         # reflet vert collé à la barbe
        for x in range(0, 37):
            r, g, b, a = im.getpixel((x, y))
            if a and g > r + 25 and g > b + 25:
                im.putpixel((x, y), rgb("#8d8b7e"))
    return im


def elephant():
    im = enemy("elephant", (176, 136))
    for y in range(70, 105):                    # sangle orange sous le ventre
        for x in range(30, 72):
            r, g, b, a = im.getpixel((x, y))
            if a and r > b + 50 and im.getpixel((x, y - 1))[3] and x > 44:
                im.putpixel((x, y), rgb("#2b2d45"))
    return im


STARTS = {
    "hoplite": hoplite, "king": king, **{"king_" + n: (lambda n=n: king_with(n)) for n in ("spear", "sword", "club", "disc", "bow")}, "cyclops": cyclops,
    "levy": lambda: enemy("levy_raw", (64, 48)),
    "archer": lambda: enemy("archer_raw", (64, 48), extra=verdigris),
    "mask": lambda: enemy("mask_raw", (72, 52)),
    "alchemist": alchemist,
    "hound": lambda: enemy("hound", (72, 48)),
    "brute": lambda: enemy("brute_raw", (112, 80)),
    "minotaur": lambda: enemy("minotaur_raw", (112, 84)),
    "elephant": elephant,
    "godking": lambda: enemy("godking_raw", (152, 116)),
}


def starts():
    for n, f in STARTS.items():
        f().save(RAW / (n + "_start.png"))


# ------------------------------------------------------------------ Planches

# Par animation : (suite d'images brutes, décalage de sa toile par rapport à la toile de départ, images retenues, images/s, image d'impact).
HOP = {"walk": ("walk", (0, 0), range(0, 8), 11), "attack": ("attack", (0, 0), [1, 2, 4, 5, 6, 7], 14, 2),
       "death": ("death", (0, 0), [1, 3, 4, 5, 6, 8], 11)}
BIG = {"walk": ("walk2", (0, 0), range(0, 8), 9), "attack": ("attack", (0, 0), range(1, 9), 12, 4),
       "death": ("death", (0, 0), [1, 3, 4, 5, 6, 8], 9)}
W2 = (2, 4)
KING_FOOT = (KING_AT[0] + 22, KING_AT[1] + 46)
ARMED = {"walk": ("walk", (0, 0), range(0, 8), 11), "death": ("death", (0, 0), [1, 3, 4, 5, 6, 8], 10)}
CHARS = {
    # nom : (point au sol dans l'image de départ, animations)
    "hoplite": ((29, 45), HOP),
    "hoplite_b": ((29, 45), {**HOP, "attack": ("attack", (0, 0), [1, 2, 5, 5, 6, 7], 14, 2)}),
    "hoplite_c": ((29, 45), HOP),
    "hoplite_d": ((29, 45), HOP),
    "king": ((32, 53), {"walk": ("walk", (0, 0), range(0, 8), 11), "attack": ("attack2", W2, [1, 2, 3, 5, 6, 7], 14, 3),
                        "death": ("death2", W2, [1, 3, 4, 5, 6, 8], 10), "heavy": ("heavy", (20, 13), [1, 3, 4, 5, 6, 7], 12, 2)}),
    "king_sword": (KING_FOOT, {**ARMED, "attack": ("attack", (0, 0), [1, 2, 4, 5, 6, 7], 14, 2), "heavy": ("heavy", (0, 0), range(1, 8), 14, 1)}),
    "king_club": (KING_FOOT, {**ARMED, "attack": ("attack", (0, 0), [1, 3, 4, 5, 7, 8], 14, 2), "heavy": ("heavy", (0, 0), [1, 3, 4, 5, 6, 8], 12, 2)}),
    "king_disc": (KING_FOOT, {**ARMED, "attack": ("attack", (0, 0), [1, 2, 4, 5, 6, 7], 14, 3), "heavy": ("heavy", (0, 0), [1, 3, 5, 6, 7, 8], 12, 3)}),
    "king_bow": (KING_FOOT, {**ARMED, "attack": ("attack", (0, 0), [1, 3, 5, 6, 7, 8], 14, 4), "heavy": ("heavy", (0, 0), [1, 3, 5, 6, 7, 8], 12, 4)}),
    "levy": ((31, 44), {**HOP, "attack": ("attack", (0, 0), [2, 3, 4, 5, 6, 7], 14, 2)}),
    "archer": ((29, 44), {**HOP, "walk": ("walk", (0, 0), range(2, 8), 10), "attack": ("attack", (0, 0), [1, 2, 4, 6, 7, 8], 12, 4),
                          "death": ("death", (0, 0), [3, 4, 5, 6, 8], 10)}),
    "hound": ((37, 42), {"walk": ("walk", (0, 0), range(0, 6), 15), "attack": ("attack", (0, 0), [1, 2, 3, 4, 5, 6, 7], 16, 2),
                         "death": ("death", (0, 0), [2, 3, 4, 5, 8], 11)}),
    "mask": ((30, 48), {"walk": ("walk", (0, 0), range(1, 8), 11), "attack": ("attack2", (8, 12), [1, 3, 4, 5, 6, 7], 14, 2),
                        "death": ("death2", (8, 12), [3, 4, 5, 6, 7, 8], 11)}),
    "alchemist": ((28, 44), {"walk": ("walk", (0, 0), range(2, 8), 9), "attack": ("attack2", (2, 8), [1, 2, 3, 4, 6, 7, 8], 12, 5),
                             "death": ("death", (0, 0), [1, 3, 4, 5, 6, 8], 11)}),
    "brute": ((45, 75), {**BIG, "attack": ("attack", (0, 0), [1, 2, 3, 4, 6, 7, 8], 12, 4), "death": ("death", (0, 0), [2, 3, 4, 5, 6, 8], 9)}),
    "minotaur": ((49, 78), BIG),
    "elephant": ((72, 122), {**BIG, "attack": ("attack", (0, 0), range(1, 9), 11, 5), "death": ("death2", (0, 0), range(1, 9), 8)}),
    "cyclops": ((78, 123), {**BIG, "death": ("death2", (0, 0), [1, 2, 3, 4, 5, 6, 8], 8)}),
    "godking": ((68, 110), {**BIG, "death": (("death2", (1, 2, 3, 5)), ("death", (5, 6, 8)), 9)}),
}
FAMILY = (0, 1, 62, 47)     # cadre commun aux quatre hoplites, dans la toile de départ : même taille de case, même ancre


def snap(im, palette):
    """Alpha binaire et chaque pixel ramené à la couleur la plus proche de l'image de départ : pas de scintillement ni de rouge ennemi."""
    a = np.asarray(im.convert("RGBA")).astype(int)
    on = a[..., 3] >= 128
    d = ((a[..., None, :3] - palette[None, None]) ** 2 * (3, 4, 2)).sum(-1)
    out = np.zeros(a.shape, np.uint8)
    out[..., :3] = palette[d.argmin(-1)]
    out[..., 3] = 255
    out[~on] = 0
    return out


def pieces(on):
    """Morceaux connexes (8 voisins), du plus grand au plus petit."""
    left, res = {(int(y), int(x)) for y, x in zip(*on.nonzero())}, []
    while left:
        todo, part = [left.pop()], []
        while todo:
            y, x = todo.pop()
            part.append((y, x))
            for q in ((y + j, x + i) for j in (-1, 0, 1) for i in (-1, 0, 1)):
                if q in left:
                    left.remove(q)
                    todo.append(q)
        res.append(part)
    return sorted(res, key=len, reverse=True)


def red_part(raw, part):
    c = np.array([raw[y, x, :3] for y, x in part]).astype(int)
    return ((c[:, 0] > 120) & (c[:, 0] > 2.2 * c[:, 1])).mean() > .4


def retouch(name, anim, i, a):
    """Retouches du roi armé : traînées effacées, flèches redessinées pointe en avant, projectile déjà parti retiré (le jeu dessine le sien)."""
    y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    r, g, b = (a[..., k].astype(int) for k in range(3))
    red = (a[..., 3] > 0) & (r > 110) & (r > 2 * g)
    if (name, anim) == ("king_club", "heavy") and i in (4, 5):
        a[(x >= 69) & (y < 57) & ~red & (a[..., :3].sum(-1) > 60)] = 0
    elif (name, anim, i) == ("king_disc", "heavy", 6):
        a[x >= 74] = 0
    elif name == "king_bow" and anim == "attack":
        a[red & (x >= 76) & (a[..., 0] > 200)] = rgb("#dfe8ec")
        a[red & (x >= 76) & (a[..., 0] <= 200)] = rgb("#7f909b")
    elif name == "king_bow" and anim == "heavy" and i <= 6:
        gold = (a[..., 3] > 0) & (r > 170) & (g > 130) & (b > 60) & (x > 50) & (y < 34)
        ty = gold.nonzero()[0].min()
        tx = gold[ty].nonzero()[0].min()                            # pointe haute de l'arc
        out = ((x - tx) * 30 - (y - ty) * 16) / 34
        a[out > 5] = 0
        n, ids = 6, np.zeros((a.shape[0] * 6, a.shape[1] * 6), int)
        yy, xx = np.mgrid[0:ids.shape[0], 0:ids.shape[1]]
        xx, yy = (xx + .5) / n - tx - 2, ty + 19 - (yy + .5) / n
        under = Image.new("RGBA", (a.shape[1], a.shape[0]), (0, 0, 0, 0))
        for deg in (-4, 12, 28, 44, 60):
            c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg))
            u, v = xx * c + yy * s, np.abs(-xx * s + yy * c)
            k = np.where((v < .6) & (u > 10) & (u < 27), 1, 0)
            k[(u >= 26) & (u < 32) & (v < (32 - u) * .45)] = 2
            under.alpha_composite(ink(votes(k, ["#a9703c", "#dfe8ec"], n)))
        under.alpha_composite(Image.fromarray(a))
        a = np.asarray(under).copy()
    return a


def frame(name, anim, seq, i, pal):
    raw = np.asarray(Image.open(RAW / f"{name}_{seq}_{i:02d}.png").convert("RGBA"))
    out = snap(Image.fromarray(raw), pal)
    if name.startswith("king_"):
        out = retouch(name, anim, i, out)
    parts = pieces(out[..., 3] > 0)
    for k, part in enumerate(parts[1:], 1):
        drop = len(part) < 5 or red_part(raw, part)                       # poussières, sang
        drop |= name == "archer" and anim == "attack"                     # flèche en vol : le jeu dessine la sienne
        drop |= name == "alchemist" and anim == "attack" and i >= 7       # pot lancé : idem
        drop |= name in ("king_disc", "king_bow") and anim in ("attack", "heavy") and i >= 5 and len(part) < 90
        drop |= name in ("king_club", "king_sword") and anim in ("attack", "heavy") and len(part) < 40
        drop |= name == "king_disc" and anim == "death" and len(part) < 20
        drop |= name in ("hoplite_b", "hoplite_d") and anim == "death"    # lance qui flotte puis disparaît
        if drop:
            for y, x in part:
                out[y, x] = 0
    if name == "elephant":
        return tower(Image.fromarray(out), anim, i)
    return Image.fromarray(out)


def glow(a):
    """Rouge et bronze des hoplites éclaircis : en rangs serrés on ne voit que cimiers, casques et haut des boucliers."""
    out = a.copy()
    for c in np.unique(a[a[..., 3] > 0][:, :3], axis=0):
        h, s, v = colorsys.rgb_to_hsv(*(c / 255))
        red = (h < 12 / 360 or h > 335 / 360) and s > .7
        if red or (25 / 360 < h < 50 / 360 and s > .45 and v > .4):
            v = min(v * (1.15 if red else 1.12), .98)
            h, s = (4 / 360, s * .92) if red else (h, s)     # carmin chaud de la palette, sans rose
            out[(a[..., :3] == c).all(-1) & (a[..., 3] > 0), :3] = [round(q * 255) for q in colorsys.hsv_to_rgb(h, s, v)]
    return out


# Tour de l'éléphant : penchée en arrière (degrés) quand il se cabre.
TILT = {("attack", 1): 4, ("attack", 2): 20, ("attack", 3): 23, ("attack", 4): 23, ("attack", 5): 23}


def war_tower():
    """`raw/tower_d.png` : bois assombri, bannières à l'indigo du caparaçon, murs raccourcis de 3 px, lances rehaussées."""
    a = np.asarray(load("tower_d")).copy()
    a = np.delete(a, (24, 25, 26), 0)
    for c in np.unique(a[a[..., 3] > 0][:, :3], axis=0):
        h, s, v = colorsys.rgb_to_hsv(*(c / 255))
        if s < .35 or v < .1 or (40 / 360 < h < 50 / 360):
            continue                                               # acier, contour, filet d'or
        if .55 < h < .75:
            h, s, v = 233 / 360, .5, .56 if v > .5 else .33
        else:
            h, s, v = 22 / 360, min(s, .62), v * .8 + .02
        a[(a[..., :3] == c).all(-1) & (a[..., 3] > 0), :3] = [round(q * 255) for q in colorsys.hsv_to_rgb(h, s, v)]
    a[1:7, 12:15], a[1:7, 21:24] = 0, 0                            # petites pointes d'origine
    a[4:9, 16:20][a[4:9, 16:20, 2] > 90] = rgb("#241612")
    body = Image.fromarray(a)
    out = Image.new("RGBA", (body.width, body.height + 8), (0, 0, 0, 0))
    k, e, d, w = (rgb(c) for c in ("#050404", "#c8dce7", "#7f909b", "#8a6238"))
    for x, top, foot in ((12, 2, 18), (17, 0, 12), (22, 2, 18)):
        rows = [(0, k, 0), (k, e, k), (k, e, d, k), (k, e, d, k), (k, d, k)] + [(k, w, k)] * (foot - top - 5)
        for j, r in enumerate(rows):
            for i, c in enumerate(r):
                if c:
                    out.putpixel((x + i, top + j), c)
    out.alpha_composite(body, (0, 8))
    return out


def tower(im, anim="idle", i=0):
    """Remplace la caisse vide dessinée par PixelLab par la tour de guerre `war_tower()`, calée sur le centre de la caisse."""
    a = np.asarray(im).copy()
    r, g, b = (a[..., k].astype(int) for k in range(3))
    wood = (a[..., 3] > 0) & (r > g + 25) & (g > b + 20) & (r > 90)
    wood[76:], wood[:, 100:] = False, False
    box = np.zeros_like(wood)
    for y, x in pieces(wood)[0]:
        box[y, x] = True
    ys, xs = box.nonzero()
    top, bottom, left, right = ys.min(), ys.max(), xs.min(), xs.max()
    fill = lambda m, ax: (np.maximum.accumulate(m, ax) & np.flip(np.maximum.accumulate(np.flip(m, ax), ax), ax))
    box = fill(box, 0) & fill(box, 1)
    for ax in (0, 1):                                              # contour noir compris
        box |= np.roll(box, 1, ax) | np.roll(box, -1, ax)
    tilt = TILT.get((anim, i), 0)
    cx = (left + right) / 2
    cy = top + 14.5 if not tilt or tilt < 10 else (top + bottom) / 2
    t = war_tower()
    big = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    big.paste(t, (48 - t.width // 2, 48 + 16 - t.height))          # centre de la caisse au milieu
    if tilt:
        big = big.resize((768, 768), 0).rotate(tilt, 0).resize((96, 96), 0)
    new = np.zeros_like(a)
    x0, y0 = round(cx) - 48, round(cy) - 48
    for y, x in zip(*np.asarray(big)[..., 3].nonzero()):
        if 4 <= y + y0 < a.shape[0] and 0 <= x + x0 < a.shape[1]:
            new[y + y0, x + x0] = big.getpixel((int(x), int(y)))
    free = box | (a[..., 3] == 0) | (np.arange(a.shape[1]) < (right - 4 if tilt >= 10 else right + 4))[None]
    draw = (new[..., 3] > 0) & free                                # la tête et l'oreille passent devant
    rest = box & ~draw
    low = np.arange(a.shape[0])[:, None] > cy + 3
    a[rest & ~low] = 0
    a[rest & low & (a[..., 3] > 0)] = rgb("#241612")               # assise de la tour
    a[draw] = new[draw]
    return Image.fromarray(a)


KING_BOX = {}


def rows_of(name, anims):
    start = Image.open(RAW / (f"{name}_raw.png" if name.startswith("hoplite_") else f"{name}_start.png")).convert("RGBA")
    a = np.asarray(start)
    pal = np.unique(a[a[..., 3] >= 128][:, :3], axis=0).astype(int)
    idle = Image.fromarray(snap(start, pal))
    rows = {"idle": ([(tower(idle) if name == "elephant" else idle, (0, 0))], 1, None)}
    for anim, d in anims.items():
        if isinstance(d[0], tuple):
            ims, fps, hit = [(frame(name, anim, seq, i, pal), (0, 0)) for seq, ids in d[:-1] for i in ids], d[-1], None
        else:
            ims, fps, hit = [(frame(name, anim, d[0], i, pal), d[1]) for i in d[2]], d[3], d[4] if len(d) > 4 else None
        rows[anim] = (ims, fps, hit)
    return rows


def king_box():
    """Cadre commun aux cinq rois, mesuré depuis l'ancre : changer d'arme ne déplace ni ne redimensionne rien."""
    if not KING_BOX:
        box = [999, 999, -999, -999]
        for n, (anchor, anims) in CHARS.items():
            if n.startswith("king"):
                for ims, _, _ in rows_of(n, anims).values():
                    for im, (dx, dy) in ims:
                        b = im.getbbox()
                        box = [min(box[0], b[0] - dx - anchor[0]), min(box[1], b[1] - dy - anchor[1]),
                               max(box[2], b[2] - dx - anchor[0]), max(box[3], b[3] - dy - anchor[1])]
        KING_BOX["box"] = box
    return KING_BOX["box"]


def sheet(name, anchor, anims):
    rows = rows_of(name, anims)
    box = [999, 999, -999, -999]
    for ims, _, _ in rows.values():
        for im, (dx, dy) in ims:
            b = im.getbbox()
            box = [min(box[0], b[0] - dx), min(box[1], b[1] - dy), max(box[2], b[2] - dx), max(box[3], b[3] - dy)]
    if name.startswith("hoplite"):
        assert box[0] >= FAMILY[0] and box[1] >= FAMILY[1] and box[2] <= FAMILY[2] and box[3] <= FAMILY[3], box
        box = FAMILY
    if name.startswith("king"):
        k = king_box()
        box = [k[0] + anchor[0], k[1] + anchor[1], k[2] + anchor[0], k[3] + anchor[1]]
    x0, y0 = box[0] - 1, box[1] - 1
    w, h = (box[2] - x0 + 2) // 2 * 2, (box[3] - y0 + 2) // 2 * 2
    out = Image.new("RGBA", (w * max(len(r[0]) for r in rows.values()), h * len(rows)), (0, 0, 0, 0))
    meta = {}
    for r, (anim, (ims, fps, hit)) in enumerate(rows.items()):
        for k, (im, (dx, dy)) in enumerate(ims):
            cell = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            cell.paste(im, (-dx - x0, -dy - y0))
            out.paste(cell, (k * w, r * h))
        meta[anim] = {"row": r, "frames": len(ims), "fps": fps}
        if hit is not None:
            meta[anim]["hit_frame"] = hit
    if name.startswith("hoplite"):
        out = Image.fromarray(glow(np.asarray(out)))
    out.save(OUT / (name + ".png"))
    return {"file": name + ".png", "frame_width": w, "frame_height": h, "anchor": [anchor[0] - x0, anchor[1] - y0], "animations": meta}


# ------------------------------------------------------------------ Fonds et décors

EARTH = ["#1a110e", "#2a1d16", "#3a281c", "#4b3524", "#624730", "#7a5a3a", "#957148", "#b08a56"]
SEA = ["#141b22", "#232e37", "#2f3b45", "#3c4a55", "#4d5e6a", "#73858c", "#a9b5b3"]


def grade(im, ramp, lo=0., hi=1.):
    """Remplace les couleurs par la rampe du projet, selon la luminosité."""
    a = np.asarray(im.convert("RGB")).astype(float)
    l = (a @ (.299, .587, .114)) / 255
    k = np.clip((l - lo) / (hi - lo) * len(ramp), 0, len(ramp) - 1).astype(int)
    return np.array([rgb(c)[:3] for c in ramp], np.uint8)[k]


def loop_x(a, width):
    """Rend l'image répétable en largeur : couture de moindre écart dans la bande qui dépasse."""
    over = a.shape[1] - width
    head, tail = a[:, :over].astype(int), a[:, width:].astype(int)
    cost = ((head - tail) ** 2).sum(-1).astype(float)
    for y in range(1, len(cost)):
        p = np.pad(cost[y - 1], 1, constant_values=1e12)
        cost[y] += np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
    out = a[:, :width].copy()
    x = int(cost[-1].argmin())
    for y in range(len(cost) - 1, -1, -1):
        out[y, :x] = a[y, width:width + x]
        if y:
            near = range(max(0, x - 1), min(over, x + 2))
            x = min(near, key=lambda q: cost[y - 1][q])
    return out


def backgrounds():
    a = grade(Image.open(RAW / "cliff_raw.png"), EARTH, .06, .86)
    low = {rgb(c)[:3]: rgb(EARTH[max(k - 3, 1)])[:3] for k, c in enumerate(EARTH)}
    top = a[:26]                                # le plateau du haut reste dans l'ombre
    for c, d in low.items():
        top[(a[:26] == c).all(-1)] = d
    Image.fromarray(loop_x(a, 480)[2:152]).save(OUT / "cliff.png")

    im = Image.open(RAW / "edge_c.png").convert("RGB")
    r = np.asarray(im).astype(int)
    y = np.arange(80)[:, None, None]
    warm = (r[..., 0] > r[..., 2] + 12)[..., None]
    glint = warm & (y > 34)
    rock = grade(im, ["#2a1d16", "#3a281c", "#4b3524", "#5d432d", "#6b4d32", "#7a5a3a"], .1, .56)
    out = np.where(glint, rgb("#b08a56")[:3], np.where(warm | (y < 4), rock, grade(im, SEA, .06, .92)))
    out[:6][(out[:6] != rgb("#7a5a3a")[:3]).any(-1)] = rgb("#7a5a3a")[:3]
    Image.fromarray(loop_x(out.astype(np.uint8), 480)).save(OUT / "edge.png")
    ground()
    Image.open(RAW / "title_3.png").convert("RGB").crop((0, 1, 480, 271)).resize((960, 540), 0).save(OUT / "title.png")


def ground():
    """Les détails de la texture 64×64 sont redistribués sur 128×128 pour casser la répétition."""
    a = np.asarray(Image.open(RAW / "ground_f.png").convert("RGB"))
    base = np.array(rgb("#7a5a3a")[:3])
    on = (a != base).any(-1)
    bits, big = [], np.tile(on, (3, 3))
    for part in pieces(big):
        ys, xs = zip(*part)
        if 64 <= min(ys) < 128 and 64 <= min(xs) < 128 and max(ys) - min(ys) < 60 and max(xs) - min(xs) < 60:
            bits.append([(y - min(ys), x - min(xs), a[y % 64, x % 64]) for y, x in part])
    rnd = random.Random(300)
    out, used = np.tile(base.astype(np.uint8), (128, 128, 1)), np.zeros((128, 128), bool)
    for part in sorted(bits * 4, key=len, reverse=True):
        w = max(x for _, x, _ in part)
        flip = rnd.random() < .5 and len(part) > 20
        for _ in range(60):
            oy, ox = rnd.randrange(128), rnd.randrange(128)
            spot = [((oy + y) % 128, (ox + (w - x if flip else x)) % 128, c) for y, x, c in part]
            if not any(used[(y + j) % 128, (x + i) % 128] for y, x, _ in spot for j in (-3, 0, 3) for i in (-3, 0, 3)):
                for y, x, c in spot:
                    out[y, x], used[y, x] = c, True
                break
    Image.fromarray(out).save(OUT / "ground.png")


def stakes():
    """Une rangée de trois pieux (planche de support retirée), répétée en profondeur sur les 8 pas du terrain."""
    a = np.asarray(load("stake2")).copy()
    board = ("#d2863e #d28740 #7e5834 #7d5734 #6b4c2c #7d5732 #6d4d2e #7b5633 #6a4b2b #d28840 #d58942 #532a17 #79532e #542b17").split()
    for c in board:
        a[(a == rgb(c)).all(-1)] = 0
    ink = (a[..., 3] > 0) & (a[..., :3].sum(-1) > 0)
    near = np.zeros_like(ink)
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            near |= np.roll(np.roll(ink, j, 0), i, 1)
    a[~near] = 0
    for part in pieces(a[..., 3] > 0):
        if len(part) < 60:
            for y, x in part:
                a[y, x] = 0
    for old, new in (("#edf7fe", "#efe3bd"), ("#eef8ff", "#efe3bd"), ("#b1b9c6", "#d9cfa8"), ("#afb7c5", "#d9cfa8"), ("#abb2c0", "#d9cfa8"),
                     ("#aeb5c3", "#d9cfa8"), ("#767f90", "#a58a5e"), ("#727c8d", "#a58a5e"), ("#ed6f25", "#a9703c"), ("#eb6f26", "#a9703c")):
        a[(a == rgb(old)).all(-1)] = rgb(new)
    for c in np.unique(a[a[..., 3] > 0][:, :3], axis=0):       # bois moins orange
        h, s, v = colorsys.rgb_to_hsv(*(c / 255))
        if s > .7:
            a[(a[..., :3] == c).all(-1) & (a[..., 3] > 0), :3] = [round(q * 255) for q in colorsys.hsv_to_rgb(h + .012, s * .7, v * .98)]
    row = Image.fromarray(a)
    row = row.crop(row.getbbox())
    out = Image.new("RGBA", (row.width + 4, 112), (0, 0, 0, 0))
    n, step = 7, (112 - row.height) / 6
    for k in range(n):
        out.alpha_composite(row, ((0, 4, 1, 3, 0, 4, 2)[k], round(k * step)))
    return out


def oil():
    a, b = np.asarray(load("oil_a")).copy(), np.asarray(load("oil_b"))
    for part in pieces(a[..., 3] > 0)[1:]:
        for y, x in part:
            a[y, x] = 0
    on = a[..., 3] > 0
    a[on & (a[..., :3].max(-1) < 40) & (a[..., :3].sum(-1) > 0)] = rgb("#17151f")
    a[on & (a[..., 0] > 90)] = rgb("#4a4e69")
    shine = (b[..., 3] > 0) & (b[..., 0] > 150)
    for dx, dy, keep in ((6, 6, slice(0, 60)), (-12, -10, slice(60, 120))):
        m = np.zeros_like(shine)
        m[keep] = shine[keep]
        m = np.roll(np.roll(m, dy, 0), dx, 1)
        a[m & on & (a[..., :3] == rgb("#17151f")[:3]).all(-1)] = rgb("#5a5f80")
    return Image.fromarray(a)


def props():
    res = {}
    for name, im in (("wall", enemy("wall_a", (200, 200))), ("stakes", stakes()), ("oil", oil()), ("rock", load("rock_a"))):
        im = im.crop(im.getbbox())
        im.save(OUT / (name + ".png"))
        # centre de l'emprise au sol : un peu sous le centre de l'image pour ce qui a une hauteur
        res[name] = {"file": name + ".png", "width": im.width, "height": im.height,
                     "anchor": [im.width // 2, im.height // 2 + {"wall": 5, "stakes": 8}.get(name, 0)]}
    return res


ICONS = ("spear sword club disc bow shield armor javelin king wall stakes oil wine rage aegis zeus bundle phalanx assault tortoise line "
         "javelins warcry bronze wood corpses ares_edge athena_guard hera_blood heracles_arm hermes_step asclepius quiver merchant fury "
         "gravedigger relief thorns last_stand zeus_spear vampire carapace critical fire_javelins favor masonry echo "
         # ajoutées à la fin : l'ordre des premières ne change jamais
         "static finisher power_haste ignite ballistics wall_blast martyr wall_dps last_breath tyche interest shield_regen lifesteal "
         "assault_damage shield_bash spear_throw leap royal_guard whirlwind banner heavy riposte banish reroll viewers veteran laurel").split()


def bash(im):
    """Coup de bouclier : le bouclier brut, décalé, avec ses éclats d'impact du côté de l'ennemi."""
    out = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    for big, c in ((1, "#050404"), (0, "#fff3d8")):
        for k, (x, y, tx, ty) in enumerate(((25, 7, 30, 1), (27, 16, 31, 16), (25, 25, 30, 31))):
            nx, ny = ((-2, -2), (0, -2), (2, -2))[k]
            d.polygon([(x + nx * (1 + big), y + ny * (1 + big)), (tx, ty), (x - nx * (1 + big), y - ny * (1 + big))], rgb(c))
    out.alpha_composite(im.crop((5, 0, 32, 32)))
    return out


def icons():
    out = Image.new("RGBA", (8 * 32, -(-len(ICONS) // 8) * 32), (0, 0, 0, 0))
    for k, n in enumerate(ICONS):
        im = Image.open(RAW / "icons" / (n + ".png")).convert("RGBA")
        if n == "viewers":                                    # bulle de texte nette : trois points
            ImageDraw.Draw(im).rectangle((25, 2, 29, 6), rgb("#ffffff"))
            for x in (25, 27, 29):
                ImageDraw.Draw(im).rectangle((x, 4, x, 5), rgb("#050404"))
        out.paste(bash(im) if n == "shield_bash" else im, (k % 8 * 32, k // 8 * 32))
    out.save(OUT / "icons.png")
    return {"file": "icons.png", "size": 32, "columns": 8, "names": ICONS}


def build():
    OUT.mkdir(exist_ok=True)
    m = {"display_scale": 2, "source": "pixellab", "characters": {n: sheet(n, *c) for n, c in CHARS.items()}, "props": props(),
         "icons": icons(), "backgrounds": {n: n + ".png" for n in ("cliff", "ground", "edge", "title")}}
    backgrounds()
    (OUT / "manifest.json").write_text(json.dumps(m, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    starts() if sys.argv[1:] == ["starts"] else build()
