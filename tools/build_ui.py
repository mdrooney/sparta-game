#!/usr/bin/env python3
"""Dessine les éléments d'interface (cadres 9-slice, cartes, médaillons, podium, galons) au pixel, sans générateur.

  tools/build_ui.py      -> art/ui/out/*.png + art/ui/out/ui.json (section « ui » du manifest)

Tout est en pixels source : le jeu agrandit ×2 en « nearest ». Lumière en haut à gauche, contour noir, palette d'ART.md.
Les emblèmes des médaillons viennent de art/pixellab/raw/emblems/ (PixelLab), le reste est calculé ici."""
import json
import random
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "art"
OUT, EMBLEMS = ART / "ui/out", ART / "pixellab/raw/emblems"
UI = {}

INK = "#050404"
STONE = ["#0e0a08", "#17110d", "#1e1611", "#2a2019", "#3b2d21", "#4f3d2c", "#6a5440"]
# Rampes de métal : de l'ombre à l'éclat.
BRONZE = ["#2e1c0c", "#54371a", "#8a5f28", "#b98a3e", "#e6c27a", "#f6d47d"]
WORN = ["#211710", "#3b2a1a", "#5d452b", "#7b5f3d", "#a08358", "#b99b6c"]
SILVER = ["#1b2026", "#3c464f", "#66757f", "#93a3ac", "#c6d2d8", "#eef4f6"]
GOLD = ["#3f2206", "#7b4a10", "#b97a1c", "#e6ad34", "#fbd966", "#fff3b8"]
WHITE = ["#6b4a1a", "#b08a42", "#e0c27a", "#f6e6b4", "#fff8de", "#ffffff"]
VIOLET = ["#170b26", "#2c1548", "#4a2478", "#7340ad", "#a678dd", "#d9bdf7"]
CARMINE = ["#1c0606", "#3d0d0d", "#6a1515", "#8f1d1d", "#c23a2b", "#e8654a"]
INDIGO = ["#14152a", "#2b2d45", "#454a76", "#6a70a3", "#9aa0cc", "#c8ccea"]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


class Pic:
    """Petite toile RGBA en tableau numpy."""

    def __init__(self, w, h):
        self.a = np.zeros((h, w, 4), np.uint8)
        self.w, self.h = w, h

    def put(self, mask, color):
        self.a[mask] = rgb(color)

    def rect(self, x, y, w, h, color):
        self.a[max(y, 0):y + h, max(x, 0):x + w] = rgb(color)

    def paste(self, im, x, y):
        big = Image.fromarray(self.a)
        big.alpha_composite(im if isinstance(im, Image.Image) else Image.fromarray(im.a), (x, y))
        self.a = np.asarray(big).copy()

    def image(self):
        return Image.fromarray(self.a)


def grid(w, h):
    return np.mgrid[0:h, 0:w]


def box(w, h, x0, y0, x1, y1, cut=0, scoop=0):
    """Rectangle [x0, x1[ × [y0, y1[, coins coupés (cut) ou creusés en carré (scoop)."""
    y, x = grid(w, h)
    m = (x >= x0) & (x < x1) & (y >= y0) & (y < y1)
    dx, dy = np.minimum(x - x0, x1 - 1 - x), np.minimum(y - y0, y1 - 1 - y)
    if cut:
        m &= dx + dy >= cut
    if scoop:
        m &= (dx >= scoop) | (dy >= scoop)
    return m


def disc(w, h, cx, cy, r):
    y, x = grid(w, h)
    return (x + .5 - cx) ** 2 + (y + .5 - cy) ** 2 <= r * r


def shrink(m, n=1, round_=False):
    for _ in range(n):
        p = np.pad(m, 1)
        m = p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
        if not round_:
            m &= p[:-2, :-2] & p[2:, 2:] & p[:-2, 2:] & p[2:, :-2]
    return m


def grow(m):
    p = np.pad(m, 1)
    return m | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]


def light(m):
    """+1 côté éclairé (haut gauche), -1 côté ombre, selon la pente de la forme."""
    p = np.pad(m.astype(float), 3)
    k = sum(np.roll(np.roll(p, j, 0), i, 1) for j in range(-2, 3) for i in range(-2, 3))
    gx, gy = np.roll(k, -1, 1) - np.roll(k, 1, 1), np.roll(k, -1, 0) - np.roll(k, 1, 0)
    return np.sign(np.round(gx * .7 + gy, 3))[3:-3, 3:-3]


def metal(pic, mask, ramp, lit, dark, round_=False):
    """Anneaux successifs depuis le bord : indices de `ramp` côté lumière et côté ombre. None = s'arrêter là."""
    side = light(mask)
    for a, b in zip(lit, dark):
        inner = shrink(mask, 1, round_)
        ring = mask & ~inner
        for s, k in ((1, a), (-1, b), (0, min(a, b) if a != b else a)):
            pic.put(ring & (side == s), INK if k < 0 else ramp[k])
        mask = inner
    return mask


def speckle(pic, mask, table, share, seed, size=(1, 2)):
    """Marques de burin et de marteau : petits traits clairs ou sombres, répartis au hasard à graine."""
    rnd = random.Random(seed)
    ys, xs = mask.nonzero()
    for _ in range(int(len(ys) * share)):
        k = rnd.randrange(len(ys))
        y, x, c = ys[k], xs[k], rgb(rnd.choice(table))
        for i in range(rnd.choice(size)):
            if x + i < pic.w and mask[y, x + i]:
                pic.a[y, x + i] = c


def stone(pic, mask, base=2, seed=1, share=.05):
    pic.put(mask, STONE[base])
    speckle(pic, mask, [STONE[base - 1]] * 3 + [STONE[base + 1]], share, seed, (1, 2, 3))


