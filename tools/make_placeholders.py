"""Sprites provisoires, décors, icônes et effets au format d'ART.md.

python3 tools/make_placeholders.py            # tout régénérer (refuse d'écraser de vrais sprites sans --force)
python3 tools/make_placeholders.py --fx-only  # seulement assets/fx.png (jamais remplacé par PixelLab)

Chaque personnage est une marionnette : des pièces simples, ombrées et cernées automatiquement.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets"
SS = 8  # suréchantillonnage des formes
rng = np.random.default_rng(300)


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def ramp(dark, base, light):
    return [hexc(dark), hexc(base), hexc(light)]


RED = ramp("#5e1216", "#9c2420", "#cf4530")
CAPE = ramp("#4a0e14", "#8f1d1d", "#b8322a")
SHIELD_RED = ramp("#621610", "#9b271e", "#cf362b")
SHIELD_RIM = ramp("#7c5524", "#bb8129", "#fad280")
BRONZE = ramp("#6b4420", "#b07f38", "#e6c27a")
GREAVE = ramp("#4a2e18", "#8a6230", "#c49a54")
GOLD = ramp("#8a5a20", "#d9a647", "#ffe9a0")
SKIN = ramp("#6e3f28", "#b0714a", "#dca074")
LEATHER = ramp("#2f1c12", "#573620", "#7d5433")
WOOD = ramp("#3a2416", "#6d4a2c", "#a07a4c")
IRON = ramp("#3b3f4c", "#7b8192", "#ccd3dc")
INDIGO = ramp("#1f2138", "#3a3e63", "#5f6592")
INDIGO2 = ramp("#17182a", "#2b2d45", "#474b70")
BLACK = ramp("#0d0e16", "#1e2030", "#3b3e55")
BONE = ramp("#8a8068", "#cfc29a", "#f2e8c8")
VERDI = ramp("#2f4740", "#56756a", "#86a596")
WICKER = ramp("#4d4230", "#8a7a55", "#b8a878")
GREY = ramp("#3c3f49", "#6f7380", "#a2a7b0")
BLUEFUR = ramp("#141a30", "#28304f", "#465180")
PALEGOLD = ramp("#7d6b3f", "#c2ac6c", "#ece0a8")
FIRE = ramp("#3f8a4a", "#8fe06a", "#eaffb0")
DUSKSKIN = ramp("#23263f", "#454b70", "#757da6")
SILVER = ramp("#6a7080", "#b8c0ca", "#f4f8fb")


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)

    def part(self, draw, colors, line=0.42, flat=False):
        """draw(ImageDraw, S) peint un masque ; ombrage haut-gauche, cerne intérieur."""
        im = Image.new("L", (self.w * SS, self.h * SS), 0)
        draw(ImageDraw.Draw(im), SS)
        m = np.asarray(im, np.float32).reshape(self.h, SS, self.w, SS).mean((1, 3)) > 118
        if not m.any():
            return m
        p = np.pad(m, 2)
        up, left = p[1:-3, 2:-2], p[2:-2, 1:-3]
        down, right = p[3:-1, 2:-2], p[2:-2, 3:-1]
        near = p[1:-3, 2:-2] | p[3:-1, 2:-2] | p[2:-2, 1:-3] | p[2:-2, 3:-1]
        rim = near & ~m & (self.a[..., 3] > 0)
        self.a[rim, :3] = (self.a[rim, :3] * line).astype(np.uint8)
        shade = np.ones(m.shape, int)
        if not flat:
            shade[m & (~down | ~right)] = 0
            shade[m & (~up | ~left) & down] = 2
        for k in range(3):
            s = m & (shade == k)
            self.a[s, :3] = colors[k]
        self.a[m, 3] = 255
        return m

    def dot(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = (*c, 255)

    def tint(self, mask, k):
        self.a[mask, :3] = np.clip(self.a[mask, :3] * k, 0, 255).astype(np.uint8)

    def outline(self, color=(12, 8, 10)):
        m = np.pad(self.a[..., 3] > 0, 1)
        near = m[:-2, 1:-1] | m[2:, 1:-1] | m[1:-1, :-2] | m[1:-1, 2:]
        o = near & ~m[1:-1, 1:-1]
        self.a[o] = (*color, 255)
        return self

    def image(self):
        return Image.fromarray(self.a)


def poly(*pts):
    return lambda d, s: d.polygon([(x * s, y * s) for x, y in pts], fill=255)


def ell(cx, cy, rx, ry=None, rot=0.0):
    ry = rx if ry is None else ry
    pts = []
    for i in range(40):
        a = i / 40 * math.tau
        x, y = math.cos(a) * rx, math.sin(a) * ry
        pts.append((cx + x * math.cos(rot) - y * math.sin(rot), cy + x * math.sin(rot) + y * math.cos(rot)))
    return poly(*pts)


def limb(p, q, w0, w1=None):
    w1 = w0 if w1 is None else w1
    dx, dy = q[0] - p[0], q[1] - p[1]
    n = max(math.hypot(dx, dy), 0.01)
    nx, ny = -dy / n, dx / n

    def draw(d, s):
        d.polygon([(v[0] * s, v[1] * s) for v in [
            (p[0] + nx * w0, p[1] + ny * w0), (q[0] + nx * w1, q[1] + ny * w1),
            (q[0] - nx * w1, q[1] - ny * w1), (p[0] - nx * w0, p[1] - ny * w0)]], fill=255)
        for c, w in ((p, w0), (q, w1)):
            d.ellipse([(c[0] - w) * s, (c[1] - w) * s, (c[0] + w) * s, (c[1] + w) * s], fill=255)
    return draw


def many(*fs):
    def draw(d, s):
        for f in fs:
            f(d, s)
    return draw


def polar(p, a, r):
    """a en degrés, 0 = droite, 90 = bas."""
    return (p[0] + math.cos(math.radians(a)) * r, p[1] + math.sin(math.radians(a)) * r)


def knee(hip, foot, bend):
    mx, my = (hip[0] + foot[0]) / 2, (hip[1] + foot[1]) / 2
    return (mx + bend, my)


# ------------------------------------------------------------------ Poses communes

WALK = 6
ATTACK = 6
HIT = 3


def pose(kind, f):
    """Décalages communs : pas (deux pieds), balancement, élan du corps et phase d'attaque (0..1)."""
    if kind == "walk":
        a = f / WALK * math.tau
        return dict(s1=math.sin(a), s2=-math.sin(a), l1=max(0, math.cos(a)), l2=max(0, -math.cos(a)),
                    bob=-abs(math.sin(a)) * 1.0, lean=1.0, atk=None, sw=math.sin(a))
    if kind == "attack":
        #        armé  armé   chargé  FRAPPE  suivi  retour
        lean = [-1.0, -2.0, -1.5, 4.0, 3.0, 1.0][f]
        atk = [0.15, 0.0, 0.0, 1.0, 0.85, 0.4][f]
        return dict(s1=[.3, .1, .2, 1, 1, .6][f], s2=[-.3, -.5, -.5, -1, -1, -.6][f], l1=0, l2=0, bob=0, lean=lean, atk=atk, sw=0)
    return dict(s1=0.45, s2=-0.45, l1=0, l2=0, bob=0, lean=0, atk=None, sw=0)


def legs(c, x, y, h, p, colors, shoe, stride=4.0, w=1.9, hipw=1.6):
    """y = sol, h = hauteur des jambes."""
    for side, s, l in ((-1, p["s2"], p["l2"]), (1, p["s1"], p["l1"])):
        hip = (x + side * hipw * 0.6 + p["lean"] * 0.4, y - h)
        foot = (x + side * hipw * 0.5 + s * stride, y - 1.0 - l * 2.2)
        k = knee(hip, foot, 1.2 + l * 1.5)
        cols = colors if side > 0 else [tuple(int(v * .62) for v in q) for q in colors]
        sh = shoe if side > 0 else [tuple(int(v * .62) for v in q) for q in shoe]
        c.part(many(limb(hip, k, w, w * .85)), cols)
        c.part(many(limb(k, foot, w * .85, w * .7), limb(foot, (foot[0] + 1.8, foot[1] + .3), w * .6)), sh)


# ------------------------------------------------------------------ Spartiates

def hoplite(kind, f, king=False):
    k = 1.18 if king else 1.0
    c = Canvas(80 if king else 72, 60 if king else 52)
    gx, gy = (28, 54) if king else (26, 47)
    p = pose(kind, f)
    b = p["bob"]
    x = gx + p["lean"]
    leg = 10 * k
    hip = gy - leg + b
    sh = hip - 10 * k
    # Cape : grande masse carmin, qui traîne derrière.
    sway = p["sw"] * 1.6 - p["lean"] * .7
    tail = gy - (2 if king else 4)
    c.part(poly((x - 4 * k, sh - 1.5), (x + 2, sh - 1), (x - 1 * k, hip + 4), (x - 4 * k + sway, tail),
                (x - (13.5 if king else 12) * k + sway * 1.5, tail - 1), (x - 9.5 * k + sway * .5, hip - 1)), CAPE)
    c.part(limb((x - 5 * k, sh + 3), (x - 11 * k + sway, tail - 4), .5), [CAPE[2]] * 3, line=1)
    c.part(limb((x - 4 * k, sh + 5), (x - 8 * k + sway, tail - 4), .5), [CAPE[0]] * 3, line=1)
    legs(c, gx, gy, leg, p, SKIN, GREAVE, stride=4.2 * k, w=2.0 * k)
    # Ptéryges et cuirasse
    c.part(poly((x - 4.2 * k, hip - 1), (x + 4.2 * k, hip - 1), (x + 5 * k, hip + 4), (x - 5 * k, hip + 4)), RED if not king else GOLD)
    for i in (-2.4, 0.2, 2.8):
        c.part(limb((x + i * k, hip + 1.5), (x + i * k * 1.1, hip + 3.6), .4), [LEATHER[0]] * 3, line=1)
    c.part(poly((x - 4.4 * k, sh), (x + 4.4 * k, sh), (x + 4 * k, hip), (x - 4 * k, hip)), GOLD if king else BRONZE)
    # Bras arrière et lance
    hand_y = sh + 5 * k
    if p["atk"] is None:
        hand = (x - 4.5 * k + p["sw"], hand_y + 1)
        a, b2 = (hand[0] + 3.5, hand[1] - 26 * k), (hand[0] - 1.8, hand[1] + 13 * k)
    else:
        t = p["atk"]
        hand = (x - 7 + 13 * t, sh + 1.5 - (1 - t) * 2)
        a, b2 = (hand[0] + 22 * k, hand[1] + 2.4), (hand[0] - 15 * k, hand[1] - 1.8)
    if king and p["atk"] is None:
        c.part(ell(x - 4.6 * k, sh + 1, 2.8, 2.6), GOLD)
    c.part(limb((x - 3.5 * k, sh + 2), hand, 1.7 * k, 1.3 * k), SKIN)
    c.part(limb(a, b2, .72), WOOD)
    ang = math.degrees(math.atan2(a[1] - b2[1], a[0] - b2[0]))
    tip = polar(a, ang, 5.5 * k)
    c.part(poly(polar(a, ang + 90, 1.8), tip, polar(a, ang - 90, 1.8), polar(a, ang + 180, 1.5)), SILVER)
    c.dot(hand[0], hand[1], SKIN[2])
    # Tête : casque corinthien, cimier
    hx, hy = x + 1.0, sh - 4.6 * k
    if king:
        # Cimier transversal : large éventail vu de trois quarts.
        c.part(poly((hx - 8.5, hy - 2.5), (hx - 7, hy - 8), (hx - 1, hy - 11.5), (hx + 6, hy - 9.5), (hx + 8, hy - 4.5), (hx + 2, hy - 5)), RED)
        for i in range(-3, 4):
            c.part(limb((hx + i * 1.7, hy - 5), (hx + i * 2.2, hy - 9.5 + abs(i) * .7), .35), [RED[2]] * 3, line=1)
    else:
        c.part(poly((hx - 1, hy - 4), (hx + 3.5, hy - 6.6), (hx + 1, hy - 9), (hx - 4, hy - 8.4), (hx - 7.6, hy - 4), (hx - 7.6, hy + 2.5),
                    (hx - 4.6, hy + 1)), RED)
    c.part(many(ell(hx, hy, 4.4 * k, 4.6 * k), poly((hx - 2.5 * k, hy), (hx + 4.4 * k, hy), (hx + 4 * k, hy + 5.4 * k), (hx - 1 * k, hy + 5 * k))),
           GOLD if king else BRONZE)
    c.part(poly((hx + 1.2, hy - .2), (hx + 4.6 * k, hy - .4), (hx + 4.6 * k, hy + 1.2), (hx + 3, hy + 1.2), (hx + 2.8, hy + 5), (hx + 2, hy + 5), (hx + 1.8, hy + 1.2)),
           [(24, 12, 10)] * 3, line=1)
    # Grand bouclier rond de bronze, lambda carmin (motif antique)
    sx, sy = x + 5.2 * k, sh + 7.2 * k
    if p["atk"] is not None:
        sx -= 1.5 * p["atk"]
        sy += 1.0 * p["atk"]
    r = 7.0 * k
    c.part(ell(sx, sy, r * .86, r), BRONZE)
    c.part(ell(sx, sy, r * .62, r * .74), RED if not king else CAPE)
    c.part(many(limb((sx, sy - r * .48), (sx - r * .34, sy + r * .45), .62), limb((sx, sy - r * .48), (sx + r * .34, sy + r * .45), .62)),
           [GOLD[1], GOLD[2], GOLD[2]], line=.8)
    c.dot(sx - r * .55, sy - r * .62, (255, 246, 205))
    c.dot(sx - r * .40, sy - r * .74, (255, 246, 205))
    return c.outline(), (gx, gy)


