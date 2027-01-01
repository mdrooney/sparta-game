#!/usr/bin/env python3
"""Maquettes d'interface : compose les images de art/ui/out/ sur une vraie capture du jeu. Guide visuel, pas un écran du jeu.

  tools/mockup_ui.py <dossier>   -> art/mockups/*.png

Le dossier contient bataille_nu.png et vague_forte_nu.png : captures de tools/capture.gd prises avec `main.hud` masqué."""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
UI = json.loads((ROOT / "art/ui/out/ui.json").read_text())
ICONS = json.loads((ROOT / "art/pixellab/out/manifest.json").read_text())["icons"]
SHEET = Image.open(ROOT / "art/pixellab/out/icons.png").convert("RGBA")
CREAM, DIM, GOLD, DARK, GOOD = "#f3e9d2", "#bfb193", "#e6c27a", "#17110d", "#b7d08a"
TONE = {"common": "#c9b48f", "rare": "#a5dcf0", "epic": "#d9bdf7", "divine": "#fff3b8"}


class Screen:
    def __init__(self, back):
        self.im = back.convert("RGBA")

    def img(self, name, x, y, k=2, crop=None, tint=None):
        im = name if isinstance(name, Image.Image) else Image.open(ROOT / "art" / "ui/out" / (name + ".png")).convert("RGBA")
        im = im.crop(crop) if crop else im
        im = im.resize((im.width * k, im.height * k), 0)
        if tint:
            a = np.asarray(im).astype(float)
            a[..., :3] *= tint
            im = Image.fromarray(a.astype(np.uint8))
        self.im.alpha_composite(im, (round(x), round(y)))

    def icon(self, n, x, y, k=2, tint=None):
        i = ICONS["names"].index(n)
        self.img(SHEET.crop((i % 8 * 32, i // 8 * 32, i % 8 * 32 + 32, i // 8 * 32 + 32)), x, y, k, None, tint)

    def nine(self, name, x, y, w, h):
        """9-slice à centre et bords répétés, exactement ce que fait StyleBoxTexture en mode « tile »."""
        src = Image.open(ROOT / "art/ui/out" / (name + ".png")).convert("RGBA")
        l, t, r, b = UI[name]["margins"]
        w, h = w // 2, h // 2
        out = Image.new("RGBA", (w, h))
        sx, sy = [(0, l), (l, src.width - r), (src.width - r, src.width)], [(0, t), (t, src.height - b), (src.height - b, src.height)]
        dx, dy = [(0, l), (l, w - r), (w - r, w)], [(0, t), (t, h - b), (h - b, h)]
        for (a0, a1), (p0, p1) in zip(sx, dx):
            for (b0, b1), (q0, q1) in zip(sy, dy):
                piece = src.crop((a0, b0, a1, b1))
                if not piece.width or not piece.height:
                    continue
                cell = Image.new("RGBA", (max(p1 - p0, 1), max(q1 - q0, 1)))
                for yy in range(0, cell.height, piece.height):
                    for xx in range(0, cell.width, piece.width):
                        cell.paste(piece, (xx, yy))
                out.paste(cell, (p0, q0))
        self.img(out, x, y)

    def text(self, s, x, y, size, color=CREAM, align="l", font="Black", stroke=0):
        f = ImageFont.truetype(str(ROOT / f"assets/fonts/Inter-{font}.otf"), size)
        ImageDraw.Draw(self.im).text((x, y), s, color, f, anchor=align + "s", stroke_width=stroke, stroke_fill="#0e0a08")
        return f.getlength(s)

    def wrap(self, s, cx, y, w, size, lead):
        f = ImageFont.truetype(str(ROOT / "assets/fonts/Inter-Bold.otf"), size)
        line = ""
        for word in s.split(" ") + [None]:
            if word is None or f.getlength(line + " " + word) > w:
                self.text(line, cx, y, size, CREAM, "m", "Bold")
                line, y = word or "", y + lead
            else:
                line = (line + " " + word).strip()

    def bar(self, frame, fill, x, y, w, share):
        h = UI[frame]["height"]
        self.nine(frame, x, y, w, h * 2)
        l, t, r, b = UI[frame]["inner"]
        full = w // 2 - l - r
        n = round(full * share)
        f = Image.open(ROOT / "art/ui/out" / (fill + ".png")).convert("RGBA")
        for xx in range(0, n, f.width):
            self.img(f, x + (l + xx) * 2, y + t * 2, 2, (0, 0, min(f.width, n - xx), h - t - b))
        if 0 < share < 1:
            self.img("bar_tip", x + (l + n) * 2 - 2, y + t * 2, 2, (0, 0, 2, h - t - b))

    def key(self, s, x, y):
        self.nine("keycap", x, y, 36 if len(s) < 2 else 18 * len(s) + 22, 36)
        self.text(s, x + (36 if len(s) < 2 else 18 * len(s) + 22) / 2, y + 24, 20, DARK, "m")

    def power(self, icon, key, x, y, share):
        self.img("power_ready" if share >= 1 else "power_slot", x, y)
        self.icon(icon, x + 14, y + 14, 2, None if share >= 1 else .55)
        if share < 1:
            n = UI["power_slot"]["width"]
            yy, xx = np.mgrid[0:n, 0:n]
            angle = (np.arctan2(xx - 22.5, 22.5 - yy) / (2 * np.pi)) % 1
            for name, keep in (("power_cooldown", angle > share), ("power_ring", angle <= share)):
                a = np.asarray(Image.open(ROOT / "art/ui/out" / (name + ".png")).convert("RGBA")).copy()
                a[~keep] = 0
                self.img(Image.fromarray(a), x, y)
        self.key(key, x - 4, y - 6)

    def card(self, rarity, god, icon, name, text, foot, key, x, y, focus=False):
        m = UI["card_" + rarity]
        ox, oy = x - m["card"][0] * 2, y - m["card"][1] * 2
        if focus:
            self.nine("card_focus", x - 12, y - 12, m["card"][2] * 2 + 24, m["card"][3] * 2 + 24)
        self.img("card_" + rarity, ox, oy)
        at = lambda k: [v * 2 + o for v, o in zip(m[k], (ox, oy, 0, 0))]
        self.icon(icon, *at("icon")[:2], 4)
        r = at("title")
        cx = r[0] + r[2] / 2
        self.text(name, cx, r[1] + 32, 32, CREAM, "m")
        r = at("text")
        self.wrap(text, cx, r[1] + 26, r[2], 24, 31)
        r = at("foot")
        self.img(f"medal_{god}_small", *at("god")[:2])
        self.text(foot, cx, r[1] + 26, 20, DIM, "m", "Bold")
        r = at("rarity")
        self.text({"common": "COMMUNE", "rare": "RARE", "epic": "ÉPIQUE", "divine": "DIVINE"}[rarity], cx, r[1] + 23, 20, TONE[rarity], "m")
        self.key(key, *at("key")[:2])


def boons(cap):
    a = np.asarray(Image.open(cap / "bataille_nu.png").convert("RGB")).astype(float) * .2 + np.array([10, 7, 5])
    s = Screen(Image.fromarray(a.astype(np.uint8)))
    s.nine("title_band", 960 - 436, 26, 872, 88)
    s.text("UNE FAVEUR DES DIEUX", 960, 87, 46, CREAM, "m")
    s.text("Vague 6 repoussée. 300 debout, aucune perte. Hermès offre une quatrième carte.", 960, 152, 24, DIM, "m", "Bold")
    s.card("common", "ares", "assault_damage", "Ruée d'Arès", "En assaut, la troupe inflige +15\u00a0% de dégâts.", "Arès 2 → 3 : serment !", "1", 60, 216)
    s.card("rare", "athena", "shield_regen", "Atelier d'Athéna", "Les boucliers regagnent 2\u00a0% par seconde en combat.", "Athéna 4 → 5", "2", 520, 216, True)
    s.card("epic", "zeus", "static", "Égide d'orage", "Un coup bloqué a 24\u00a0% de chances de foudroyer l'attaquant.", "Zeus 1 → 3 : serment !", "3", 980, 216)
    s.card("divine", "hermes", "tyche", "Roue de Tyché", "Chance +40\u00a0%. La prochaine faveur est au moins Rare.", "Hermès 6 → 9", "4", 1440, 216)
    s.nine("button_hover", 540, 742, 400, 68)
    s.icon("reroll", 562, 744, 2)
    s.text("Relancer : 25 bronze", 640, 785, 24)
    s.nine("button_normal", 980, 742, 400, 68)
    s.icon("banish", 1002, 744, 2)
    s.text("Bannir : reste 2", 1080, 785, 24)
    s.nine("panel", 150, 834, 1620, 214)
    s.text("SERMENTS", 960, 872, 24, GOLD, "m")
    for k, (god, name, n) in enumerate((("ares", "Arès", 2), ("athena", "Athéna", 4), ("zeus", "Zeus", 1), ("hephaestus", "Héphaïstos", 0), ("hades", "Hadès", 0), ("hermes", "Hermès", 6))):
        x = 190 + k * 262
        s.img(f"medal_{god}" + ("" if n >= 3 else "_off"), x, 886)
        s.text(name, x + 138, 924, 20, CREAM if n else DIM)
        s.text("%d / %d" % (n, 3 if n < 3 else 6 if n < 6 else 10), x + 138, 956, 22, GOLD if n else DIM)
        s.text("Actif" if n >= 3 else "À venir", x + 138, 986, 18, GOOD if n >= 3 else DIM, "l", "Bold")
    return s.im


def battle(cap):
    s = Screen(Image.open(cap / "vague_forte_nu.png"))
    s.nine("panel_hud", 24, 4, 400, 86)
    s.text("VAGUE 9", 50, 46, 32)
    s.text("176", 398, 46, 30, CREAM, "r")
    s.bar("bar_fury", "fill_wave", 48, 54, 352, .68)
    s.nine("panel_hud", 696, 0, 528, 98)
    s.text("DEBOUT", 726, 50, 20, DIM, "l", "Bold")
    s.text("298", 936, 81, 84, CREAM, "m")
    s.text("/ 300", 1042, 80, 36, DIM)
    s.nine("panel_hud", 1496, 4, 400, 86)
    for x, i, v, n in ((1520, "bronze", "1 340", "Bronze"), (1672, "corpses", "119", "Corps"), (1786, "wood", "10", "Bois")):
        s.icon(i, x, 12, 1)
        s.text(v, x + 36, 39, 26)
        s.text(n, x, 70, 18, DIM, "l", "Bold")
    s.nine("panel_light", 1416, 100, 480, 98)
    s.icon("club", 1430, 116, 2)
    for t, y, z, c, f in (("Exploit réussi", 129, 18, GOLD, "Bold"), ("Force d'Héraclès", 156, 24, CREAM, "Black"), ("Débloqué : Massue d'Héraclès", 183, 19, DIM, "Bold")):
        s.text(t, 1512, y, z, c, "l", f)
    s.nine("panel_hud", 24, 964, 472, 112)
    s.text("Adraste, roi", 50, 996, 21, CREAM, "l", "Bold")
    s.text("217 / 240", 470, 996, 21, CREAM, "r")
    s.bar("bar_life", "fill_life", 42, 1002, 436, .9)
    s.text("Fureur", 50, 1061, 19, DIM, "l", "Bold")
    s.bar("bar_fury", "fill_fury", 130, 1040, 348, .55)
    orders = (("phalanx", "Phalange", "1", ""), ("assault", "Assaut", "2", ""), ("tortoise", "Tortue", "3", ""), ("line", "Ligne ici", "E", ""), ("javelins", "Javelots", "R", "0 volée"), ("wall", "Mur", "F", "Prêt"), ("warcry", "Alala !", "A", "55 %"))
    for i, (icon, name, key, note) in enumerate(orders):
        x = 510 + i * 120 + (16 if i > 2 else 0)
        on = icon == "tortoise"
        wait = icon in ("javelins", "warcry")
        s.nine("order_active" if on else "order_wait" if wait else "order_normal", x, 964, 116, 112)
        if icon == "warcry":
            h = round(48 * .55)
            fill = Image.open(ROOT / "art/ui/out/order_fill.png").convert("RGBA")
            tile = Image.new("RGBA", (50, 48))
            for yy in range(0, 48, 16):
                for xx in range(0, 50, 16):
                    tile.paste(fill, (xx, yy))
            s.img(tile.crop((0, 48 - h, 50, 48)), x + 8, 964 + 8 + (48 - h) * 2)
        s.icon(icon, x + 26, 966 if note else 974, 2, .6 if wait else None)
        s.text(name, x + 58, 1040 if note else 1052, 18, DIM if wait else CREAM, "m", "Black", 3)
        if note:
            s.text(note, x + 58, 1060, 17, DIM if wait else GOLD, "m", "Bold", 3)
        if on:
            s.img("order_pointer", x + 58 - 18, 958)
        s.key(key, x + 4, 968)
    s.power("whirlwind", "C", 1378, 974, 1)
    s.power("banner", "V", 1484, 974, .62)
    s.nine("panel_hud", 1592, 964, 304, 112)
    for k, (god, n) in enumerate((("athena", 4), ("hermes", 6), ("ares", 2))):
        s.img(f"medal_{god}_small", 1612 + k * 90, 978, 2)
        s.text(str(n), 1678 + k * 90, 1018, 22, GOLD, "l", "Black", 3)
    s.text("11 faveurs", 1618, 1062, 18, DIM, "l", "Bold")
    s.img("laurel_small", 728, 246)
    s.img("rank_2", 730, 790)
    return s.im


def podium(cap):
    a = np.asarray(Image.open(cap / "bataille_nu.png").convert("RGB")).astype(float) * .2 + np.array([10, 7, 5])
    s = Screen(Image.fromarray(a.astype(np.uint8)))
    s.nine("title_band", 560, 120, 800, 88)
    s.text("LES MEILLEURS DE LA VAGUE", 960, 180, 40, CREAM, "m")
    chars = json.loads((ROOT / "art/pixellab/out/manifest.json").read_text())["characters"]
    for k, x, who, name, n, rank in ((2, 480, "hoplite_b", "Lysandre le Roux", "14 tués", 1), (1, 796, "hoplite_c", "Pédarète", "23 tués", 3), (3, 1128, "king", "Adraste, roi", "11 tués", 2)):
        m = UI[f"podium_{k}"]
        y = 860 - m["height"] * 2
        s.img(f"podium_{k}", x, y)
        c = chars[who]
        fr = Image.open(ROOT / "art/pixellab/out" / c["file"]).convert("RGBA").crop((0, 0, c["frame_width"], c["frame_height"]))
        px, py = x + m["stand"][0] * 2, y + m["stand"][1] * 2
        s.img(fr, px - c["anchor"][0] * 4, py - c["anchor"][1] * 4, 4)
        if k == 1:
            s.icon("laurel", px - 36, py - 214, 2)
        t = [v * 2 + o for v, o in zip(m["text"], (x, y, 0, 0))]
        s.text(name, t[0] + t[2] / 2, t[1] + 28, 24, CREAM, "m")
        s.text(n, t[0] + t[2] / 2, t[1] + 55, 20, GOLD, "m", "Bold")
        s.img(f"rank_{rank}", x + 30, y + 36)
    return s.im


if __name__ == "__main__":
    out = ROOT / "art/mockups"
    out.mkdir(parents=True, exist_ok=True)
    for name, make in (("faveurs", boons), ("bataille", battle), ("podium", podium)):
        make(Path(sys.argv[1])).convert("RGB").save(out / (name + ".png"))