def dents(pic, mask, ramp, lo, hi, seed, share=.03):
    """Martelage : un creux sombre avec son reflet en bas à droite."""
    rnd = random.Random(seed)
    ys, xs = mask.nonzero()
    for _ in range(int(len(ys) * share)):
        k = rnd.randrange(len(ys))
        y, x = ys[k], xs[k]
        pic.a[y, x] = rgb(ramp[lo])
        if y + 1 < pic.h and x + 1 < pic.w and mask[y + 1, x + 1]:
            pic.a[y + 1, x + 1] = rgb(ramp[hi])


KEY = ["#######.", "#.....#.", "#..#..#.", "#..#..#.", "#..####.", "#.......", "########"]     # méandre, période de 8 pixels
KEY_S = ["#####.", "#...#.", "#.#.#.", "#.###.", "#.....", "######"]                            # petit méandre, période 6


def meander(pic, x, y, w, color, shade=None, key=KEY, flip=False):
    for j, row in enumerate(key):
        for i in range(w):
            if row[(w - 1 - i if flip else i) % len(row)] == "#":
                if shade and 0 <= y + j + 1 < pic.h:
                    pic.a[y + j + 1, x + i] = rgb(shade) if row[(w - 1 - i if flip else i) % len(row)] == "#" else pic.a[y + j + 1, x + i]
    for j, row in enumerate(key):
        for i in range(w):
            if row[(w - 1 - i if flip else i) % len(row)] == "#":
                pic.a[y + j, x + i] = rgb(color)


def rivet(pic, x, y, ramp=BRONZE):
    for j, r in enumerate([".kk.", "k54k", "k42k", ".kk."]):
        for i, c in enumerate(r):
            if c != ".":
                pic.a[y + j, x + i] = rgb(INK if c == "k" else ramp[int(c)])


def save(name, pic, **meta):
    im = pic if isinstance(pic, Image.Image) else pic.image()
    im.save(OUT / (name + ".png"))
    UI[name] = {"file": f"ui/{name}.png", "width": im.width, "height": im.height, **meta}
    return im


def slices(l, t=None, r=None, b=None, pad=None):
    t = l if t is None else t
    m = {"margins": [l, t, l if r is None else r, t if b is None else b], "center": "tile"}
    if pad is not None:
        m["padding"] = [pad] * 4 if isinstance(pad, int) else list(pad)
    return m


# ------------------------------------------------------------------ Panneaux

def panels():
    for name, n, q, pad in (("panel", 64, 15, 10), ("panel_hud", 52, 9, 7)):
        p = Pic(n, n)
        body = metal(p, box(n, n, 0, 0, n, n, cut=2), BRONZE, (-1, 5, 3, 3, 1, -1), (-1, 3, 2, 2, 0, -1))
        dents(p, box(n, n, 2, 2, n - 2, n - 2) & ~box(n, n, 4, 4, n - 4, n - 4), BRONZE, 2, 4, 7, .035)
        stone(p, body, 2, 11, .06)
        p.put(body & ~shrink(body), STONE[0])                               # ombre portée du cadre
        p.put((shrink(body) & ~shrink(body, 2)) & (light(body) < 0), STONE[3])
        for fx in (0, 1):
            for fy in (0, 1):                                               # plaques d'angle rivetées
                c = Pic(q, q)
                m = box(q, q, 0, 0, q, q, cut=2) & ~box(q, q, q - 6, q - 6, q, q)
                m = m if not fx else m[:, ::-1]
                m = m if not fy else m[::-1]
                fill = metal(c, m, BRONZE, (-1, 5), (-1, 2))
                c.put(fill, BRONZE[3])
                dents(c, fill, BRONZE, 2, 4, 3 + fx + 2 * fy, .1)
                if q > 12:
                    rivet(c, 9 if fx else 2, 9 if fy else 2)
                p.paste(c, (n - q) * fx, (n - q) * fy)
        save(name, p, **slices(q + 1, pad=pad))

    n = 40
    p = Pic(n, n)
    body = metal(p, box(n, n, 0, 0, n, n, cut=1), WORN, (-1, 4, 2, -1), (-1, 2, 1, -1))
    stone(p, body, 2, 21, .05)
    p.put((body & ~shrink(body)) & (light(body) > 0), STONE[1])
    for x in (1, n - 5):
        for y in (1, n - 5):
            for j in range(4):
                for i in range(4):
                    p.a[y + j, x + i] = rgb([BRONZE[5], BRONZE[3], BRONZE[2], BRONZE[1]][max(i, j)])
    save("panel_light", p, **slices(8, pad=7))

    # Bandeau de titre : table de pierre entre deux frises de méandres, bouts en queue d'aronde.
    w, h = 96, 44
    p = Pic(w, h)
    y, x = grid(w, h)
    notch = np.maximum(0, 6 - np.abs(y - (h - 1) / 2) * .3).astype(int)
    m = (x >= notch) & (x < w - notch) & (y >= 0)
    body = metal(p, m, BRONZE, (-1, 5, 3, -1), (-1, 3, 2, -1), True)
    stone(p, body, 2, 31, .05)
    for yy in (4, h - 12):
        p.rect(20, yy, w - 40, 8, STONE[1])
        meander(p, 20, yy, w - 40, BRONZE[4] if yy == 4 else BRONZE[3], key=KEY)
        for xx in (18, w - 20):
            p.rect(xx, yy, 2, 8, BRONZE[2])
    for xx in (14, w - 15):
        p.rect(xx, 18, 1, h - 36, BRONZE[3])
        p.rect(xx - 1, 20, 3, h - 40, BRONZE[3])
        p.rect(xx, 20, 1, h - 41, BRONZE[5])
    save("title_band", p, **slices(20, 12, pad=(24, 12, 24, 12)), edges="tile", note="hauteur fixe de 44 (88 px) ; largeur libre, multiple de 8 pour un méandre entier")

    # Filet de séparation à méandre, seul.
    p = Pic(64, 9)
    meander(p, 0, 0, 64, BRONZE[3], STONE[0])
    save("meander", p, margins=[0, 0, 0, 0], center="tile", note="frise répétée en largeur, période de 8")