# ------------------------------------------------------------------ Humanoïdes ennemis

def levy(kind, f):
    c = Canvas(64, 48)
    gx, gy = 26, 43
    p = pose(kind, f)
    x, hip = gx + p["lean"], gy - 9 + p["bob"]
    sh = hip - 9.5
    legs(c, gx, gy, 9, p, INDIGO2, LEATHER, w=1.8)
    c.part(poly((x - 3.6, sh), (x + 3.6, sh), (x + 5.4, hip + 4.5), (x - 5.4, hip + 4.5)), INDIGO)
    c.part(poly((x - 4.2, hip - 1.6), (x + 4.2, hip - 1.6), (x + 4.4, hip + .2), (x - 4.4, hip + .2)), PALEGOLD)
    t = p["atk"]
    if t is None:
        hand = (x - 3.5 - p["sw"], sh + 6.5)
        a, b = (hand[0] + 8, hand[1] - 15), (hand[0] - 4, hand[1] + 7.5)
    else:
        hand = (x - 6 + 12 * t, sh + 3)
        a, b = (hand[0] + 14, hand[1] + 1), (hand[0] - 10, hand[1] - 1)
    c.part(limb((x - 3, sh + 2), hand, 1.6, 1.2), INDIGO)
    c.part(limb(a, b, .65), WOOD)
    ang = math.degrees(math.atan2(a[1] - b[1], a[0] - b[0]))
    c.part(poly(polar(a, ang + 90, 1.4), polar(a, ang, 4), polar(a, ang - 90, 1.4)), IRON)
    hx, hy = x + .8, sh - 4
    c.part(ell(hx + .6, hy + .6, 3.4, 3.9), SKIN)
    c.part(many(ell(hx - .4, hy - 2.2, 4.8, 3.1, -.15), poly((hx - 4.4, hy - 2), (hx - 5.8, hy + 4), (hx - 3.2, hy + 3), (hx - 2, hy - 1))), BONE)
    c.part(limb((hx - 4.4, hy - 1.2), (hx + 3.6, hy - 3.4), .5), INDIGO, line=1)
    c.dot(hx + 2.4, hy + .6, (20, 12, 12))
    c.part(poly((hx + .2, hy + 2.6), (hx + 3.6, hy + 2), (hx + 2.8, hy + 5)), BLACK, line=.8)
    # Bouclier d'osier, haut et étroit
    sx, sy = x + 5.4, sh + 7.4
    c.part(poly((sx - 3.4, sy - 6), (sx + 2.6, sy - 6.6), (sx + 3.4, sy + 5.4), (sx - 2.8, sy + 6.6)), WICKER)
    for i in range(-2, 3):
        c.part(limb((sx - 2.6, sy + i * 2.4), (sx + 2.6, sy + i * 2.4 - .4), .35), [WICKER[0]] * 3, line=1)
    return c.outline(), (gx, gy)


def archer(kind, f):
    c = Canvas(64, 48)
    gx, gy = 26, 43
    p = pose(kind, f)
    x, hip = gx + p["lean"] * .4, gy - 9 + p["bob"]
    sh = hip - 9.5
    legs(c, gx, gy, 9, p, VERDI, LEATHER, w=1.7)
    # Carquois
    c.part(limb((x - 6.5, sh - 2), (x - 3.5, sh + 7), 1.7, 1.4), LEATHER)
    for i in (-1, 0, 1):
        c.dot(x - 7 + i, sh - 4, BONE[2])
        c.dot(x - 7 + i, sh - 3, BONE[1])
    c.part(poly((x - 3.4, sh - .5), (x + 3.6, sh - .5), (x + 5.6 + p["sw"], gy - 3), (x - 5.6 + p["sw"], gy - 3)), VERDI)
    c.part(poly((x - 3.8, hip - 1.2), (x + 4, hip - 1.2), (x + 4.2, hip + .4), (x - 4, hip + .4)), LEATHER)
    hx, hy = x + .8, sh - 3.6
    c.part(many(ell(hx, hy, 4.4, 4.8), poly((hx - 3, hy - 4), (hx - 7, hy + 1), (hx - 4, hy + 5), (hx + 2, hy + 5))), VERDI)
    c.part(ell(hx + 2.2, hy + .8, 2.2, 3.0), [(26, 20, 22)] * 3, line=.7)
    c.dot(hx + 3, hy + .2, BONE[2])
    # Arc : tiré vers le haut à l'attaque
    drawn = {None: 0.0}.get(p["atk"], None)
    up = -34 if p["atk"] is not None else -8
    pull = 0.0 if p["atk"] is None else [4, 7, 8.5, 0, 0, 2][f]
    bx, by = polar((x + 1, sh + 3), up, 8.5)
    c.part(limb((x + 2.6, sh + 2), (bx, by), 1.5, 1.2), VERDI)
    pts = [polar((bx, by), up + a, r) for a, r in ((-104, 12.5), (-88, 9.5), (-50, 4.2), (0, 2.6), (50, 4.2), (88, 9.5), (104, 12.5))]
    for q, r in zip(pts, pts[1:]):
        c.part(limb(q, r, .75), WOOD, line=.7)
    nock = polar((bx, by), up + 180, 2.4 + pull)
    for q in (pts[0], pts[-1]):
        c.part(limb(q, nock, .34), [BONE[1]] * 3, line=1)
    if pull > 0:
        c.part(limb(nock, polar((bx, by), up, 5), .5), BONE)
        c.part(limb((x - 2.4, sh + 2), nock, 1.5, 1.1), VERDI)
    return c.outline(), (gx, gy)


def mask(kind, f):
    c = Canvas(68, 52)
    gx, gy = 28, 47
    p = pose(kind, f)
    x, hip = gx + p["lean"], gy - 10.5 + p["bob"]
    sh = hip - 11
    c.part(poly((x - 3, sh), (x + 1, sh), (x - 2, hip + 5), (x - 9 + p["sw"], gy - 4), (x - 7, hip)), BLACK)
    legs(c, gx, gy, 10.5, p, BLACK, BLACK, w=2.1)
    c.part(poly((x - 4.4, sh), (x + 4.6, sh), (x + 5.4, hip + 6), (x + 1, hip + 4), (x - 5.4, hip + 6)), BLACK)
    for i in range(3):  # lamelles d'acier
        c.part(limb((x - 3.4, sh + 3 + i * 2.8), (x + 3.6, sh + 3.4 + i * 2.8), .5), [IRON[0], IRON[1], IRON[1]], line=1)
    c.part(poly((x - 4.4, hip - 1), (x + 4.6, hip - 1), (x + 4.8, hip + 1), (x - 4.6, hip + 1)), PALEGOLD)

    def blade(hand, ang, n):
        c.part(poly(polar(hand, ang + 90, .9), polar(polar(hand, ang, n * .6), ang + 90, 1.7), polar(hand, ang + 7, n),
                    polar(polar(hand, ang, n * .6), ang - 90, .8), polar(hand, ang - 90, .9)), SILVER)
        c.part(limb(polar(hand, ang + 90, 1.8), polar(hand, ang - 90, 1.8), .6), PALEGOLD)
    a1 = [-115, -135, -140, 18, 34, -30][f] if p["atk"] is not None else -58 + p["sw"] * 10
    a2 = [-80, -100, -105, -14, 8, -40][f] if p["atk"] is not None else -28 - p["sw"] * 10
    h1 = polar((x - 3, sh + 2), a1 * .4 + 45, 7)
    c.part(limb((x - 3, sh + 2), h1, 1.9, 1.4), BLACK)
    blade(h1, a1, 17)
    hx, hy = x + 1, sh - 4.4
    c.part(many(ell(hx - .4, hy - .4, 4.9, 5.2), poly((hx - 5, hy), (hx - 6.4, hy + 6), (hx, hy + 6))), BLACK)
    c.part(ell(hx + 1.4, hy + .6, 3.4, 4.4), SILVER)
    for q in ((0.2, -.6), (1.2, -.2), (3.2, -.2), (4.2, -.6)):
        c.dot(hx + q[0], hy + q[1], (16, 16, 26))
    for q in ((.4, 2.2), (1.2, 3), (2.2, 3.2), (3.2, 3), (4, 2.2)):
        c.dot(hx + q[0], hy + q[1], (16, 16, 26))
    h2 = polar((x + 3.4, sh + 2.4), a2 * .4 + 30, 6.5)
    c.part(limb((x + 3.4, sh + 2.4), h2, 1.9, 1.4), BLACK)
    blade(h2, a2, 16)
    return c.outline(), (gx, gy)


