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
from PIL import Image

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
    "hoplite": hoplite, "king": king, "cyclops": cyclops,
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
CHARS = {
    # nom : (point au sol dans l'image de départ, animations)
    "hoplite": ((29, 45), HOP),
    "hoplite_b": ((29, 45), {**HOP, "attack": ("attack", (0, 0), [1, 2, 5, 5, 6, 7], 14, 2)}),
    "hoplite_c": ((29, 45), HOP),
    "hoplite_d": ((29, 45), HOP),
    "king": ((32, 53), {"walk": ("walk", (0, 0), range(0, 8), 11), "attack": ("attack2", W2, [1, 2, 3, 5, 6, 7], 14, 3),
                        "death": ("death2", W2, [1, 3, 4, 5, 6, 8], 10)}),
    "levy": ((31, 44), {**HOP, "attack": ("attack", (0, 0), [2, 3, 4, 5, 6, 7], 14, 2)}),
    "archer": ((29, 44), {**HOP, "walk": ("walk", (0, 0), range(2, 8), 10), "attack": ("attack", (0, 0), [1, 2, 4, 6, 7, 8], 12, 4),
                          "death": ("death", (0, 0), [3, 4, 5, 6, 8], 10)}),
    "hound": ((37, 42), {"walk": ("walk", (0, 0), range(0, 6), 15), "attack": ("attack", (0, 0), [1, 2, 3, 4, 5, 6, 7], 16, 2),
                         "death": ("death", (0, 0), [2, 3, 4, 5, 8], 11)}),
    "mask": ((30, 48), {"walk": ("walk", (0, 0), range(1, 8), 11), "attack": ("attack2", (8, 12), [1, 3, 4, 5, 6, 7], 14, 2),
                        "death": ("death2", (8, 12), [3, 4, 5, 6, 7, 8], 11)}),
    "alchemist": ((28, 44), {"walk": ("walk", (0, 0), range(2, 8), 9), "attack": ("attack2", (2, 8), [1, 2, 3, 4, 6, 7, 8], 12, 5),
                             "death": ("death", (0, 0), [1, 3, 4, 5, 6, 8], 11)}),
    "brute": ((45, 75), {**BIG, "death": ("death", (0, 0), [2, 3, 4, 5, 6, 8], 9)}),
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


def frame(name, anim, seq, i, pal):
    raw = np.asarray(Image.open(RAW / f"{name}_{seq}_{i:02d}.png").convert("RGBA"))
    out = snap(Image.fromarray(raw), pal)
    parts = pieces(out[..., 3] > 0)
    for k, part in enumerate(parts[1:], 1):
        drop = len(part) < 5 or red_part(raw, part)                       # poussières, sang
        drop |= name == "archer" and anim == "attack"                     # flèche en vol : le jeu dessine la sienne
        drop |= name == "alchemist" and anim == "attack" and i >= 7       # pot lancé : idem
        drop |= name in ("hoplite_b", "hoplite_d") and anim == "death"    # lance qui flotte puis disparaît
        if drop:
            for y, x in part:
                out[y, x] = 0
    return Image.fromarray(out)


def sheet(name, anchor, anims):
    start = Image.open(RAW / (f"{name}_raw.png" if name.startswith("hoplite_") else f"{name}_start.png")).convert("RGBA")
    a = np.asarray(start)
    pal = np.unique(a[a[..., 3] >= 128][:, :3], axis=0).astype(int)
    rows = {"idle": ([(Image.fromarray(snap(start, pal)), (0, 0))], 1, None)}
    for anim, d in anims.items():
        if isinstance(d[0], tuple):
            ims, fps, hit = [(frame(name, anim, seq, i, pal), (0, 0)) for seq, ids in d[:-1] for i in ids], d[-1], None
        else:
            ims, fps, hit = [(frame(name, anim, d[0], i, pal), d[1]) for i in d[2]], d[3], d[4] if len(d) > 4 else None
        rows[anim] = (ims, fps, hit)
    box = [999, 999, -999, -999]
    for ims, _, _ in rows.values():
        for im, (dx, dy) in ims:
            b = im.getbbox()
            box = [min(box[0], b[0] - dx), min(box[1], b[1] - dy), max(box[2], b[2] - dx), max(box[3], b[3] - dy)]
    if name.startswith("hoplite"):
        assert box[0] >= FAMILY[0] and box[1] >= FAMILY[1] and box[2] <= FAMILY[2] and box[3] <= FAMILY[3], box
        box = FAMILY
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
    a = grade(Image.open(RAW / "cliff_raw.png"), EARTH, .04, .66)
    Image.fromarray(loop_x(a, 480)[2:152]).save(OUT / "cliff.png")
    im = Image.open(RAW / "edge_raw.png").convert("RGB")
    r = np.asarray(im).astype(int)
    warm = (r[..., 0] > r[..., 2] + 12)[..., None]
    a = np.where(warm, grade(im, EARTH, .04, .72), grade(im, SEA, .02, .85))
    Image.fromarray(loop_x(a.astype(np.uint8), 480)).save(OUT / "edge.png")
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


def props():
    res = {}
    for name, raw, anchor in (("wall", "wall_a", .55), ("stakes", "stakes_d", .55), ("oil", "oil_a", .5), ("rock", "rock_a", .5)):
        im = enemy(raw, (200, 200))
        im = im.crop(im.getbbox())
        if name == "oil":                       # goutte isolée retirée
            a = np.asarray(im).copy()
            for part in pieces(a[..., 3] > 0)[1:]:
                for y, x in part:
                    a[y, x] = 0
            im = Image.fromarray(a)
            im = im.crop(im.getbbox())
        im.save(OUT / (name + ".png"))
        res[name] = {"file": name + ".png", "width": im.width, "height": im.height, "anchor": [im.width // 2, round(im.height * anchor)]}
    return res


ICONS = ("spear sword club disc bow shield armor javelin king wall stakes oil wine rage aegis zeus bundle phalanx assault tortoise line "
         "javelins warcry bronze wood corpses ares_edge athena_guard hera_blood heracles_arm hermes_step asclepius quiver merchant fury "
         "gravedigger relief thorns last_stand zeus_spear vampire carapace critical fire_javelins favor masonry echo").split()


def icons():
    out = Image.new("RGBA", (8 * 32, -(-len(ICONS) // 8) * 32), (0, 0, 0, 0))
    for k, n in enumerate(ICONS):
        out.paste(Image.open(RAW / "icons" / (n + ".png")), (k % 8 * 32, k // 8 * 32))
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