# ------------------------------------------------------------------ Boutons et cases

def plate(n, h, rim, lit, dark, face, seed, top=None, sunk=False, cut=2, share=.05):
    """Plaque de pierre bordée de métal. Enfoncée : ombre en haut, tout descend d'un pixel."""
    p = Pic(n, h)
    m = box(n, h, 0, 1 if sunk else 0, n, h, cut=cut)
    body = metal(p, m, rim, lit, dark)
    stone(p, body, face, seed, share)
    edge = body & ~shrink(body)
    s = light(body)
    p.put(edge & (s > 0), STONE[face - 1 if sunk else min(face + 2, 6)])
    p.put(edge & (s < 0), STONE[face + 1 if sunk else face - 1])
    return p, body


def buttons():
    w, h = 40, 30
    pad = (10, 6, 10, 6)
    p, _ = plate(w, h, BRONZE, (-1, 4, 2, -1), (-1, 2, 1, -1), 3, 41)
    save("button_normal", p, **slices(9, pad=pad))
    p, _ = plate(w, h, GOLD, (-1, 5, 3, -1), (-1, 4, 2, -1), 4, 41)
    for fx in (0, 1):                                                   # au survol, quatre coins dorés en plus de l'éclat
        for fy in (0, 1):
            for k in range(5):
                for j in range(5 - k):
                    xx, yy = 4 + k, 4 + j
                    p.a[h - 1 - yy if fy else yy, w - 1 - xx if fx else xx] = rgb(GOLD[3 if k + j < 4 else 1])
    save("button_hover", p, **slices(9, pad=pad))
    p, _ = plate(w, h, BRONZE, (-1, 2, 3, -1), (-1, 4, 2, -1), 1, 41, sunk=True)
    save("button_pressed", p, **slices(9, pad=(10, 7, 10, 5)))
    p, body = plate(w, h, WORN, (-1, 1, 1, -1), (-1, 1, 0, -1), 1, 41)
    y, x = grid(w, h)
    p.put(body & ((x + y) % 8 == 0), STONE[2])                          # hachures : désactivé se lit sans la couleur
    save("button_disabled", p, **slices(9, pad=pad), note="hachures de période 8")
    for name, face, rim in (("normal", 3, 0), ("hover", 4, 1), ("pressed", 2, 0)):
        p = Pic(w, h)
        sunk = name == "pressed"
        body = metal(p, box(w, h, 0, 1 if sunk else 0, w, h, cut=2), GOLD, (-1, 5 if rim else 4, 3, 1, -1), (-1, 3, 2, 1, -1))
        p.put(body, CARMINE[face])
        s = light(body)
        edge = body & ~shrink(body)
        p.put(edge & (s > 0), CARMINE[1 if sunk else min(face + 1, 5)])
        p.put(edge & (s < 0), CARMINE[face - 1])
        dents(p, shrink(body, 2), CARMINE, face - 1, min(face + 1, 5) if rim else face, 5, .05)
        save("button_primary_" + name, p, **slices(9, pad=pad), note="action principale (lancer la vague)")
    p = Pic(28, 28)
    m = box(28, 28, 0, 0, 28, 28, cut=2)
    p.put(m, "#f3e9d2")
    p.put(shrink(m, 2), INK)
    p.a[shrink(m, 3)] = 0
    save("focus", p, **slices(6), expand=3, note="cadre de focus manette, dessiné par-dessus, débordant de 3")

    for name, rim, lit, dark, face in (("order_normal", BRONZE, (-1, 3, 1, -1), (-1, 2, 0, -1), 3), ("order_hover", BRONZE, (-1, 5, 3, -1), (-1, 4, 2, -1), 4),
                                       ("order_active", GOLD, (-1, 5, 4, 2, -1), (-1, 4, 3, 1, -1), 4), ("order_wait", WORN, (-1, 2, 0, -1), (-1, 1, 0, -1), 1)):
        p, body = plate(40, 40, rim, lit, dark, face, 51)
        if name == "order_active":
            inner = shrink(body, 2)                                     # second filet et angles pleins
            p.put(inner & ~shrink(inner), GOLD[2])
            for fx in (0, 1):
                for fy in (0, 1):
                    for k in range(6):
                        for j in range(6 - k):
                            xx, yy = 5 + k, 5 + j
                            p.a[39 - yy if fy else yy, 39 - xx if fx else xx] = rgb(GOLD[4 if k + j < 3 else 3 if k + j < 5 else 1])
        save(name, p, **slices(12, pad=5))
    save("order_fill", order_fill(), **slices(0, pad=0), note="remplissage montant d'une case en attente : à poser à 4 du bord, rogné par le haut")
    t = Pic(18, 11)
    y, x = grid(18, 11)
    m = (np.abs(x - 8.5) <= 9 - y * .9) & (y < 11)
    t.put(metal(t, m, GOLD, (-1, 5), (-1, 3), True), GOLD[4])
    save("order_pointer", t, anchor=[9, 2], note="languette posée au milieu du bord haut de la case active")
    k = Pic(18, 18)
    b = metal(k, box(18, 18, 0, 0, 18, 18, cut=1), ["#6f5f45", "#a8966f", "#f3e9d2", "#fff9e8"], (-1, 3), (-1, 1))
    k.put(b, "#f3e9d2")
    k.rect(1, 14, 16, 2, "#a8966f")
    k.rect(1, 16, 16, 1, "#6f5f45")
    save("keycap", k, **slices(4, 4, 4, 5, pad=(4, 2, 4, 4)), note="touche du clavier, texte sombre #17110d")