def alchemist(kind, f):
    c = Canvas(60, 50)
    gx, gy = 26, 45
    p = pose(kind, f)
    x, hip = gx + p["lean"] * .5, gy - 9 + p["bob"]
    sh = hip - 8.5
    legs(c, gx, gy, 7, p, LEATHER, LEATHER, w=1.5, stride=3)
    # Dos voûté chargé de fioles
    c.part(ell(x - 4, sh + 2.4, 5.2, 5.6, .3), LEATHER)
    for q in ((-7.5, -1.6), (-6, 3.4)):
        c.part(ell(x + q[0], sh + q[1], 1.6, 1.9), FIRE)
    c.part(poly((x - 3.4, sh - .5), (x + 3.8, sh + 1), (x + 5.8 + p["sw"], gy - 1.6), (x - 6 + p["sw"], gy - 1.6)), BONE)
    c.part(limb((x + 1, sh + 6), (x + .4 + p["sw"] * .6, gy - 3), .5), [BONE[0]] * 3, line=1)
    c.part(poly((x - 4, hip - 1), (x + 4.4, hip - .6), (x + 4.6, hip + 1), (x - 4.2, hip + .8)), VERDI)
    hx, hy = x + 3.6, sh - 2.4
    c.part(ell(hx, hy, 3.7, 3.9), GREY)
    c.part(poly((hx - .6, hy + 1), (hx + 3.8, hy + .8), (hx + 3.4, hy + 9), (hx + 1.6, hy + 6.6)), BONE)
    c.part(poly((hx - 4.4, hy - 1), (hx - 1, hy - 5), (hx + 3.6, hy - 2.4), (hx - 1, hy - 1.4), (hx - 3.6, hy + 4)), BONE)
    c.dot(hx + 2.2, hy - .2, FIRE[2])
    t = p["atk"]
    pot = (x + 8.5, sh + 8 + p["sw"] * .5) if t is None else [(x - 5, sh - 7), (x - 7, sh - 8), (x - 6, sh - 9), (x + 11, sh - 3), None, None][f]
    end = pot if pot else (x + 10, sh + 4)
    c.part(limb((x + 1, sh + 3), end, 1.8, 1.3), BONE)
    if pot:
        c.part(ell(pot[0], pot[1], 3.2, 3.3), VERDI)
        c.part(poly((pot[0] - 1.8, pot[1] - 3), (pot[0] - 1.4, pot[1] - 6), (pot[0] + .4, pot[1] - 8.4), (pot[0] + 1.8, pot[1] - 5), (pot[0] + 1.8, pot[1] - 3)), FIRE)
    return c.outline(), (gx, gy)


def brute(kind, f):
    c = Canvas(120, 84)
    gx, gy = 46, 77
    p = pose(kind, f)
    x, hip = gx + p["lean"] * 1.8, gy - 16 + p["bob"] * 1.6
    sh = hip - 21
    legs(c, gx, gy, 16, p, GREY, IRON, w=4.6, stride=6, hipw=6)
    c.part(poly((x - 8, hip - 3), (x + 9, hip - 3), (x + 11, hip + 8), (x + 1, hip + 5), (x - 10, hip + 8)), LEATHER)
    t = p["atk"]
    ang = [-120, -140, -148, 12, 30, -20][f] if t is not None else -128 + p["sw"] * 4
    hand = [(x - 9, sh + 2), (x - 11, sh - 3), (x - 11, sh - 5), (x + 17, sh + 15), (x + 15, sh + 19), (x + 6, sh + 14)][f] if t is not None \
        else (x - 12, sh + 13)

    def blade():
        c.part(limb(polar(hand, ang + 180, 7), polar(hand, ang, 7), 1.3), WOOD)
        g = polar(hand, ang, 6)
        c.part(poly(polar(g, ang + 90, 2.4), polar(polar(g, ang, 24), ang + 90, 6.4), polar(g, ang + 4, 34), polar(polar(g, ang, 28), ang - 90, 3),
                    polar(g, ang - 90, 2.4)), IRON)
        for i in (9, 16, 22):
            q = polar(polar(g, ang, i), ang + 90, 2)
            c.dot(*q, IRON[0])
            c.dot(q[0] + 1, q[1], IRON[0])
    if t is None:
        c.part(limb((x - 10, sh + 3), hand, 5, 3.6), GREY)
        blade()
    # Torse massif, ventre et chaînes
    c.part(many(ell(x, sh + 8, 13.5, 11), ell(x + .5, hip - 5, 10.5, 8)), GREY)
    c.part(limb((x - 11, sh + 2), (x + 9, hip - 3), .9), IRON)
    c.part(limb((x + 11, sh + 3), (x - 8, hip - 3), .9), IRON)
    c.part(ell(x + .4, sh + 9.4, 2.6), IRON)
    c.part(ell(x + 3, sh + 6.4, 4, 2.4), [GREY[1], GREY[1], GREY[2]], line=.75)
    # Tête sous masque de fer
    hx, hy = x + 5, sh - 4
    c.part(ell(hx, hy, 6.4, 7), IRON)
    c.part(poly((hx - 5.8, hy - 2.6), (hx + 6.4, hy - 2.6), (hx + 6.4, hy - 1), (hx - 5.8, hy - 1)), [IRON[0]] * 3, line=1)
    c.part(poly((hx + .4, hy - .6), (hx + 5.8, hy - .8), (hx + 5.6, hy + 1), (hx + .6, hy + 1)), [(10, 10, 16)] * 3, line=1)
    c.dot(hx + 2, hy, (236, 220, 150))
    c.dot(hx + 4.6, hy, (236, 220, 150))
    for i in range(3):
        c.part(limb((hx + 1 + i * 1.8, hy + 3), (hx + 1 + i * 1.8, hy + 5.4), .4), [(14, 14, 20)] * 3, line=1)
    if t is not None:
        c.part(limb((x + 9, sh + 4), hand, 5, 3.6), GREY)
        blade()
        c.part(ell(hand[0], hand[1], 3.6), GREY)
    else:
        c.part(limb((x + 11, sh + 4), (x + 14 - p["sw"] * 3, sh + 18), 5, 4), GREY)
        c.part(many(ell(x + 14 - p["sw"] * 3, sh + 16.4, 4.6, 2)), IRON)
        c.part(limb((x + 15 - p["sw"] * 3, sh + 18), (x + 13 - p["sw"] * 5, sh + 27), .8), IRON)
    return c.outline(), (gx, gy)


def minotaur(kind, f):
    c = Canvas(124, 88)
    gx, gy = 48, 81
    p = pose(kind, f)
    x, hip = gx + p["lean"] * 1.8, gy - 18 + p["bob"] * 1.6
    sh = hip - 20
    c.part(limb((x - 7, hip), (x - 15, hip + 7 + p["sw"] * 2), 1.2, .8), BLUEFUR)
    c.part(ell(x - 16, hip + 9 + p["sw"] * 2, 2, 3), BLACK)
    legs(c, gx, gy, 18, p, BLUEFUR, BONE, w=4.4, stride=7, hipw=6)
    c.part(poly((x - 7, hip - 3), (x + 8, hip - 3), (x + 10, hip + 9), (x + 1, hip + 6), (x - 9, hip + 8)), INDIGO)
    c.part(poly((x - 8, hip - 4), (x + 9, hip - 4), (x + 9, hip - 1.4), (x - 8, hip - 1.4)), PALEGOLD)
    t = p["atk"]
    ang = [-110, -128, -135, 20, 38, -10][f] if t is not None else -122 + p["sw"] * 4
    hand = [(x - 7, sh), (x - 10, sh - 3), (x - 10, sh - 5), (x + 18, sh + 14), (x + 16, sh + 18), (x + 8, sh + 12)][f] if t is not None \
        else (x - 12, sh + 13)

    def axe():
        a, b = polar(hand, ang, 26), polar(hand, ang + 180, 11)
        c.part(limb(a, b, 1.2), WOOD)
        h = polar(hand, ang, 21)
        for s in (90, -90):
            c.part(poly(polar(h, ang + s, 1), polar(polar(h, ang, 6), ang + s, 7), polar(h, ang + s, 9.5), polar(polar(h, ang + 180, 6), ang + s, 7)), IRON)
    if t is None:
        c.part(limb((x - 10, sh + 3), hand, 4.8, 3.4), BLUEFUR)
        axe()
    c.part(many(ell(x, sh + 7, 13.5, 10), ell(x + .5, hip - 5, 9, 8)), BLUEFUR)
    c.part(ell(x + 3, sh + 8, 6.5, 6), [BLUEFUR[1], BLUEFUR[1], BLUEFUR[2]], line=.8)
    c.part(limb((x - 11, sh + 1), (x + 8, hip - 5), 1.2), LEATHER)
    # Tête basse, mufle, cornes d'os
    hx, hy = x + 9, sh - 2
    c.part(many(limb((hx - 4, hy - 5), (hx - 11, hy - 8), 1.9, 1.5), limb((hx - 11, hy - 8), (hx - 12, hy - 14), 1.5, .5)), BONE)
    c.part(many(ell(hx - 1, hy, 7.4, 6.6), limb((hx + 1, hy + 2), (hx + 8, hy + 5), 4.6, 3.4)), BLUEFUR)
    c.part(ell(hx + 9, hy + 5.4, 3, 3.2), GREY)
    c.dot(hx + 10, hy + 5, (12, 12, 18))
    c.part(ell(hx + 9.4, hy + 8.6, 1.4), PALEGOLD)
    c.dot(hx + 3, hy - .6, (250, 226, 130))
    c.dot(hx + 4, hy - .4, (250, 226, 130))
    c.part(many(limb((hx + 1, hy - 5), (hx + 8, hy - 9), 2.1, 1.6), limb((hx + 8, hy - 9), (hx + 12, hy - 15), 1.6, .5)), BONE)
    if t is not None:
        c.part(limb((x + 9, sh + 4), hand, 4.8, 3.4), BLUEFUR)
        axe()
        c.part(ell(hand[0], hand[1], 3.4), BLUEFUR)
    else:
        c.part(limb((x + 10, sh + 5), (x + 13 - p["sw"] * 3, sh + 19), 4.8, 3.6), BLUEFUR)
        c.part(ell(x + 13 - p["sw"] * 3, sh + 17, 4.2, 1.8), PALEGOLD)
    return c.outline(), (gx, gy)


def hound(kind, f):
    c = Canvas(60, 38)
    gx, gy = 27, 33
    a = f / WALK * math.tau if kind == "walk" else 0
    run = kind == "walk"
    y = gy - 11 - (abs(math.sin(a)) * 2 if run else 0)
    lunge = [-2, -3, -2, 6, 4, 1][f] if kind == "attack" else 0
    x = gx + lunge
    for side, base, ph in ((0, -8, .6), (0, 7, 2.6), (1, -7, 0), (1, 8, 3.4)):
        s = math.sin(a + ph) * 6 if run else (1.5 if base > 0 else -1.5)
        lift = max(0, math.cos(a + ph)) * 3 if run else 0
        cols = BLACK if side else [tuple(int(v * .6) for v in q) for q in BLACK]
        hip, foot = (x + base, y + 2), (gx + base + s + lunge * .4, gy - 1 - lift)
        k = knee(hip, foot, -1.5 if base < 0 else 1)
        c.part(limb(hip, k, 2.5, 1.6), cols)
        c.part(many(limb(k, foot, 1.5, 1.1), limb(foot, (foot[0] + 1.4, foot[1]), 1)), cols)
    c.part(many(limb((x - 11, y - 1), (x - 18, y - 6 + math.sin(a) * 1.5), 1.2, .6)), BLACK)
    c.part(many(ell(x - 7, y, 6, 5), ell(x + 5, y - .5, 7.4, 6), limb((x - 6, y), (x + 5, y), 4.4)), BLACK)
    # Barde d'indigo et d'or pâle
    c.part(poly((x - 6, y - 5), (x + 3, y - 6), (x + 3, y + 2.4), (x - 6, y + 2)), INDIGO)
    c.part(limb((x - 6, y + 2), (x + 3, y + 2.4), .6), PALEGOLD)
    hx, hy = x + 14, y - 5
    c.part(limb((x + 8, y - 2), (hx - 1, hy + 1), 4.4, 3.8), BLACK)
    c.part(limb((x + 9.6, y - 7), (x + 11, y + 3), 1.1), IRON)
    for q in ((8.6, -8.6), (12.6, 2), (11.4, -8)):
        c.dot(x + q[0], y + q[1], BONE[2])
    c.part(poly((hx - 2, hy - 3), (hx - 3.4, hy - 8), (hx + 1.6, hy - 4)), BLACK)
    jaw = 3.0 if kind == "attack" and f in (2, 3) else 1.0
    c.part(limb((hx, hy + 2), (hx + 6, hy + 1.6 + jaw), 1.5, 1), BLACK)
    c.part(many(ell(hx, hy, 4.4, 3.8), limb((hx + 1, hy + .4), (hx + 7, hy + .8), 2.6, 1.8)), BLACK)
    c.dot(hx + 1.6, hy - 1, (240, 214, 120))
    for i in (3.6, 5.4, 7):
        c.dot(hx + i, hy + 2.8, BONE[2])
    return c.outline(), (gx, gy)


# ------------------------------------------------------------------ Boss