def order_fill():
    p = Pic(16, 16)
    y, x = grid(16, 16)
    p.put(np.ones((16, 16), bool), STONE[3])
    p.put((x + y) % 8 < 1, STONE[4])
    return p


# ------------------------------------------------------------------ Barres et pouvoirs

def bars():
    for name, h in (("bar_life", 18), ("bar_fury", 14), ("bar_boss", 22)):
        w = 48
        p = Pic(w, h)
        ramp = BRONZE if name != "bar_boss" else WORN
        body = metal(p, box(w, h, 0, 0, w, h, cut=2), ramp, (-1, 4, -1), (-1, 2, -1))
        p.put(body, STONE[0])
        p.put(body & (np.arange(h)[:, None] > h / 2), STONE[1])
        ex = 8
        for side in (0, 1):                                             # embouts de bronze
            e = Pic(ex, h)
            m = box(ex, h, 0, 0, ex + 4, h, cut=2)
            e.put(metal(e, m, ramp, (-1, 5), (-1, 2)), ramp[3])
            e.rect(ex - 1, 1, 1, h - 2, INK)
            e.rect(ex - 2, 2, 1, h - 4, ramp[2])
            rivet(e, 1, h // 2 - 2, ramp)
            p.paste(e.image().transpose(0) if side else e.image(), (w - ex) * side, 0)
        save(name, p, **slices(10, 4), inner=[8, 3, 8, 3], note=f"hauteur fixe de {h} ; le remplissage va dans « inner »")

    def fill(name, h, ramp, motif):
        p = Pic(16, h)
        y, x = grid(16, h)
        p.put(np.ones((h, 16), bool), ramp[3])
        p.rect(0, 0, 16, 1, ramp[5])
        p.rect(0, 1, 16, max(1, h // 4), ramp[4])
        p.rect(0, h - max(2, h // 4), 16, h, ramp[2])
        if motif == "scale":                                            # écailles : la vie
            p.put(((x + y) % 8 == 0) & (y > 0) & (y < h - 1), ramp[2])
            p.put(((x - y) % 8 == 0) & (y > 0) & (y < h - 1), ramp[2])
        elif motif == "flame":                                          # dents de flamme : la Fureur
            t = np.abs((x % 8) - 3.5)
            p.put((y > h * .25 + t * h / 9) & (y < h), ramp[2])
            p.put((y > h * .55 + t * h / 9) & (y < h), ramp[1])
        elif motif == "full":
            t = np.abs((x % 8) - 3.5)
            p.put((y > h * .25 + t * h / 9) & (y < h), ramp[5])
        elif motif == "slash":
            p.put((x + 2 * y) % 8 < 2, ramp[2])
        p.a[:, :, 3] = 255
        save(name, p, margins=[0, 0, 0, 0], center="tile", note="répété en largeur, période de 8 ou 16")

    fill("fill_life", 12, CARMINE, "scale")
    fill("fill_life_low", 12, ["#54160c", "#8f1d1d", "#c23a2b", "#ff9b7a", "#ffc2a8", "#fff0e6"], "scale")
    fill("fill_fury", 8, BRONZE, "flame")
    fill("fill_fury_full", 8, GOLD, "full")
    fill("fill_boss", 16, INDIGO, "slash")
    fill("fill_wave", 8, INDIGO, "slash")
    for n, ramp in (("bar_tip", BRONZE),):
        p = Pic(3, 12)
        p.rect(0, 0, 1, 12, "#fff3d8")
        p.rect(1, 0, 1, 12, INK)
        save(n, p, note="arête claire au bout du remplissage, rognée à la hauteur de la barre")

    # Pouvoirs : bouclier rond. Le disque intérieur (34 de diamètre) reçoit l'icône de 32.
    n = 46
    for name, ramp, lit, dark, face in (("power_slot", WORN, (-1, 3, 2, 2, 0, -1), (-1, 2, 1, 1, 0, -1), 2), ("power_ready", GOLD, (-1, 5, 4, 3, 1, -1), (-1, 4, 3, 2, 1, -1), 4),
                                        ("power_empty", WORN, (-1, 2, 1, 1, 0, -1), (-1, 1, 1, 0, 0, -1), 1)):
        p = Pic(n, n)
        body = metal(p, disc(n, n, 23, 23, 22.6), ramp, lit, dark, True)
        stone(p, body, face, 61, .04)
        if name != "power_empty":
            for a in range(8 if name == "power_slot" else 16):          # clous ; deux fois plus nombreux quand c'est prêt
                t = np.pi * 2 * a / (8 if name == "power_slot" else 16)
                cx, cy = 22.5 + 20 * np.cos(t), 22.5 + 20 * np.sin(t)
                p.a[round(cy), round(cx)] = rgb(ramp[5])
                p.a[min(round(cy) + 1, n - 1), round(cx)] = rgb(ramp[1])
        else:
            for k in range(-4, 5):                                      # une croix fine : emplacement vide
                p.a[23 + k, 23] = p.a[23, 23 + k] = rgb(STONE[4])
        save(name, p, inner=[6, 6, 6, 6], note="icône de 32 centrée")
    p = Pic(n, n)
    p.put(disc(n, n, 23, 23, 17.2), STONE[0])
    p.a[..., 3] = np.where(p.a[..., 3] > 0, 150, 0)
    save("power_cooldown", p, note="voile de recharge, rogné en secteur (TextureProgressBar, sens horaire) ; seule image à alpha partiel")
    p = Pic(n, n)
    ring = shrink(disc(n, n, 23, 23, 22.6), 1, True) & ~disc(n, n, 23, 23, 18.6)
    p.put(ring, GOLD[3])
    p.put(ring & ~disc(n, n, 23, 23, 20.6), GOLD[4])
    save("power_ring", p, note="liseré d'or de recharge, rogné en secteur par-dessus l'anneau")


# ------------------------------------------------------------------ Raretés

GEM = ["....kkk....", "...k545k...", "..k54443k..", ".k5444332k.", "k544433322k", "k444333221k", ".k4333221k.", "..k33221k..", "...k221k...", "....k1k....", ".....k....."]
GEMS = {"common": WORN, "rare": ["#10263a", "#1d4666", "#2f74a0", "#58a8cf", "#a5dcf0", "#effcff"], "epic": VIOLET,
        "divine": ["#8a5a10", "#d99a24", "#fbd966", "#fff3b8", "#ffffff", "#ffffff"]}


def gem(pic, cx, cy, ramp, rim=None):
    for j, row in enumerate(GEM):
        for i, c in enumerate(row):
            if c != ".":
                pic.a[cy - 5 + j, cx - 5 + i] = rgb(INK if c == "k" else ramp[int(c)])


def gems_row(pic, cx, cy, n, ramp, rim):
    """Chaton de métal long comme le nombre de gemmes : on compte sans regarder la couleur."""
    w = n * 13 + 9
    m = box(pic.w, pic.h, cx - w // 2, cy - 8, cx - w // 2 + w, cy + 9, cut=5)
    pic.put(metal(pic, m, rim, (-1, 5, 3, 1), (-1, 3, 2, 1)), STONE[0])
    for k in range(n):
        gem(pic, cx - (n - 1) * 13 // 2 + k * 13, cy, ramp)


CANVAS, CARD = (238, 276), (14, 24, 210, 240)     # toile commune ; rectangle de la carte (cliquable) dans la toile


def card_body(pic, mask, seed):
    """Fond calme, un peu plus clair au centre, pour le texte."""
    stone(pic, mask, 3, seed, .012)
    pic.put(mask & ~shrink(mask, 4), STONE[2])
    pic.put(mask & ~shrink(mask, 2), STONE[1])
    pic.put(mask & ~shrink(mask), STONE[0])


def niche(pic, rim, lit, dark, kind):
    """Niche de l'icône (64 px affichés ×4) : sa forme change aussi avec la rareté."""
    w, h = pic.w, pic.h
    cx, y0 = w // 2, CARD[1] + 20
    y, x = grid(w, h)
    if kind == "square":
        m = box(w, h, cx - 38, y0, cx + 38, y0 + 74, cut=1)
    elif kind == "cut":
        m = box(w, h, cx - 38, y0, cx + 38, y0 + 74, cut=10)
    elif kind == "arch":
        m = ((x >= cx - 38) & (x < cx + 38) & (y >= y0 + 30) & (y < y0 + 74)) | (((x + .5 - cx) ** 2 + ((y + .5 - y0 - 34) * 1.12) ** 2 <= 38 ** 2) & (y < y0 + 34))
    else:
        m = disc(w, h, cx, y0 + 37, 39)
    body = metal(pic, m, rim, lit, dark, kind in ("arch", "disc"))
    pic.put(body, STONE[1])
    y, x = grid(w, h)
    glow = body & ((x + .5 - cx) ** 2 + (y + .5 - y0 - 38) ** 2 < 27 ** 2)
    pic.put(glow, STONE[2])
    pic.put(body & ~shrink(body), STONE[0])
    return body


def column(pic, x, y0, y1, ramp):
    """Colonne cannelée de 11 pixels, chapiteau et base."""
    shade = (1, 4, 5, 2, 4, 4, 2, 3, 3, 1, 0)
    for i, k in enumerate(shade):
        pic.rect(x + i, y0 + 8, 1, y1 - y0 - 16, ramp[k])
    pic.rect(x - 1, y0 + 8, 1, y1 - y0 - 16, INK)
    pic.rect(x + 11, y0 + 8, 1, y1 - y0 - 16, INK)
    for top in (y0, y1 - 8):
        m = box(pic.w, pic.h, x - 3, top, x + 14, top + 8, cut=1)
        pic.put(metal(pic, m, ramp, (-1, 5), (-1, 2)), ramp[3])
        pic.rect(x - 1, top + 4, 13, 1, ramp[1])


def sprig(pic, x, y, side, ramp, n=5):
    """Rameau de laurier horizontal."""
    for k in range(n):
        for dy in (-1, 1):
            for i, j in ((0, 1), (1, 1), (1, 2), (2, 2), (2, 1), (3, 2)):
                xx, yy = x + side * (k * 5 + i), y + dy * j
                pic.a[yy, xx] = rgb(ramp[4 if dy < 0 else 2])
    for i in range(n * 5 + 1):
        pic.a[y, x + side * i] = rgb(ramp[3])


def rule(pic, y, rim, n):
    """Filet sous le nom de la faveur : ornement de plus en plus riche."""
    cx = pic.w // 2
    half = 66
    pic.rect(cx - half, y, half * 2, 1, rim[2])
    pic.rect(cx - half, y + 1, half * 2, 1, STONE[0])
    for k in range(-(n - 1), n, 2):
        for j in range(-3, 4):
            r = 3 - abs(j)
            pic.rect(cx + k * 5 - r - 1, y + j, r * 2 + 3, 1, STONE[2])
            pic.rect(cx + k * 5 - r, y + j, r * 2 + 1, 1, rim[4 if j < 0 else 3])


def plaque(pic, rim, lit, dark):
    """Plaquette du bas : nom de la rareté."""
    cx, y = pic.w // 2, CARD[1] + CARD[3] - 30
    m = box(pic.w, pic.h, cx - 52, y, cx + 52, y + 18, cut=4)
    b = metal(pic, m, rim, lit, dark)
    pic.put(b, STONE[0])


def cards():
    W, H = CANVAS
    x0, y0, w, h = CARD
    x1, y1, cx = x0 + w, y0 + h, W // 2
    text = {"canvas": list(CANVAS), "card": list(CARD), "icon": [cx - 32, y0 + 25, 64, 64], "title": [x0 + 18, y0 + 98, w - 36, 20],
            "text": [x0 + 24, y0 + 126, w - 48, 58], "foot": [x0 + 16, y0 + 188, w - 32, 18], "god": [x0 + 19, y0 + 17, 32, 32], "key": [x1 - 38, y0 + 19, 18, 18], "rarity": [cx - 48, y1 - 28, 96, 14]}

    p = Pic(W, H)                                                       # Commune : plaque droite, bronze terni, fendue
    m = box(W, H, x0, y0, x1, y1, cut=3)
    body = metal(p, m, WORN, (-1, 4, 2, 2, 1, -1), (-1, 2, 1, 1, 0, -1))
    dents(p, shrink(m, 2) & ~shrink(m, 5), WORN, 1, 3, 71, .1)
    card_body(p, body, 71)
    niche(p, WORN, (-1, 3, 1, -1), (-1, 2, 1, -1), "square")
    for path in ([(x0 + 1, y0 + 30), (x0 + 5, y0 + 33), (x0 + 9, y0 + 32), (x0 + 13, y0 + 38), (x0 + 17, y0 + 39)], [(x1 - 2, y1 - 52), (x1 - 7, y1 - 50), (x1 - 11, y1 - 44), (x1 - 17, y1 - 42)]):
        for (ax, ay), (bx, by) in zip(path, path[1:]):
            n = max(abs(bx - ax), abs(by - ay))
            for k in range(n + 1):
                xx, yy = ax + (bx - ax) * k // n, ay + (by - ay) * k // n
                p.a[yy, xx] = rgb(INK)
                p.a[yy + 1, xx] = rgb(STONE[4])
    rule(p, y0 + 121, WORN, 1)
    plaque(p, WORN, (-1, 3, -1), (-1, 1, -1))
    gems_row(p, cx, y0 + 3, 1, GEMS["common"], WORN)
    save("card_common", p, **text, gems=1)

    p = Pic(W, H)                                                       # Rare : argent, angles creusés, frise de méandres en tête
    m = box(W, H, x0, y0, x1, y1, scoop=9)
    body = metal(p, m, SILVER, (-1, 5, 3, 3, 1, -1), (-1, 3, 2, 2, 0, -1))
    dents(p, shrink(m, 2) & ~shrink(m, 5), SILVER, 2, 5, 72, .06)
    card_body(p, body, 72)
    for xx in (x0 - 1, x1 - 9):
        for yy in (y0 - 1, y1 - 9):
            c = Pic(10, 10)
            c.put(metal(c, box(10, 10, 0, 0, 10, 10, cut=2), SILVER, (-1, 5), (-1, 2)), SILVER[3])
            rivet(c, 3, 3, SILVER)
            p.paste(c, xx, yy)
    for sx, flip in ((x0 + 18, False), (x1 - 18 - 32, True)):
        meander(p, sx, y1 - 24, 32, SILVER[2], STONE[0], KEY, flip)
    niche(p, SILVER, (-1, 4, 2, -1), (-1, 2, 1, -1), "cut")
    rule(p, y0 + 121, SILVER, 2)
    plaque(p, SILVER, (-1, 4, -1), (-1, 2, -1))
    gems_row(p, cx, y0 + 3, 2, GEMS["rare"], SILVER)
    save("card_rare", p, **text, gems=2)

    p = Pic(W, H)                                                       # Épique : petit temple d'or et d'émail violet, fronton et colonnes
    y, x = grid(W, H)
    gable = (y >= y0 - 14 + np.abs(x - (W - 1) / 2) * .17) & (y < y0 + 14) & (x >= x0 - 6) & (x < x1 + 6)
    m = box(W, H, x0, y0, x1, y1) | gable | box(W, H, x0 - 6, y1 - 12, x1 + 6, y1 + 4, cut=1)
    body = metal(p, m, GOLD, (-1, 5, 4, 2), (-1, 3, 2, 1), True)
    p.put(body, VIOLET[2])
    enamel = body.copy()
    speckle(p, enamel, [VIOLET[3], VIOLET[1]], .05, 73, (1, 2))
    inner = box(W, H, x0 + 16, y0 + 14, x1 - 16, y1 - 12)
    b2 = metal(p, inner, GOLD, (-1, 2, -1), (-1, 4, -1))
    card_body(p, b2, 73)
    for xx in (x0 + 2, x1 - 13):
        column(p, xx, y0 + 12, y1 - 10, GOLD)
    p.rect(x0 - 2, y0 + 10, w + 4, 1, INK)
    p.rect(x0 - 2, y0 + 11, w + 4, 2, GOLD[4])
    p.rect(x0 - 2, y0 + 13, w + 4, 1, INK)
    for sx, flip in ((x0 + 6, False), (x1 - 6 - 48, True)):
        meander(p, sx, y1 - 9, 48, GOLD[4], VIOLET[0], KEY_S, flip)
    niche(p, GOLD, (-1, 5, 3, 1, -1), (-1, 3, 2, 1, -1), "arch")
    rule(p, y0 + 121, GOLD, 3)
    plaque(p, GOLD, (-1, 5, 2, -1), (-1, 3, 1, -1))
    for xx, s in ((x0 - 3, 1), (x1 + 2, -1)):                           # acrotères
        for k in range(8):
            r = (2, 3, 3, 2, 1, 1, 0, 0)[k]
            p.rect(xx - r - 1, y0 - 2 - k, r * 2 + 3, 1, INK)
            p.rect(xx - r, y0 - 2 - k, r * 2 + 1, 1, GOLD[4 if k > 3 else 3])
        p.a[y0 - 10, xx] = rgb(INK)
    gems_row(p, cx, y0 + 1, 3, GEMS["epic"], GOLD)
    save("card_epic", p, **text, gems=3)

    p = Pic(W, H)                                                       # Divine : or blanc, rayons qui débordent, lauriers
    def spike(px, py, ux, uy, length, half):
        """Rayon droit : base de 2×half sur le bord, pointe à `length`, liseré sombre, arête claire."""
        fx, fy = x + .5 - px, y + .5 - py
        u, v = fx * ux + fy * uy, np.abs(fx * uy - fy * ux)
        k = half * (1 - u / length)
        on = (u > -3) & (u < length) & (v <= k)
        p.put(grow(on) & (p.a[..., 3] == 0), GOLD[0])
        p.put(on, GOLD[3])
        p.put(on & (v < k * .6), WHITE[3])
        p.put(on & (v < .8), WHITE[5])

    for k in range(-7, 8):                                              # auréole : rayons en éventail autour de la tête de la carte
        t = k / 7 * .7
        spike(cx + k * 13.2, y0 + 2, np.sin(t), -np.cos(t), 12 if k % 2 else 21, 5.6)
    m = box(W, H, x0, y0, x1, y1, cut=12)
    full = m
    p.a[box(W, H, x0, y0, x1, y1) & ~m & (p.a[..., 3] > 0)] = 0
    for sx, xx in ((-1, x0 + 6), (1, x1 - 6)):
        spike(xx, y0 + 6, sx * .7071, -.7071, 20, 7)
    body = metal(p, full, WHITE, (-1, 5, 4, 3, 3, 1, -1), (-1, 4, 3, 2, 2, 0, -1), True)
    ring = shrink(full, 2, True) & ~shrink(full, 5, True)
    dents(p, ring, WHITE, 2, 5, 74, .05)
    card_body(p, body, 74)
    i2 = shrink(body, 3, True)
    metal(p, i2, GOLD, (3,), (2,), True)
    p.put(shrink(i2, 1, True) & ~shrink(i2, 2, True), STONE[1])
    for s, ex in ((1, x0 + 15), (-1, x1 - 16)):
        sprig(p, ex + s * 3, y1 - 21, s, WHITE, 6)
    niche(p, WHITE, (-1, 5, 4, 2, 1, -1), (-1, 4, 3, 2, 1, -1), "disc")
    for k in range(24):                                                 # couronne de points autour de la niche
        t = 2 * np.pi * (k + .5) / 24
        xx, yy = round(cx - .5 + 43 * np.cos(t)), round(y0 + 56.5 + 43 * np.sin(t))
        p.rect(xx, yy, 2 if k % 2 else 1, 2 if k % 2 else 1, WHITE[3] if k % 2 else GOLD[3])
    rule(p, y0 + 121, WHITE, 4)
    plaque(p, WHITE, (-1, 5, 3, -1), (-1, 3, 2, -1))
    gems_row(p, cx, y0 + 1, 4, GEMS["divine"], WHITE)
    save("card_divine", p, **text, gems=4)

    for n, (name, ramp) in enumerate(GEMS.items(), 1):                  # pastilles : rareté dans une liste
        g = Pic(n * 9 + 2, 11)
        for k in range(n):
            gem(g, 5 + k * 9, 5, ramp)
        save("gems_" + name, g, gems=n)
    p = Pic(64, 64)                                                     # survol et focus d'une carte
    m = box(64, 64, 0, 0, 64, 64, cut=4)
    p.put(m, INK)
    p.put(shrink(m), "#fff3d8")
    p.put(shrink(m, 3), INK)
    p.a[shrink(m, 4)] = 0
    save("card_focus", p, **slices(8), expand=6, note="cadre de carte survolée ou au focus, autour de « card »")


# ------------------------------------------------------------------ Podium, galons, couronne

def podium():
    MARBLE = ["#1d1713", "#3a2f27", "#5a4a3c", "#7c6852", "#a08a6c", "#c9b48f"]
    nums = {1: ["..##..", ".###..", "####..", "..##..", "..##..", "..##..", "..##..", "..##..", "######", "######"],
            2: [".####.", "######", "##..##", "....##", "...##.", "..##..", ".##...", "##....", "######", "######"],
            3: [".####.", "######", "##..##", "....##", "..###.", "..###.", "....##", "##..##", "######", ".####."]}
    for k, (w, h, rim) in {1: (164, 124, GOLD), 2: (156, 100, SILVER), 3: (156, 90, BRONZE)}.items():
        p = Pic(w, h)
        m = box(w, h, 5, 10, w - 5, h - 8)
        body = metal(p, m, MARBLE, (-1, 4), (-1, 1))
        p.put(body, MARBLE[2])
        speckle(p, body, [MARBLE[1], MARBLE[1], MARBLE[3]], .035, 80 + k, (1, 2, 3))
        for y0, hh, top in ((0, 14, True), (h - 10, 10, False)):        # corniche et socle
            c = metal(p, box(w, h, 0, y0, w, y0 + hh, cut=1), MARBLE, (-1, 5), (-1, 2))
            p.put(c, MARBLE[3])
            if top:
                meander(p, 4, 4, (w - 8) // 6 * 6, rim[4], MARBLE[1], KEY_S)
        cx, r = w // 2, 11
        y0 = 18
        d = disc(w, h, cx, y0 + 11, 11.5)                               # cartouche du rang
        p.put(metal(p, d, rim, (-1, 5, 3, -1), (-1, 3, 2, -1), True), STONE[1])
        for j, row in enumerate(nums[k]):
            for i, c in enumerate(row):
                if c == "#":
                    p.a[y0 + 6 + j, cx - 3 + i] = rgb(rim[5] if j < 5 else rim[4])
        t = box(w, h, 10, y0 + 24, w - 10, h - 12)                      # table du nom, gravée
        p.put(metal(p, t, MARBLE, (0,), (4,)), STONE[1])
        save(f"podium_{k}", p, stand=[cx, 3], text=[13, y0 + 25, w - 26, h - 12 - y0 - 26],
             note="« stand » : point d'appui des pieds du soldat ; « text » : nom et nombre de tués")

    small = ["...kk.....kk...", "..k5k.....k5k..", ".k54kk...kk45k.", "k54k5k...k5k45k", "k4k54k...k45k4k", "k543k.....k345k", ".k4k5k...k5k4k.",
             ".k5454k.k4545k.", "..k43545453 4k.".replace(" ", ""), "...kk34443kk...", "....kkk3kkk....", "......kkk......"]
    p = Pic(15, 12)
    leaf = {"5": "#fff0a0", "4": "#f3c548", "3": "#b97a1c", "k": INK}
    for j, r in enumerate(small):
        for i, c in enumerate(r):
            if c != ".":
                p.a[j, i] = rgb(leaf[c])
    save("laurel_small", p, anchor=[7, 11], note="au-dessus de la tête du champion")
    for n in (1, 2, 3):
        p = Pic(15, 9 + 5 * (n - 1))
        y, x = grid(15, p.h)
        for k in range(n):
            top = 1 + k * 5 + np.abs(x - 7) * .55
            band = (np.abs(x - 7) <= 6) & (y >= np.floor(top)) & (y < np.floor(top) + 3)
            p.put(grow(band) & ~band, INK)
            p.put(band, GOLD[3])
            p.put(band & (y == np.floor(top)), GOLD[5])
            p.put(band & (y == np.floor(top) + 2), GOLD[2])
        save(f"rank_{n}", p, anchor=[7, p.h - 1], note="galon de vétéran : on compte les chevrons")


# ------------------------------------------------------------------ Médaillons des dieux

FIELDS = {"ares": CARMINE[1:5], "athena": ["#122730", "#1d3c46", "#2c5660", "#4c7d80"], "zeus": ["#221440", "#36225f", "#4f3788", "#7a5fc0"],
          "hephaestus": ["#3a1606", "#5e260a", "#8a3d10", "#c4631c"], "hades": ["#111714", "#1f2b26", "#33443c", "#55695d"], "hermes": ["#232a10", "#3a451a", "#566627", "#82954a"]}
COIN = ["#3a2410", "#683d1a", "#8a5f28", "#b98a3e", "#e6c27a", "#fff4cf"]


def coin(god, size, emblem, beads):
    """Pièce d'émail cerclée de bronze : l'emblème en relief passe par-dessus le cercle."""
    p = Pic(size, size)
    c, r = size / 2, size / 2 - .4
    big = size > 40
    body = metal(p, disc(size, size, c, c, r), COIN, (-1, 5, 4, 3, 1, -1) if big else (-1, 4, 2, -1), (-1, 3, 2, 1, 0, -1) if big else (-1, 2, 1, -1), True)
    f = FIELDS[god]
    p.put(body, f[1])
    y, x = grid(size, size)
    d = np.hypot(x + .5 - c, y + .5 - c)
    p.put(body & (d < r * .62), f[2])
    p.put(body & ((x * 2 + y) % 6 == 0) & (d >= r * .62), f[0])
    p.put(body & ~shrink(body, 1, True), f[0])
    for k in range(beads):                                              # grènetis
        t = 2 * np.pi * (k + .5) / beads
        i, j = int(c + (r - 3) * np.cos(t)), int(c + (r - 3) * np.sin(t))
        p.a[j, i] = rgb(COIN[5])
        p.a[min(j + 1, size - 1), i] = rgb(COIN[1])
    at = (size - emblem.width) // 2
    p.paste(emblem, at, (size - emblem.height) // 2)
    return p


def dull(im):
    """Version éteinte : pierre sans couleur, aplatie, traversée d'une fêlure."""
    a = np.asarray(im).astype(int)
    l = (a[..., :3] @ np.array([30, 59, 11])) / 25500
    ramp = np.array([rgb(c)[:3] for c in ("#0e0a08", "#1e1712", "#2e251d", "#413529", "#564737", "#6a5846")], np.uint8)
    out = np.zeros(a.shape, np.uint8)
    out[..., :3] = ramp[np.clip((l ** .8 * 6).astype(int), 0, 5)]
    out[..., 3] = a[..., 3]
    n, x = a.shape[0], int(a.shape[0] * .62)
    for y in range(n):
        x += (0, 1, -1, 0, -1, 1, -1, -1)[y % 8]
        for i, c in ((0, INK), (1, "#6a5846")):
            if 0 <= x + i < n and out[y, x + i, 3]:
                out[y, x + i] = rgb(c)
    return Image.fromarray(out)


def medals():
    pal = np.array([rgb(c)[:3] for c in [INK, *COIN]]).astype(int)
    for god in FIELDS:
        e = Image.open(EMBLEMS / f"{god}.png").convert("RGBA")
        e = e.crop(e.getbbox())
        im = coin(god, 64, e, 40).image()
        save("medal_" + god, im)
        save(f"medal_{god}_off", dull(im))
        a = np.asarray(e.resize((round(e.width / 2), round(e.height / 2)), Image.Resampling.BOX)).astype(int)
        small = np.zeros(a.shape, np.uint8)
        small[..., :3] = pal[((a[..., None, :3] * 1.08 - pal) ** 2).sum(-1).argmin(-1)]
        small[..., 3] = np.where(a[..., 3] > 110, 255, 0)
        im = coin(god, 32, Image.fromarray(small), 0).image()
        save(f"medal_{god}_small", im)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    panels()
    buttons()
    bars()
    cards()
    podium()
    medals()
    (OUT / "ui.json").write_text(json.dumps(UI, indent=1, ensure_ascii=False) + "\n")
    print(len(UI), "images")


if __name__ == "__main__":
    main()