def elephant(kind, f):
    c = Canvas(210, 142)
    gx, gy = 88, 133
    a = f / WALK * math.tau if kind == "walk" else 0
    run = kind == "walk"
    up = [0, 4, 7, -2, -1, 0][f] if kind == "attack" else 0
    y = gy - 52 - (abs(math.sin(a)) * 2 if run else 0) - up * .6
    x = gx + ([-1, -3, -4, 7, 6, 2][f] if kind == "attack" else 0)
    dark = [tuple(int(v * .6) for v in q) for q in GREY]
    for side, base, ph in ((0, -24, .8), (0, 26, 3.6), (1, -30, 0), (1, 20, 2.8)):
        s = math.sin(a + ph) * 6 if run else 0
        lift = max(0, math.cos(a + ph)) * 4 if run else (up * 2.2 if base > 0 else 0)
        cols = GREY if side else dark
        foot = (gx + base + s + (x - gx) * .4, gy - 5 - lift)
        c.part(many(limb((x + base, y + 14), (foot[0], foot[1] - 10), 9.5, 7.6), limb((foot[0], foot[1] - 10), foot, 7.6, 7.8)), cols)
        for i in (-4, 0, 4):
            c.part(ell(foot[0] + i + 1, foot[1] + 3.4, 1.7, 1.3), BONE, line=.7)
        c.part(limb((foot[0] - 6.5, foot[1] - 7), (foot[0] + 6.5, foot[1] - 7), 1.5), PALEGOLD if side else INDIGO)
    c.part(limb((x - 40, y - 8), (x - 47, y + 18 + math.sin(a) * 3), 1.8, 1), GREY)
    c.part(many(ell(x - 14, y, 31, 24), ell(x + 10, y - 2, 27, 23)), GREY)
    # Caparaçon indigo et or
    c.part(poly((x - 34, y - 19), (x - 14, y - 26), (x + 18, y - 25), (x + 24, y - 14), (x + 21, y + 17), (x + 10, y + 13), (x, y + 19), (x - 12, y + 13),
                (x - 24, y + 18), (x - 36, y + 10)), INDIGO)
    c.part(many(limb((x - 35, y + 7), (x - 24, y + 14), 1.4), limb((x - 24, y + 14), (x - 12, y + 9), 1.4), limb((x - 12, y + 9), (x, y + 15), 1.4),
                limb((x, y + 15), (x + 10, y + 9), 1.4), limb((x + 10, y + 9), (x + 21, y + 13), 1.4)), PALEGOLD)
    for cx in (-22, -4, 13):
        c.part(ell(x + cx, y - 3, 4.6), PALEGOLD)
        c.part(ell(x + cx, y - 3, 2.2), INDIGO2)
    # Tour de guerre crénelée et ses lances
    for i in (-20, -8, 5):
        c.part(limb((x + i, y - 48), (x + i + 7, y - 71), .8), WOOD)
        c.part(poly((x + i + 5.4, y - 70), (x + i + 9, y - 77), (x + i + 9.2, y - 69.6)), IRON)
    for i in (-14, 3):
        c.part(ell(x + i, y - 53, 4, 4.6), BLACK)
        c.part(ell(x + i + 1.4, y - 52.4, 2.4, 3), SILVER)
    c.part(poly((x - 27, y - 50), (x + 14, y - 50), (x + 11, y - 23), (x - 23, y - 23)), WOOD)
    for i in range(4):
        c.part(poly((x - 28 + i * 11.4, y - 54), (x - 21 + i * 11.4, y - 54), (x - 21 + i * 11.4, y - 47), (x - 28 + i * 11.4, y - 47)), WOOD)
    c.part(limb((x - 25, y - 38), (x + 12, y - 38), 1.5), PALEGOLD)
    c.part(limb((x - 24, y - 26), (x + 11, y - 26), 1.5), PALEGOLD)
    c.part(poly((x - 12, y - 45), (x + 1, y - 45), (x - 5.4, y - 30)), INDIGO)
    # Tête, oreille, trompe, défenses
    hx, hy = x + 45, y - 12 - up
    c.part(many(limb((x + 24, y - 4), (hx - 4, hy + 2), 18, 15), ell(hx, hy, 17, 18)), GREY)
    tr = [(hx + 13, hy + 8), (hx + 22, hy + 22), (hx + 21, hy + 38), (hx + 26 + math.sin(a) * 2, hy + 48)] if up <= 2 and kind != "attack" or f in (3, 4, 5) else \
        [(hx + 13, hy + 6), (hx + 26, hy + 6), (hx + 33, hy - 8), (hx + 29, hy - 22)]
    c.part(many(limb(tr[0], tr[1], 7.6, 5.6), limb(tr[1], tr[2], 5.6, 4.2), limb(tr[2], tr[3], 4.2, 3)), GREY)
    c.part(many(limb((hx + 9, hy + 15), (hx + 24, hy + 27), 3.2, 2.6), limb((hx + 24, hy + 27), (hx + 40, hy + 20), 2.6, .8)), BONE)
    for q in ((15, 20), (25, 27)):
        c.part(ell(hx + q[0], hy + q[1], 3.4, 3.2), IRON)
    c.part(poly((hx - 2, hy - 20), (hx + 13, hy - 15), (hx + 19, hy + 1), (hx + 11, hy - 2), (hx + 2, hy - 8)), INDIGO)
    c.part(limb((hx + 1, hy - 8), (hx + 18, hy + 1), 1.3), PALEGOLD)
    c.part(ell(hx + 9, hy - 10, 2.8), PALEGOLD)
    c.dot(hx + 10, hy + 3, (250, 226, 130))
    c.dot(hx + 11, hy + 3, (250, 226, 130))
    c.dot(hx + 10, hy + 4, (20, 16, 20))
    flap = math.sin(a) * 2 - up * .5
    c.part(poly((hx - 6, hy - 13), (hx - 20 - flap, hy - 15), (hx - 26 - flap, hy + 4), (hx - 17 - flap, hy + 20), (hx - 6, hy + 10)), GREY)
    c.part(poly((hx - 9, hy - 8), (hx - 18 - flap, hy - 9), (hx - 21 - flap, hy + 4), (hx - 15 - flap, hy + 13)), [GREY[0], tuple((np.array(GREY[0]) + GREY[1]) // 2), GREY[1]], line=.85)
    return c.outline(), (gx, gy)


def cyclops(kind, f):
    c = Canvas(200, 140)
    gx, gy = 80, 131
    p = pose(kind, f)
    x, hip = gx + p["lean"] * 2.4, gy - 34 + p["bob"] * 2
    sh = hip - 40
    legs(c, gx, gy, 34, p, VERDI, VERDI, w=9, stride=10, hipw=12)
    c.part(poly((x - 16, hip - 6), (x + 17, hip - 6), (x + 21, hip + 15), (x + 10, hip + 10), (x + 1, hip + 17), (x - 9, hip + 10), (x - 19, hip + 14)), LEATHER)
    t = p["atk"]
    ang = [-118, -135, -142, 24, 42, -10][f] if t is not None else -116 + p["sw"] * 3
    hand = [(x - 16, sh - 2), (x - 20, sh - 8), (x - 20, sh - 11), (x + 33, sh + 30), (x + 30, sh + 38), (x + 16, sh + 26)][f] if t is not None \
        else (x - 24, sh + 26)

    def club():
        a, b = polar(hand, ang, 48), polar(hand, ang + 180, 10)
        c.part(limb(b, a, 3.2, 9), WOOD)
        for i, s in ((22, 5), (33, -6), (42, 6), (28, -5), (47, -5)):
            q = polar(polar(hand, ang, i), ang + 90, s)
            c.part(poly(polar(q, ang, 2.4), polar(q, ang + (90 if s > 0 else -90), 6), polar(q, ang + 180, 2.4)), BONE)
        c.part(limb(polar(polar(hand, ang, 14), ang + 90, 4), polar(polar(hand, ang, 14), ang - 90, 4), 1.3), IRON)
    if t is None:
        c.part(limb((x - 20, sh + 6), hand, 9, 6.6), VERDI)
        club()
    c.part(many(ell(x, sh + 13, 26, 20), ell(x + 2, hip - 11, 20, 17)), VERDI)
    c.part(ell(x + 8, sh + 11, 10, 7), [VERDI[1], VERDI[1], VERDI[2]], line=.8)
    c.part(ell(x + 5, hip - 9, 13, 11), [VERDI[1], VERDI[1], VERDI[2]], line=.85)
    c.part(limb((x - 20, sh + 2), (x + 15, hip - 8), 2.4), LEATHER)
    for i in range(4):  # crânes du baudrier
        q = (x - 14 + i * 8, sh + 7 + i * 7)
        c.part(ell(*q, 3, 3.1), BONE)
        c.dot(q[0] - 1, q[1], (20, 16, 20))
        c.dot(q[0] + 1.4, q[1], (20, 16, 20))
    hx, hy = x + 9, sh - 9
    c.part(many(ell(hx, hy, 13.6, 14), limb((hx + 1, hy + 8), (hx + 8, hy + 10), 7, 5)), VERDI)
    c.part(poly((hx - 13, hy - 3), (hx - 6, hy - 15), (hx + 6, hy - 14), (hx - 2, hy - 9), (hx - 9, hy + 6)), BLACK)
    c.part(ell(hx + 5, hy - 2, 6, 5.4), BONE)
    c.part(ell(hx + 7, hy - 1.6, 2.8, 3.2), PALEGOLD)
    c.part(ell(hx + 7.6, hy - 1.4, 1.2, 1.8), [(14, 10, 14)] * 3, line=1)
    c.part(limb((hx - 2, hy - 8.4), (hx + 12, hy - 6.4), 1.8), VERDI)
    c.part(poly((hx + 1, hy + 9), (hx + 13, hy + 8), (hx + 11, hy + 12), (hx + 3, hy + 12.6)), [(22, 14, 18)] * 3, line=.8)
    for i in (3, 7, 11):
        c.part(poly((hx + i - 1.3, hy + 12.5), (hx + i, hy + 7.6), (hx + i + 1.3, hy + 12.4)), BONE, line=.8)
    if t is not None:
        c.part(limb((x + 19, sh + 7), hand, 9, 6.6), VERDI)
        club()
        c.part(ell(hand[0], hand[1], 6.4), VERDI)
    else:
        c.part(limb((x + 21, sh + 8), (x + 28 - p["sw"] * 5, sh + 36), 9, 7), VERDI)
        c.part(ell(x + 28 - p["sw"] * 5, sh + 39, 6.6), VERDI)
        c.part(ell(x + 27 - p["sw"] * 5, sh + 31, 7.8, 2.8), IRON)
    return c.outline(), (gx, gy)


def godking(kind, f):
    c = Canvas(170, 122)
    gx, gy = 70, 113
    p = pose(kind, f)
    x, hip = gx + p["lean"] * 1.8, gy - 35 + p["bob"] * 1.6
    sh = hip - 27
    # Pagne long et cape d'ombre étoilée
    c.part(poly((x - 14, sh - 2), (x + 4, sh - 2), (x - 6, hip + 10), (x - 16 + p["sw"] * 3, gy - 4), (x - 33 + p["sw"] * 3, gy - 6), (x - 22, hip)), INDIGO2)
    for q in ((-18, 4), (-22, 14), (-15, 18), (-25, 24), (-19, -8), (-14, 8)):
        c.dot(x + q[0], hip + q[1], PALEGOLD[2])
    legs(c, gx, gy, 35, p, DUSKSKIN, PALEGOLD, w=5.6, stride=9, hipw=8)
    c.part(poly((x - 11, hip - 4), (x + 12, hip - 4), (x + 15, hip + 12), (x + 6, hip + 26 + p["sw"]), (x - 3, hip + 26 + p["sw"]), (x - 13, hip + 12)), INDIGO)
    c.part(poly((x - 2, hip - 2), (x + 5, hip - 2), (x + 6, hip + 24), (x - 2, hip + 24)), PALEGOLD)
    c.part(poly((x - 12, hip - 6), (x + 13, hip - 6), (x + 13, hip - 1.4), (x - 12, hip - 1.4)), PALEGOLD)
    c.part(many(poly((x - 17, sh), (x + 17, sh), (x + 11, hip - 5), (x - 10, hip - 5)), ell(x - 13, sh + 4, 7), ell(x + 14, sh + 4, 7)), DUSKSKIN)
    # Chaînes d'or pâle en arcs sur le torse
    for r in (8, 13, 18):
        for i in range(12):
            a = math.radians(20 + i * 12.4)
            q = (x + 1 + math.cos(a) * r * .95, sh - 3 + math.sin(a) * r)
            c.part(ell(*q, 1.1), PALEGOLD, line=.7)
    t = p["atk"]
    up = [6, 14, 16, 2, 0, 2][f] if t is not None else 0
    # Tête haute, tiare à rayons, yeux de braise pâle
    hx, hy = x + 3, sh - 10
    for a in (-150, -125, -100, -78, -54, -30):
        q = polar((hx, hy - 4), a, 8)
        c.part(poly(polar(q, a + 90, 1.7), polar(q, a, 10), polar(q, a - 90, 1.7)), PALEGOLD)
    c.part(limb((x + 1, sh + 1), (hx, hy + 4), 5, 4.6), DUSKSKIN)
    c.part(ell(hx, hy, 7.4, 9), DUSKSKIN)
    c.part(poly((hx - 7.6, hy - 5.6), (hx + 7.8, hy - 5.6), (hx + 7.2, hy - 2), (hx - 7.2, hy - 2)), PALEGOLD)
    for q in ((1.6, .4), (2.6, .4), (5, .4), (6, .4)):
        c.dot(hx + q[0], hy + q[1], (255, 250, 214))
    c.part(poly((hx - .6, hy + 4.6), (hx + 6.6, hy + 4.4), (hx + 4, hy + 13), (hx + 1, hy + 13)), PALEGOLD)
    c.part(limb((hx + 1.8, hy + 4), (hx + 5.4, hy + 4), .4), [(18, 14, 26)] * 3, line=1)
    # Bras et sceptre
    c.part(limb((x - 15, sh + 5), (x - 21 - p["sw"] * 2, sh + 22), 5, 4), DUSKSKIN)
    c.part(ell(x - 20.6 - p["sw"] * 2, sh + 17, 5, 2.2), PALEGOLD)
    c.part(ell(x - 21.4 - p["sw"] * 2, sh + 25, 4), DUSKSKIN)
    hand = (x + 25 + p["sw"], sh + 16 - up * 1.4)
    tilt = 6 if t is None else [0, -8, -10, 22, 18, 10][f]
    a, b = polar(hand, -90 + tilt, 31), polar(hand, 90 + tilt, 40 if up < 8 else 30)
    c.part(limb(a, b, 1.7), PALEGOLD)
    c.part(ell(a[0], a[1] - 3, 5.4), PALEGOLD)
    c.part(ell(a[0], a[1] - 3, 3), [(170, 214, 240), (214, 240, 255), (255, 255, 255)])
    for d in (-150, -90, -30):
        q = polar((a[0], a[1] - 3), d, 5)
        c.part(poly(polar(q, d + 90, 1.6), polar(q, d, 7), polar(q, d - 90, 1.6)), PALEGOLD)
    c.part(limb((x + 15, sh + 5), hand, 5.2, 4), DUSKSKIN)
    c.part(ell((x + 15 + hand[0] * 2) / 3, (sh + 5 + hand[1] * 2) / 3, 3.4, 4.4), PALEGOLD)
    c.part(ell(*hand, 3.8), DUSKSKIN)
    return c.outline(), (gx, gy)


# ------------------------------------------------------------------ Décors

def wall():
    """Tas de corps et de boucliers : anchor = centre de l'emprise au sol."""
    c = Canvas(48, 134)
    r = np.random.default_rng(5)
    c.part(poly((7, 24), (18, 12), (32, 14), (42, 26), (45, 122), (36, 131), (11, 131), (3, 120)), ramp("#120d10", "#1c151a", "#2a2026"))
    pal = [INDIGO, INDIGO2, VERDI, BLACK, WICKER, INDIGO, GREY]
    for i in range(46):
        y = 18 + i * 2.35
        x = 24 + r.uniform(-13, 13)
        cols = pal[r.integers(len(pal))]
        a = r.uniform(-25, 25) + (180 if r.random() < .5 else 0)
        n = r.uniform(9, 13)
        p, q = polar((x, y), a, n / 2), polar((x, y), a + 180, n / 2)
        kind = r.random()
        if kind < .62:  # un corps : torse, tête, membre
            c.part(limb(p, q, 3.0, 2.3), cols)
            c.part(ell(*polar(p, a, 3.4), 2.4, 2.3), SKIN if r.random() < .5 else (SILVER if r.random() < .4 else BONE))
            c.part(limb(q, polar(q, a + 180 + r.uniform(-50, 50), 5), 1.2, .9), cols)
        elif kind < .8:
            c.part(ell(x, y, 5, 5.4), BRONZE if r.random() < .55 else WICKER)
            c.part(ell(x, y, 1.6), IRON)
        else:
            c.part(limb(p, polar(q, a + 180, 6), .7), WOOD)
    for i in range(5):  # lances plantées
        x, y = 8 + i * 8, 40 + i * 19
        q = (x + r.uniform(-5, 5), y - 26)
        c.part(limb((x, y), q, .7), WOOD)
        c.part(poly((q[0] - 1.6, q[1]), (q[0], q[1] - 5), (q[0] + 1.6, q[1])), IRON)
    return c.outline(), (24, 76)


def stakes():
    c = Canvas(68, 132)
    r = np.random.default_rng(9)
    for i in range(8):
        y = 26 + i * 14
        for j in range(2):
            x = 16 + j * 20 + (i % 2) * 8
            a, b = (x, y), (x + 17 + r.uniform(-2, 2), y - 17 + r.uniform(-2, 2))
            c.part(limb((x + 9, y - 3), (x + 2, y - 13), 1.2), LEATHER)
            c.part(limb(a, b, 2.4, 1.7), WOOD)
            t = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
            c.part(poly(polar(b, t + 90, 2.0), polar(b, t, 7), polar(b, t - 90, 2.0)), BONE)
        c.part(limb((12, y - 1), (50, y - 2), 1.0), LEATHER)
    return c.outline(), (34, 72)


def oil():
    c = Canvas(96, 122)
    r = np.random.default_rng(3)
    blobs = [ell(48, 61, 38, 50)] + [ell(48 + math.cos(a) * 34, 61 + math.sin(a) * 46, r.uniform(7, 13), r.uniform(7, 12)) for a in np.linspace(0, math.tau, 13)]
    c.part(many(*blobs), ramp("#0d0a10", "#15111a", "#2b2432"))
    c.part(many(ell(38, 45, 17, 9, -.3), ell(60, 83, 14, 7, .2)), [(28, 24, 38), (36, 32, 52), (74, 70, 104)], line=1)
    c.part(many(ell(36, 43, 8, 3, -.3), ell(60, 81, 6, 2.2, .2)), [(80, 76, 104), (104, 98, 122), (150, 142, 150)], line=1)
    for q in ((30, 72), (66, 50), (50, 100), (44, 64)):
        c.part(ell(*q, 3, 1.8), [(40, 36, 54), (28, 24, 38), (92, 86, 112)], line=1)
    return c.outline((8, 6, 8)), (48, 61)


def rock():
    c = Canvas(26, 26)
    c.part(poly((4, 14), (7, 5), (15, 2), (22, 7), (23, 17), (17, 23), (8, 22)), ramp("#3b332e", "#6f6257", "#a39684"))
    c.part(poly((13, 8), (20, 9), (19, 16), (13, 17)), ramp("#4a4039", "#82756a", "#b3a693"), line=.8)
    return c.outline(), (13, 13)


# ------------------------------------------------------------------ Icônes 32x32

def icon(name):
    c = Canvas(32, 32)
    fire = [hexc("#8f3a12"), hexc("#ef8a2c"), hexc("#ffe08a")]

    def shield(x=16, y=16, r=11, cols=BRONZE, inner=RED):
        c.part(ell(x, y, r), cols)
        c.part(ell(x, y, r * .7), inner)
        c.part(many(limb((x, y - r * .45), (x - r * .32, y + r * .42), .9), limb((x, y - r * .45), (x + r * .32, y + r * .42), .9)), GOLD, line=.8)

    def spear(a, b, w=1.0, head=7.0):
        c.part(limb(a, b, w), WOOD)
        t = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
        c.part(poly(polar(b, t + 90, w + 1.8), polar(b, t, head), polar(b, t - 90, w + 1.8), polar(b, t + 180, 2)), SILVER)

    def bolt(x, y, s=1.0, cols=None):
        c.part(poly((x + 3 * s, y - 12 * s), (x - 6 * s, y + 1 * s), (x - 1 * s, y + 1 * s), (x - 4 * s, y + 12 * s), (x + 6 * s, y - 3 * s), (x + 1 * s, y - 3 * s), (x + 7 * s, y - 12 * s)),
               cols or [hexc("#c9962e"), hexc("#ffe27a"), hexc("#fffbe0")])

    def flame(x, y, s=1.0, cols=None):
        cols = cols or fire
        c.part(poly((x - 6 * s, y + 6 * s), (x - 7 * s, y), (x - 3 * s, y - 4 * s), (x - 1 * s, y - 11 * s), (x + 4 * s, y - 4 * s), (x + 7 * s, y + 1 * s), (x + 5 * s, y + 7 * s), (x, y + 9 * s)), cols)
        c.part(poly((x - 2.6 * s, y + 6 * s), (x - 2 * s, y + 1 * s), (x + .6 * s, y - 2.6 * s), (x + 3 * s, y + 2 * s), (x + 2 * s, y + 6 * s)), [cols[2]] * 3, line=1)

    def drop(x, y, s=1.0, cols=RED):
        c.part(many(ell(x, y + 2 * s, 5 * s), poly((x - 4.4 * s, y), (x, y - 9 * s), (x + 4.4 * s, y))), cols)

    def helmet(x=15, y=17, crest=RED, cols=BRONZE):
        c.part(poly((x - 1, y - 7), (x + 5, y - 11), (x, y - 14), (x - 8, y - 12), (x - 12, y - 4), (x - 11, y + 7), (x - 7, y + 4)), crest)
        c.part(many(ell(x, y, 8, 8.6), poly((x - 5, y), (x + 8, y), (x + 7, y + 11), (x - 2, y + 10))), cols)
        c.part(poly((x + 1, y - 1), (x + 8.4, y - 1), (x + 8.4, y + 2), (x + 5.4, y + 2), (x + 5, y + 10), (x + 3.4, y + 10), (x + 3, y + 2)), [(20, 12, 12)] * 3, line=1)

    def plus(x, y, cols, s=1.0):
        c.part(many(limb((x - 4 * s, y), (x + 4 * s, y), 1.5 * s), limb((x, y - 4 * s), (x, y + 4 * s), 1.5 * s)), cols)

    n = name
    if n == "spear":
        spear((5, 27), (22, 10), 1.2, 9)
    elif n == "sword":
        c.part(poly((9, 19), (12, 23), (25, 10), (27, 4), (21, 6)), SILVER)
        c.part(limb((6.5, 18.5), (13.5, 25.5), 1.6), GOLD)
        c.part(limb((9, 23), (5.5, 26.5), 1.8), LEATHER)
    elif n == "club" or n == "heracles_arm":
        c.part(limb((7, 26), (22, 10), 2.2, 6), WOOD)
        for q in ((16, 11), (24, 15), (22, 6)):
            c.part(ell(*q, 1.6), BONE)
        if n == "heracles_arm":
            plus(25, 25, GOLD)
    elif n == "disc":
        c.part(ell(15, 17, 11, 10), BRONZE)
        c.part(ell(15, 17, 7, 6.2), GOLD)
        c.part(ell(15, 17, 2.4), LEATHER)
        for y in (6, 10):
            c.part(limb((22, y), (28, y - 2), .7), SILVER)
    elif n == "bow":
        pts = [(9, 4), (17, 6), (22, 12), (21, 20), (16, 25), (8, 27)]
        c.part(many(*[limb(a, b, 1.6) for a, b in zip(pts, pts[1:])]), GOLD)
        c.part(limb((9, 4), (8, 27), .6), BONE)
        spear((5, 16), (24, 15), .8, 5)
    elif n == "shield":
        shield()
    elif n == "armor" or n == "hera_blood":
        c.part(poly((6, 6), (12, 5), (16, 9), (20, 5), (26, 6), (25, 15), (23, 25), (16, 28), (9, 25), (7, 15)), BRONZE)
        c.part(many(limb((16, 11), (16, 24), .5), limb((10, 14), (15, 16), .6), limb((22, 14), (17, 16), .6)), [LEATHER[1]] * 3, line=1)
        if n == "hera_blood":
            drop(16, 17, 1.0)
    elif n == "javelin" or n == "quiver" or n == "bundle" or n == "javelins":
        for i, (a, b) in enumerate((((4, 22), (18, 6)), ((8, 26), (22, 10)), ((13, 28), (26, 14)))):
            spear(a, b, .8, 6)
        if n in ("quiver", "bundle"):
            c.part(limb((8, 17), (17, 25), 2), RED)
        if n == "javelins":
            for q in ((20, 24), (24, 27)):
                c.part(limb(q, (q[0] + 4, q[1] - 5), .7), GOLD)
    elif n == "king":
        c.part(poly((4, 24), (3, 9), (10, 15), (16, 5), (22, 15), (29, 9), (28, 24)), GOLD)
        c.part(poly((4, 23), (28, 23), (28, 28), (4, 28)), GOLD)
        for x in (9, 16, 23):
            c.part(ell(x, 25.4, 1.5), RED)
    elif n == "wall" or n == "corpses" or n == "gravedigger":
        if n == "wall":
            for y, xs in ((26, (6, 16, 26)), (18, (11, 21)), (10, (16,))):
                for x in xs:
                    c.part(limb((x - 3.5, y), (x + 3, y), 3), INDIGO if x % 2 else VERDI)
                    c.part(ell(x + 4, y - .6, 2.2), BONE)
        else:
            c.part(many(ell(16, 13, 9, 8.6), poly((10, 17), (22, 17), (21, 26), (11, 26))), BONE)
            c.part(many(ell(12.4, 14, 2.6, 3), ell(19.6, 14, 2.6, 3)), [(26, 18, 22)] * 3, line=.8)
            c.part(poly((16, 17), (14.6, 20.4), (17.4, 20.4)), [(26, 18, 22)] * 3, line=1)
            for x in (13.4, 16, 18.6):
                c.part(limb((x, 22.6), (x, 26), .5), [(60, 48, 44)] * 3, line=1)
            if n == "gravedigger":
                plus(25, 25, GOLD)
    elif n == "stakes":
        for x in (5, 13, 21):
            c.part(limb((x, 27), (x + 5, 11), 2.2, 1.8), WOOD)
            c.part(poly((x + 2.8, 11), (x + 7, 3), (x + 7.4, 12)), BONE)
        c.part(limb((3, 21), (28, 19), 1.4), LEATHER)
    elif n == "oil":
        c.part(ell(16, 25, 13, 4.6), BLACK)
        flame(16, 14, 1.15)
    elif n == "wine" or n == "vampire":
        cup = GOLD if n == "vampire" else BRONZE
        c.part(many(poly((6, 6), (26, 6), (22, 17), (18, 20), (18, 25), (14, 25), (14, 20), (10, 17)), ell(16, 27, 7, 2.2)), cup)
        c.part(ell(16, 7, 8.6, 2.6), RED)
        if n == "vampire":
            drop(25, 22, .8)
    elif n == "rage" or n == "ares_edge" or n == "fury":
        if n == "rage":
            flame(16, 17, 1.35)
        elif n == "ares_edge":
            c.part(poly((16, 2), (21, 10), (19, 22), (13, 22), (11, 10)), SILVER)
            c.part(limb((8, 22), (24, 22), 1.8), RED)
            c.part(limb((16, 23), (16, 29), 1.9), LEATHER)
        else:
            c.part(ell(16, 16, 11), BLACK)
            c.part(many(ell(11.6, 14, 2.6, 3.2), ell(20.4, 14, 2.6, 3.2), ell(16, 22, 4, 3.4)), fire)
    elif n == "aegis" or n == "athena_guard":
        shield(16, 16, 12, GOLD, INDIGO if n == "aegis" else BRONZE)
        if n == "aegis":
            for a in range(0, 360, 45):
                c.part(limb(polar((16, 16), a, 12), polar((16, 16), a, 15), .8), GOLD)
    elif n == "zeus" or n == "zeus_spear":
        if n == "zeus":
            bolt(16, 16, 1.15)
        else:
            spear((4, 28), (20, 12), 1.1, 9)
            bolt(21, 20, .7)
    elif n == "hermes_step":
        c.part(poly((10, 5), (18, 5), (18, 17), (27, 21), (27, 26), (8, 26)), LEATHER)
        for y in (9, 13, 17):
            c.part(limb((10, y + 1), (2.5, y - 4), 1.5, .8), BONE)
    elif n == "asclepius":
        c.part(limb((16, 4), (16, 29), 1.4), WOOD)
        pts = [(16 + math.sin(i * .95) * (6 - i * .25), 26 - i * 1.7) for i in range(13)]
        c.part(many(*[limb(a, b, 1.4) for a, b in zip(pts, pts[1:])]), VERDI)
        c.part(ell(*pts[-1], 2.2), VERDI)
    elif n == "merchant" or n == "bronze":
        for x, y in (((10, 22), (20, 24), (15, 14)) if n == "merchant" else ((16, 16),)):
            r = 6.4 if n == "merchant" else 11
            c.part(ell(x, y, r), BRONZE)
            c.part(ell(x, y, r * .68), GOLD)
            c.part(limb((x, y - r * .3), (x, y + r * .3), r * .09 + .3), [LEATHER[1]] * 3, line=1)
        if n == "merchant":
            plus(25, 8, GOLD)
    elif n == "relief":
        helmet(12, 16)
        c.part(many(limb((22, 9), (28, 14), 1.3), limb((28, 14), (22, 19), 1.3)), GOLD)
        c.part(many(limb((26, 20), (20, 24), 1.3), limb((20, 24), (26, 29), 1.3)), GOLD)
    elif n == "thorns":
        for a in range(0, 360, 45):
            q = polar((16, 16), a, 9)
            c.part(poly(polar(q, a + 90, 2), polar(q, a, 6.6), polar(q, a - 90, 2)), SILVER)
        shield(16, 16, 9.4)
    elif n == "last_stand":
        helmet(15, 14)
        c.part(limb((4, 28), (28, 28), 1.5), RED)
    elif n == "carapace" or n == "tortoise":
        for x, y in ((8, 11), (16, 8), (24, 11)):
            c.part(ell(x, y, 5.6, 4.6), BRONZE)
            c.part(ell(x, y, 2.4, 1.8), RED)
        for x in (8, 16, 24):
            c.part(ell(x, 21, 5.4, 6.6), BRONZE)
            c.part(ell(x, 21, 2.6, 3.4), RED)
        if n == "carapace":
            c.part(poly((22, 22), (30, 26), (22, 30)), GOLD)
    elif n == "critical":
        c.part(poly((2, 16), (9, 9), (16, 7), (23, 9), (30, 16), (23, 23), (16, 25), (9, 23)), BONE)
        c.part(ell(16, 16, 6.4), VERDI)
        c.part(ell(16, 16, 3), BLACK)
        c.dot(14, 14, (255, 255, 255))
    elif n == "fire_javelins":
        spear((4, 28), (18, 14), 1.1, 6)
        flame(22, 11, .85)
    elif n == "favor":
        pts = [(6, 26), (12, 27), (18, 24), (21, 18)]
        c.part(many(*[limb(a, b, 1.4 + i * 1.5, 2.6 + i * 1.5) for i, (a, b) in enumerate(zip(pts, pts[1:]))]), GOLD)
        for x, y, q in ((16, 10, RED), (22, 7, VERDI), (26, 12, GOLD), (20, 13, INDIGO)):
            c.part(ell(x, y, 3.4), q)
    elif n == "masonry":
        c.part(poly((4, 26), (28, 26), (28, 30), (4, 30)), GREY)
        c.part(poly((8, 14), (24, 14), (22, 26), (10, 26)), GREY)
        c.part(poly((5, 10), (27, 10), (26, 14), (6, 14)), GREY)
        flame(16, 5, .55)
    elif n == "echo" or n == "warcry":
        c.part(poly((3, 13), (9, 13), (17, 6), (17, 26), (9, 19), (3, 19)), BRONZE)
        for r in (5, 10) if n == "warcry" else (4, 8, 12):
            arc = [polar((16, 16), a, r + 2) for a in range(-48, 49, 12)]
            c.part(many(*[limb(a, b, .9) for a, b in zip(arc, arc[1:])]), GOLD)
    elif n == "phalanx":
        for x in (6, 13, 20):
            c.part(limb((x, 13), (x + 10, 10), .7), WOOD)
            c.part(poly((x + 9, 8.4), (x + 13, 9.4), (x + 9, 11.6)), SILVER)
        for x in (6, 13, 20):
            c.part(ell(x, 20, 5.4, 7.4), BRONZE)
            c.part(ell(x, 20, 3, 4.6), RED)
    elif n == "assault":
        c.part(poly((4, 25), (12, 16), (4, 7), (12, 7), (20, 16), (12, 25)), RED)
        c.part(poly((14, 25), (22, 16), (14, 7), (21, 7), (29, 16), (21, 25)), GOLD)
    elif n == "line":
        c.part(limb((21, 4), (21, 28), 1.3), GOLD)
        shield(10, 16, 7.4)
        for y in (8, 16, 24):
            c.part(limb((22, y), (28, y), .9), GOLD)
    elif n == "wood":
        for x, y in ((9, 22), (21, 22), (15, 12)):
            c.part(limb((x - 3, y), (x + 5, y - 3), 4.6), WOOD)
            c.part(ell(x - 3, y, 3.8, 4.4), BONE)
            c.part(ell(x - 3, y, 1.8, 2.2), WOOD)
    else:
        c.part(ell(16, 16, 10), BRONZE)
        plus(16, 16, GOLD)
    return c.outline().image()


ICONS = ["spear", "sword", "club", "disc", "bow", "shield", "armor", "javelin", "king", "wall", "stakes", "oil",
         "wine", "rage", "aegis", "zeus", "bundle", "phalanx", "assault", "tortoise", "line", "javelins", "warcry", "bronze", "wood", "corpses",
         "ares_edge", "athena_guard", "hera_blood", "heracles_arm", "hermes_step", "asclepius", "quiver", "merchant", "fury", "gravedigger", "relief", "thorns",
         "last_stand", "zeus_spear", "vampire", "carapace", "critical", "fire_javelins", "favor", "masonry", "echo"]


# ------------------------------------------------------------------ Fonds (bruit périodique)

def pnoise(w, h, cells_x, cells_y, seed):
    r = np.random.default_rng(seed)
    g = r.random((cells_y, cells_x))
    x, y = np.arange(w) * cells_x / w, np.arange(h) * cells_y / h
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
    a, b = g[iy][:, ix], g[iy][:, (ix + 1) % cells_x]
    c, d = g[(iy + 1) % cells_y][:, ix], g[(iy + 1) % cells_y][:, (ix + 1) % cells_x]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(w, h, cx, cy, seed, octaves=4):
    out, amp, total = np.zeros((h, w)), 1.0, 0.0
    for o in range(octaves):
        out += amp * pnoise(w, h, max(1, cx * 2 ** o), max(1, cy * 2 ** o), seed + o)
        total += amp
        amp *= .5
    return out / total


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47


def toned(v, palette, dither=1.0):
    """v 0..1 vers une palette, tramée."""
    h, w = v.shape
    n = len(palette)
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    k = np.clip(np.floor(v * n + d * dither), 0, n - 1).astype(int)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = np.array([hexc(p) for p in palette])[k]
    out[..., 3] = 255
    return out


def ground():
    v = fbm(128, 128, 3, 3, 11, 5) * .65 + pnoise(128, 128, 9, 14, 40) * .35
    a = toned(.5 + (v - .5) * .95, ["#4a3525", "#523b29", "#5a412d", "#624731", "#6a4e36"], .8)
    r = np.random.default_rng(8)
    for _ in range(15):  # cailloux
        x, y, s = r.integers(128), r.integers(128), r.integers(1, 4)
        for i in range(s + 1):
            a[y % 128, (x + i) % 128, :3] = hexc("#8a6a48")
            a[(y + 1) % 128, (x + i) % 128, :3] = hexc("#6f5239")
            a[(y + 2) % 128, (x + i) % 128, :3] = hexc("#33231a")
    for _ in range(4):  # fissures
        x, y = r.integers(128), r.integers(128)
        for i in range(r.integers(8, 20)):
            a[y % 128, x % 128, :3] = hexc("#3a291d")
            x += r.choice([1, 1, 2])
            y += r.choice([-1, 0, 1])
    return Image.fromarray(a)


def facets(w, h, n, seed, stretch=1.0):
    """Blocs de roche : cellules à facettes, périodiques en largeur. Renvoie (clarté, distance à l'arête)."""
    r = np.random.default_rng(seed)
    px, py = r.uniform(0, w, n), r.uniform(-10, h + 10, n)
    nx, ny, lum = r.normal(0, 1, n), r.normal(0, 1, n), r.uniform(-1, 1, n)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    xx = xx + (fbm(w, h, 24, 8, seed + 1, 2) - .5) * 14
    dx = (xx[None] - px[:, None, None] + w / 2) % w - w / 2
    dy = (yy[None] - py[:, None, None]) * stretch
    d = np.hypot(dx, dy)
    o = np.argsort(d, 0)[:2]
    d1, d2 = np.take_along_axis(d, o, 0)
    k = o[0]
    ax, ay = np.take_along_axis(dx, o[:1], 0)[0], np.take_along_axis(dy, o[:1], 0)[0]
    return -(ax * .7 + ay * .6) / 22 + (nx[k] * ax + ny[k] * ay) / 70 + lum[k] * .35, d2 - d1


def cliff():
    w, h = 480, 150
    yy, xx = np.mgrid[0:h, 0:w]
    big, gap = facets(w, h, 46, 5, .55)
    small, gap2 = facets(w, h, 260, 9, .7)
    n = fbm(w, h, 20, 7, 21, 4)
    light = .46 + big * .3 + small * .13 + (n - .5) * .45
    light *= .55 + .55 * (yy / h)
    light -= np.clip((yy - 126) / 24, 0, 1) * .3
    a = toned(np.clip(light, 0, 1), ["#120c0a", "#1f1511", "#2e2018", "#40301f", "#553f2a", "#6f5437", "#8f6f48"], .6)
    a[gap2 < 1.0, :3] = (a[gap2 < 1.0, :3] * .72).astype(np.uint8)
    a[gap < 2.2, :3] = (a[gap < 2.2, :3] * .45).astype(np.uint8)
    r = np.random.default_rng(4)
    for _ in range(16):  # buissons secs accrochés à la roche
        x, y = r.integers(w), int(r.uniform(24, 112))
        for _i in range(34):
            a[int(np.clip(y + r.normal(0, 2), 0, h - 1)), int(x + r.normal(0, 4)) % w, :3] = hexc(r.choice(["#4d4a2a", "#36351f", "#6b6338"]))
    return Image.fromarray(a)


def edge():
    w, h = 480, 80
    yy, xx = np.mgrid[0:h, 0:w]
    lip = 7 + (fbm(w, 1, 12, 1, 51, 4)[0] - .5) * 10
    foot = lip + 20 + (fbm(w, 1, 10, 1, 61, 4)[0] - .5) * 22
    n = fbm(w, h, 12, 4, 71, 4)
    a = toned(.35 + (fbm(w, h, 12, 4, 11, 4) - .5) * .9 + .15, ["#4a3525", "#523b29", "#5a412d", "#624731", "#6a4e36"], .8)
    rockv = .75 - (yy - lip) / 34 + (n - .5) * 1.3 + (n - np.roll(n, 1, 1)) * 6
    rock_ = toned(np.clip(rockv, 0, 1), ["#0e0a09", "#1b1310", "#2b1e17", "#3f2d20", "#5a4229", "#7a5a3a"], .7)
    m = yy > lip
    a[m] = rock_[m]
    crest = (yy >= lip - 1) & (yy < lip + 1)
    a[crest, :3] = hexc("#a37f50")
    wave_ = fbm(w, h, 14, 16, 81, 3) + np.sin(yy * .9 + fbm(w, h, 6, 5, 85, 2) * 16) * .12
    sea = toned(np.clip(.15 + (wave_ - .38) * 1.1 + (yy - 40) / 240, 0, 1), ["#16222a", "#1f2f38", "#2b3d48", "#3c4a55", "#556874"], .7)
    s = yy > foot
    a[s] = sea[s]
    foam = (yy > foot) & (yy < foot + 2.4 + n * 3)
    a[foam, :3] = hexc("#93a3a4")
    glint = s & (wave_ > .74)
    a[glint, :3] = hexc("#c9a878")
    return Image.fromarray(a)


def title(sprites):
    w, h = 960, 540
    yy, xx = np.mgrid[0:h, 0:w]
    sun = (640, 300)
    d = np.hypot((xx - sun[0]) * .8, (yy - sun[1]) * 1.35)
    disc = np.hypot(xx - sun[0], yy - sun[1]) < 46
    sky = .98 - d / 560 + (fbm(w, h, 4, 16, 91, 5) - .5) * .5
    a = toned(np.clip(sky, 0, 1), ["#150d10", "#26131a", "#3f1a1c", "#61261d", "#8a3a20", "#b3582a", "#d58440", "#efb766", "#fbe0a0"], .9)
    a[disc, :3] = hexc("#fff3cf")
    # Mer et reflet
    sea_y = 352
    wave_ = fbm(w, h, 10, 60, 95, 3)
    refl = np.exp(-((xx - sun[0]) / (40 + (yy - sea_y) * .8 + 1e-3)) ** 2)
    sea = toned(np.clip(.18 + (wave_ - .45) * .7 + refl * .75 * (wave_ > .46), 0, 1), ["#131a22", "#1d2832", "#2b3642", "#4f4038", "#9a5c30", "#e8a552"], .6)
    m = yy > sea_y
    a[m] = sea[m]
    n1 = fbm(w, 1, 5, 1, 101, 5)[0]
    n2 = fbm(w, 1, 9, 1, 105, 5)[0]
    grain = fbm(w, h, 24, 14, 111, 4)
    grain_x = grain - np.roll(grain, 2, 1)
    # Deux falaises qui enserrent le défilé
    left = 420 - np.clip(1 - (xx[0] / 400), 0, 1) ** .7 * 420 + n1 * 70 - 20
    left[xx[0] > 400] = 999
    right = 430 - np.clip((xx[0] - 720) / 240, 0, 1) ** .6 * 330 + n2 * 60 - 30
    right[xx[0] < 720] = 999
    for top, cols in ((right, ["#160e10", "#22151a", "#33201f", "#4d2f24"]), (left, ["#0d0809", "#171012", "#241718", "#38231c", "#57351f"])):
        m = yy > top
        v = .42 + grain_x * 5 + (grain - .5) * .8 - (yy - top) / 900
        a[m] = toned(np.clip(v, 0, 1), cols, .7)[m]
        rim = m & (yy < top + 3)
        a[rim, :3] = hexc("#b3672f")
    floor = 432 + n1 * 14
    m = yy > floor
    v = .62 - (yy - floor) / 170 + (grain - .5) * .9
    a[m] = toned(np.clip(v, 0, 1), ["#0d0809", "#1a1011", "#2b1a16", "#44291c", "#6b4022"], .8)[m]
    im = Image.fromarray(a)
    # Marée sombre au loin, puis le mur rouge des trois cents.
    r = np.random.default_rng(12)

    def put(name, x, y, k, dark, flip=False):
        s = sprites[name]
        s = s.resize((int(s.width * k), int(s.height * k)), Image.NEAREST)
        if flip:
            s = s.transpose(Image.FLIP_LEFT_RIGHT)
        q = np.asarray(s).astype(float)
        q[..., :3] = q[..., :3] * (1 - dark) + np.array([70, 34, 26]) * dark * .55
        s = Image.fromarray(q.astype(np.uint8))
        im.paste(s, (int(x), int(y - s.height)), s)
    put("elephant", 770, 470, 1, .5, True)
    for row in range(5):
        for i in range(17):
            put(["levy", "levy", "mask", "archer"][r.integers(4)], 596 + row * -8 + i * 21 + r.uniform(-4, 4), 462 + row * 11, 1, .62 - row * .07, True)
    for row in range(6):
        for i in range(15 - row):
            put("hoplite", 20 + i * 25 + row * 9, 474 + row * 13, 1, .42 - row * .07)
    put("king", 372, 536, 2, 0)
    return im


# ------------------------------------------------------------------ Effets (assets/fx.png) : cases fixes de 48x48

FX = ["shadow", "shield_up", "shield_front", "spear_low", "arrow", "javelin", "stuck_arrow", "stuck_javelin", "star", "stain1", "stain2", "stain3",
      "disc", "chevron", "shield_bit", "pot"]


def fx_sheet():
    im = Image.new("RGBA", (48 * len(FX), 48))
    for i, name in enumerate(FX):
        c = Canvas(48, 48)
        line = True
        if name == "shadow":
            c.part(ell(24, 24, 15, 7), [(16, 9, 8)] * 3, flat=True)
            line = False
        elif name == "shield_up":  # bouclier au-dessus de la tête, vu presque à plat
            # Mêmes couleurs que le bouclier rouge de hoplite_b : liseré de bronze poli, disque carmin, losange.
            c.part(ell(24, 25.4, 12, 7.6), ramp("#5a3818", "#8a5f28", "#ab792d"))
            c.part(ell(24, 23.4, 12, 7.4), SHIELD_RIM)
            c.part(ell(24, 23.4, 9.2, 5.2), SHIELD_RED)
            c.part(poly((24, 19.8), (27, 23.4), (24, 27), (21, 23.4)), SHIELD_RIM, line=.8)
            for x in (15, 16, 17):
                c.dot(x, 19.6 - (x - 15) * .6, (255, 236, 176))
        elif name == "shield_front":
            c.part(ell(24, 24, 8.6, 10), SHIELD_RIM)
            c.part(ell(24.4, 24, 6.2, 7.4), SHIELD_RED)
            c.part(poly((24.4, 19.6), (26.8, 24), (24.4, 28.4), (22, 24)), SHIELD_RIM, line=.8)
            c.dot(18, 18, (255, 236, 176))
            c.dot(19, 17, (255, 236, 176))
        elif name == "spear_low":
            c.part(limb((3, 21), (39, 25.4), .75), WOOD)
            c.part(poly((38, 23.2), (46, 26.4), (38, 27.4)), SILVER)
        elif name in ("arrow", "javelin"):
            n = 11 if name == "arrow" else 19
            c.part(limb((24 - n, 24), (24 + n - 4, 24), .55 if name == "arrow" else .8), WOOD if name == "javelin" else BONE)
            c.part(poly((24 + n - 5, 22.2), (24 + n, 24), (24 + n - 5, 26)), SILVER)
            if name == "arrow":
                c.part(poly((24 - n - 1, 21.6), (24 - n + 4, 23.4), (24 - n + 4, 25), (24 - n - 1, 26.6)), VERDI)
        elif name in ("stuck_arrow", "stuck_javelin"):
            n = 11 if name == "stuck_arrow" else 20
            q = polar((24, 40), -62 if name == "stuck_arrow" else -112, n)
            for y in range(int(q[1]), 41):     # fût d'épaisseur constante : pas d'effet de corde
                x = round(24 + (q[0] - 24) * (40 - y) / (40 - q[1]))
                c.dot(x, y, hexc("#d9cfa8" if name == "stuck_arrow" else "#a9703c"))
                if name == "stuck_javelin":
                    c.dot(x + 1, y, hexc("#6e4522"))
            if name == "stuck_arrow":
                c.part(limb(q, polar(q, -62, 2.6), 1.3), VERDI)
        elif name == "star":
            for a in (0, 120, 240):
                p = (24 + math.cos(math.radians(a)) * 9, 24 + math.sin(math.radians(a)) * 3.4)
                c.part(poly((p[0], p[1] - 3.6), (p[0] + 1.3, p[1] - 1), (p[0] + 3.6, p[1]), (p[0] + 1.3, p[1] + 1), (p[0], p[1] + 3.6), (p[0] - 1.3, p[1] + 1), (p[0] - 3.6, p[1]), (p[0] - 1.3, p[1] - 1)), GOLD)
        elif name.startswith("stain"):
            r = np.random.default_rng(int(name[-1]) + 20)
            f = [ell(24, 24, r.uniform(6, 9), r.uniform(3, 4.5))]
            for _ in range(9):
                a, d_ = r.uniform(0, math.tau), r.uniform(5, 15)
                f.append(ell(24 + math.cos(a) * d_, 24 + math.sin(a) * d_ * .5, r.uniform(1, 3.4), r.uniform(.7, 1.8)))
            c.part(many(*f), [hexc("#2a090b"), hexc("#3a0d0d"), hexc("#3a0d0d")], flat=True)
            line = False
        elif name == "disc":
            c.part(ell(24, 24, 7.5, 4.6), BRONZE)
            c.part(ell(24, 24, 4.4, 2.4), GOLD)
        elif name == "chevron":
            c.part(poly((17, 19), (24, 23.5), (31, 19), (31, 23), (24, 29), (17, 23)), GOLD)
        elif name == "shield_bit":
            c.part(poly((20, 22), (25, 19), (29, 23), (26, 28), (21, 27)), BRONZE)
        elif name == "pot":
            c.part(ell(24, 25, 4, 4), VERDI)
            c.part(poly((21, 22), (22, 17), (25, 13), (27, 18), (27, 22)), FIRE)
        if line:
            c.outline()
        im.paste(c.image(), (i * 48, 0))
    return im


# ------------------------------------------------------------------ Assemblage

CHARS = {"hoplite": hoplite, "king": lambda k, f: hoplite(k, f, True), "levy": levy, "archer": archer, "hound": hound, "mask": mask,
         "alchemist": alchemist, "brute": brute, "minotaur": minotaur, "elephant": elephant, "cyclops": cyclops, "godking": godking}


def main():
    OUT.mkdir(exist_ok=True)
    fx_sheet().save(OUT / "fx.png")
    if "--fx-only" in sys.argv:
        return
    old = OUT / "manifest.json"
    if old.exists() and json.loads(old.read_text()).get("source") != "placeholder" and "--force" not in sys.argv:
        sys.exit("manifest.json décrit de vrais sprites : ajouter --force pour les écraser.")
    man = {"display_scale": 2, "source": "placeholder", "characters": {}, "props": {}}
    idle = {}
    for name, fn in CHARS.items():
        first, anchor = fn("idle", 0)
        w, h = first.w, first.h
        sheet = Image.new("RGBA", (w * max(WALK, ATTACK), h * 3))
        for row, (anim, n) in enumerate((("idle", 1), ("walk", WALK), ("attack", ATTACK))):
            for f in range(n):
                sheet.paste(fn(anim, f)[0].image(), (f * w, row * h))
        sheet.save(OUT / f"{name}.png")
        idle[name] = first.image()
        slow = name in ("brute", "minotaur", "elephant", "cyclops", "godking")
        man["characters"][name] = {
            "file": f"{name}.png", "frame_width": w, "frame_height": h, "anchor": list(anchor),
            "animations": {"idle": {"row": 0, "frames": 1, "fps": 1},
                           "walk": {"row": 1, "frames": WALK, "fps": 14 if name == "hound" else (8 if slow else 11)},
                           "attack": {"row": 2, "frames": ATTACK, "fps": 14, "hit_frame": HIT}}}
    for name, fn in (("wall", wall), ("stakes", stakes), ("oil", oil), ("rock", rock)):
        c, anchor = fn()
        c.image().save(OUT / f"{name}.png")
        man["props"][name] = {"file": f"{name}.png", "width": c.w, "height": c.h, "anchor": list(anchor)}
    cols = 8
    sheet = Image.new("RGBA", (32 * cols, 32 * math.ceil(len(ICONS) / cols)))
    for i, name in enumerate(ICONS):
        sheet.paste(icon(name), (i % cols * 32, i // cols * 32))
    sheet.save(OUT / "icons.png")
    man["icons"] = {"file": "icons.png", "size": 32, "columns": cols, "names": ICONS}
    man["backgrounds"] = {"cliff": "cliff.png", "ground": "ground.png", "edge": "edge.png", "title": "title.png"}
    ground().save(OUT / "ground.png")
    cliff().save(OUT / "cliff.png")
    edge().save(OUT / "edge.png")
    title(idle).save(OUT / "title.png")
    app = Image.new("RGBA", (256, 256), (*hexc("#1d1310"), 255))
    k = idle["king"].crop(idle["king"].getbbox())
    k = k.crop((0, 0, k.width, min(k.height, 40))).resize((k.width * 5, min(k.height, 40) * 5), Image.NEAREST)
    app.paste(k, ((256 - k.width) // 2, 256 - k.height), k)
    app.save(OUT / "icon.png")
    (OUT / "manifest.json").write_text(json.dumps(man, indent=1, ensure_ascii=False) + "\n")


main()
