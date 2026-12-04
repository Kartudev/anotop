#!/usr/bin/env python3
"""Genera TODO el arte pixel del juego en game/assets/ (determinista).

Uso (desde la raíz del repo):  python tools/art/generate.py

- Fuente bitmap propia (font.py, CC0) -> assets/fonts/
- Retratos de personajes y enemigos 48x48 -> assets/sprites/
- Fondos de nivel 320x180 (se escalan x2 en el viewport de 640x360) -> assets/backgrounds/
- Iconos 9x9 (intenciones, estados, UI) -> assets/icons/
- Logo del título -> assets/ui/
- Arte del modo survivors (campo, armas, papeletas, fases): ver survivors.py
- Armas nuevas y fusiones: ver weapons.py
- Trenes (locomotora, vagones, vías, explosión): ver trenes.py
- Icono del proyecto (favicon) y og.png para compartir el enlace: ver web.py

Todo es ficticio: arquetipos caricaturescos, ningún retrato de personas reales.
Requiere Pillow.
"""
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import font  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ASSETS = os.path.join(ROOT, "game", "assets")


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    """f<1 oscurece, f>1 aclara."""
    r, g_, b, a = c
    if f < 1:
        return (int(r * f), int(g_ * f), int(b * f), a)
    k = f - 1
    return (int(r + (255 - r) * k), int(g_ + (255 - g_) * k), int(b + (255 - b) * k), a)


OUTLINE = hexc("1a1420")
SKIN = {
    "light": hexc("f2c9a0"),
    "tan": hexc("d9a066"),
    "pale": hexc("f7dcc4"),
    "olive": hexc("c68e5c"),
}


class Canvas:
    def __init__(self, w, h, bg=(0, 0, 0, 0)):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), bg)
        self.p = self.img.load()

    def px(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[x, y] = c

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.p[x, y]
        return (0, 0, 0, 0)

    def blend(self, x, y, c, a):
        if 0 <= x < self.w and 0 <= y < self.h:
            r, g_, b, al = self.p[x, y]
            self.p[x, y] = (
                int(r + (c[0] - r) * a), int(g_ + (c[1] - g_) * a), int(b + (c[2] - b) * a), max(al, 255 if a > 0 else al)
            )

    def rect(self, x0, y0, x1, y1, c):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.px(x, y, c)

    def frame(self, x0, y0, x1, y1, c):
        for x in range(x0, x1 + 1):
            self.px(x, y0, c)
            self.px(x, y1, c)
        for y in range(y0, y1 + 1):
            self.px(x0, y, c)
            self.px(x1, y, c)

    def ellipse(self, cx, cy, rx, ry, c, only_if=None):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x - cx + 0.5) / (rx + 0.01)) ** 2 + ((y - cy + 0.5) / (ry + 0.01)) ** 2 <= 1.0:
                    if only_if is None or only_if(x, y):
                        self.px(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def dither(self, x0, y0, x1, y1, c1, c2, level=0.5):
        """Mezcla ordenada (Bayer 2x2) entre c1 y c2."""
        bayer = [[0.0, 0.5], [0.75, 0.25]]
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.px(x, y, c2 if bayer[y % 2][x % 2] < level else c1)

    def vgrad(self, x0, y0, x1, y1, colors):
        """Degradado vertical por bandas con dithering entre ellas."""
        n = len(colors) - 1
        hgt = y1 - y0 + 1
        for y in range(y0, y1 + 1):
            t = (y - y0) / max(1, hgt - 1) * n
            i = min(int(t), n - 1)
            f = t - i
            for x in range(x0, x1 + 1):
                b = [[0.1, 0.6], [0.85, 0.35]][y % 2][x % 2]
                self.px(x, y, colors[i + 1] if f > b else colors[i])

    def outline(self, c=OUTLINE):
        src = self.img.copy().load()
        for y in range(self.h):
            for x in range(self.w):
                if src[x, y][3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < self.w and 0 <= ny < self.h and src[nx, ny][3] > 0 and src[nx, ny] != c:
                            self.p[x, y] = c
                            break

    def text(self, x, y, s, c, scale=1):
        cx = x
        for ch in s:
            rows = font.glyph_full(ch if (ch in font.G or ch in font.EXTRA) else "?")
            for ry, row in enumerate(rows):
                for rx, v in enumerate(row):
                    if v == "#":
                        self.rect(cx + rx * scale, y + ry * scale, cx + rx * scale + scale - 1, y + ry * scale + scale - 1, c)
            cx += (len(rows[0]) + 1) * scale
        return cx

    def text_width(self, s, scale=1):
        return sum((len(font.glyph_full(ch if (ch in font.G or ch in font.EXTRA) else "?")[0]) + 1) * scale for ch in s) - scale

    def save(self, path, scale=1):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        img = self.img
        if scale != 1:
            img = img.resize((self.w * scale, self.h * scale), Image.NEAREST)
        img.save(path)


# ---------------------------------------------------------------------------
# Retratos (bustos 48x48)
# ---------------------------------------------------------------------------

def portrait(spec):
    c = Canvas(48, 48)
    skin = SKIN[spec.get("skin", "light")]
    skin_d = shade(skin, 0.8)
    hair = hexc(spec.get("hair_color", "3a2a20"))
    hair_d = shade(hair, 0.7)
    suit = hexc(spec.get("suit", "283048"))
    suit_d = shade(suit, 0.75)
    shirt = hexc(spec.get("shirt", "f0f0e8"))
    style = spec.get("hair", "slick")
    fem = spec.get("fem", False)
    head_cx, head_cy = 24, 20
    hrx, hry = (9, 11) if fem else (10, 12)
    face = spec.get("face")
    if face == "long":  # cara alargada y frente alta
        hrx, hry = 9, 13
    elif face == "round":
        hrx, hry = 10, 11

    # Pelo largo/volumen detrás de la cabeza
    if style in ("long", "messy_bun"):
        c.ellipse(24, 22, 13, 15, hair)
        c.rect(11, 22, 37, 36, hair)
        for x in range(12, 37, 3):
            c.px(x, 36, hair_d)
    if style == "messy_bun":
        c.ellipse(24, 6, 6, 5, hair)
        c.px(21, 4, hair_d)
        c.px(26, 3, hair_d)
        c.px(30, 6, hair)
        c.px(18, 7, hair)
    if style == "receding":  # cerco canoso pegado al cráneo (asoma tras la cabeza)
        c.ellipse(24, 20, hrx + 2, hry + 1, hair, only_if=lambda x, y: 14 <= y <= 25)
    if style == "bob_side":  # media melena lisa hasta los hombros
        c.ellipse(24, 20, 13, 13, hair)
        c.rect(11, 20, 37, 33, hair)
        for x in range(12, 37):
            c.px(x, 34, hair if x % 3 else (0, 0, 0, 0))
        for y in range(22, 34, 2):
            c.px(12, y, hair_d)
            c.px(36, y, hair_d)
    if style == "hood":
        hood = hexc(spec.get("hood", "2c3a2c"))
        c.ellipse(24, 20, 15, 17, hood)
        c.rect(9, 24, 39, 40, hood)

    # Cuerpo / hombros
    body_top = 35
    for y in range(body_top, 48):
        half = 13 + (y - body_top) * 0.9
        if spec.get("belly"):
            half += 3
        for x in range(int(24 - half), int(24 + half) + 1):
            c.px(x, y, suit)
    # sombra lado derecho
    for y in range(body_top, 48):
        half = 13 + (y - body_top) * 0.9 + (3 if spec.get("belly") else 0)
        for x in range(int(24 + half) - 3, int(24 + half) + 1):
            c.px(x, y, suit_d)
    if spec.get("tee"):  # camiseta de cuello redondo bajo chaqueta abierta
        tee = hexc(spec["tee"])
        for y in range(body_top, 48):
            w = 6 + (y - body_top) // 3
            c.rect(24 - w, y, 24 + w, y, tee)
        c.rect(20, body_top, 28, body_top, shade(tee, 0.7))
        c.line(17, body_top + 1, 15, 47, suit_d)
        c.line(31, body_top + 1, 33, 47, suit_d)
        if spec.get("tee_logo"):  # casita y lema de la camiseta de activista
            wc = hexc("f4f0e8")
            c.px(24, 38, wc)
            c.rect(23, 39, 25, 39, wc)
            c.rect(22, 40, 26, 42, wc)
            c.px(24, 41, tee)
            c.px(24, 42, tee)
            c.line(20, 44, 28, 44, wc)
            c.line(21, 46, 27, 46, wc)
    elif style != "hood" and not spec.get("hoodie"):
        # camisa en V
        for y in range(body_top, 48):
            w = max(0, 5 - (y - body_top) // 2)
            for x in range(24 - w, 24 + w + 1):
                c.px(x, y, shirt)
        # solapas
        c.line(18, body_top + 1, 23, 47, suit_d)
        c.line(30, body_top + 1, 25, 47, suit_d)
    if spec.get("tie"):
        tie = hexc(spec["tie"])
        c.rect(23, body_top, 25, body_top + 1, tie)
        for y in range(body_top + 2, 48):
            w = 1 if y < body_top + 9 else 2
            c.rect(24 - w, y, 24 + w, y, tie)
        c.px(24, body_top + 4, shade(tie, 0.7))
    if spec.get("bowtie"):
        bt = hexc(spec["bowtie"])
        c.rect(20, body_top, 22, body_top + 2, bt)
        c.rect(26, body_top, 28, body_top + 2, bt)
        c.rect(23, body_top + 1, 25, body_top + 1, shade(bt, 0.7))
    if spec.get("pin"):
        c.rect(15, body_top + 4, 16, body_top + 5, hexc(spec["pin"]))
        c.px(16, body_top + 6, hexc("3a8a3a"))
    if spec.get("sash"):
        sc = hexc(spec["sash"])
        for i in range(14):
            c.rect(13 + i, body_top + i // 1 - 1, 15 + i, body_top + i // 1 + 1, sc if i % 4 else hexc("f2c230"))

    # Cuello
    c.rect(20, 29, 28, 35, skin_d)
    c.rect(20, 29, 26, 34, skin)

    # Orejas y cabeza
    c.ellipse(head_cx - hrx, 21, 2, 3, skin)
    c.ellipse(head_cx + hrx, 21, 2, 3, skin_d)
    c.ellipse(head_cx, head_cy, hrx, hry, skin)
    # sombra de la cara (lado derecho)
    for y in range(8, 34):
        for x in range(head_cx + hrx - 3, head_cx + hrx + 1):
            if c.get(x, y) == skin:
                c.px(x, y, skin_d)
    if spec.get("double_chin"):
        c.ellipse(24, 31, 8, 3, skin_d)
        c.line(19, 31, 29, 31, shade(skin, 0.65))

    # Pelo
    if style == "slick":
        c.ellipse(24, 12, 11, 6, hair, only_if=lambda x, y: y <= 13)
        c.rect(13, 12, 15, 19, hair)
        c.rect(33, 12, 35, 17, hair)
        c.line(16, 11, 26, 8, shade(hair, 1.35))
        c.px(27, 13, hair)
        c.px(28, 14, hair)
    elif style == "slick_back":
        c.ellipse(24, 11, 11, 6, hair, only_if=lambda x, y: y <= 12)
        c.rect(13, 11, 14, 17, hair)
        c.rect(34, 11, 35, 17, hair)
        for x in range(16, 33, 3):
            c.line(x, 7, x + 2, 11, hair_d)
    elif style == "bald_sides":
        c.rect(13, 14, 15, 22, hair)
        c.rect(33, 14, 35, 22, hair)
        c.px(24, 9, shade(skin, 1.25))
        c.px(23, 10, shade(skin, 1.25))
    elif style == "receding":  # calva brillante, cerco canoso muy corto a los lados
        hl = hexc("c8c8cc")
        for y in range(15, 21):
            c.px(15, y, hair)
            c.px(33, y, hair_d)
        for y in range(15, 24, 2):
            c.px(13, y, hl)
            c.px(35, y, hair_d)
        c.px(16, 15, hair)
        c.px(32, 15, hair_d)
        shine = shade(skin, 1.35)
        c.rect(19, 9, 22, 9, shine)
        c.rect(20, 10, 21, 10, shine)
        c.line(20, 13, 23, 13, skin_d)
        c.line(25, 13, 28, 13, skin_d)
    elif style == "bob_side":
        # raya a la derecha y flequillo barrido en diagonal sobre la frente
        c.ellipse(24, 12, 11, 6, hair, only_if=lambda x, y: y <= 9)
        for x in range(13, 31):
            yb = int(17.5 - (x - 13) * 0.55)
            c.rect(x, 7, x, yb, hair)
            c.px(x, yb + 1, hair_d)
        c.rect(12, 12, 15, 31, hair)
        c.rect(33, 11, 36, 31, hair)
        c.px(16, 16, hair)
        hl = shade(hair, 1.3)
        c.line(16, 12, 22, 9, hl)
        c.px(32, 9, hl)
        c.rect(14, 22, 14, 30, hair_d)
        c.rect(34, 20, 34, 30, hair_d)
        c.px(29, 8, shade(skin, 0.9))
    elif style == "curly":
        for (x, y) in [(15, 12), (19, 9), (24, 8), (29, 9), (33, 12), (14, 16), (34, 16), (17, 10), (31, 10)]:
            c.ellipse(x, y, 3, 3, hair)
        for (x, y) in [(19, 9), (24, 8), (29, 9)]:
            c.px(x, y - 1, shade(hair, 1.3))
    elif style in ("long", "messy_bun"):
        c.ellipse(24, 12, 11, 6, hair, only_if=lambda x, y: y <= 14)
        c.rect(13, 12, 15, 26, hair)
        c.rect(33, 12, 35, 26, hair)
        c.line(17, 14, 22, 10, hair_d)
        c.line(23, 14, 27, 10, hair_d)
    elif style == "pink":
        pk = hair
        c.ellipse(24, 12, 12, 7, pk, only_if=lambda x, y: y <= 14)
        c.rect(12, 12, 15, 28, pk)
        c.rect(33, 12, 36, 28, pk)
        c.line(15, 15, 24, 9, shade(pk, 1.3))
    elif style == "beret":
        bc = hexc("1c1c24")
        c.ellipse(24, 10, 13, 4, bc)
        c.px(24, 5, bc)
        c.px(24, 6, bc)
        c.rect(13, 12, 14, 18, hair)
        c.rect(34, 12, 35, 18, hair)
    elif style == "white":
        c.ellipse(24, 11, 11, 5, hair, only_if=lambda x, y: y <= 12)
        c.rect(12, 11, 15, 20, hair)
        c.rect(33, 11, 36, 20, hair)
    elif style == "hood":
        pass

    # Barba
    if spec.get("beard"):
        bc = hexc(spec.get("beard_color", spec.get("hair_color", "3a2a20")))
        for y in range(23, 33):
            for x in range(12, 37):
                if c.get(x, y) in (skin, skin_d):
                    if y >= 25 or x < 16 or x > 32:
                        c.px(x, y, bc if (x + y) % 5 else shade(bc, 0.8))
    if spec.get("mustache"):
        mc = hexc(spec.get("beard_color", spec.get("hair_color", "3a2a20")))
        c.rect(19, 25, 29, 26, mc)
        c.px(18, 27, mc)
        c.px(30, 27, mc)

    # Ojos y cejas
    ey = 20
    eye = spec.get("eyes", "normal")
    if eye == "sleepy":
        c.rect(18, ey, 21, ey, OUTLINE)
        c.rect(27, ey, 30, ey, OUTLINE)
        c.rect(18, ey - 1, 21, ey - 1, skin_d)
        c.rect(27, ey - 1, 30, ey - 1, skin_d)
        c.px(19, ey + 1, hexc("c03030"))
        c.px(28, ey + 1, hexc("c03030"))
    elif eye == "narrow":  # ojos pequeños bajo párpado caído
        pc = hexc(spec.get("eye_color", "2a2a3a"))
        c.rect(18, ey, 21, ey + 1, hexc("ffffff"))
        c.rect(27, ey, 30, ey + 1, hexc("ffffff"))
        c.rect(19, ey, 20, ey + 1, pc)
        c.rect(28, ey, 29, ey + 1, pc)
        c.rect(18, ey - 1, 21, ey - 1, skin_d)
        c.rect(27, ey - 1, 30, ey - 1, skin_d)
        c.px(18, ey + 2, skin_d)
        c.px(30, ey + 2, skin_d)
    elif eye == "happy":  # ojos achinados por la sonrisa
        pc = hexc(spec.get("eye_color", "2a2a3a"))
        c.rect(18, ey, 21, ey + 1, pc)
        c.rect(27, ey, 30, ey + 1, pc)
        c.px(18, ey + 1, skin)
        c.px(21, ey + 1, skin)
        c.px(27, ey + 1, skin)
        c.px(30, ey + 1, skin)
        c.px(19, ey, hexc("ffffff"))
        c.px(28, ey, hexc("ffffff"))
        c.px(18, ey + 2, skin_d)
        c.px(30, ey + 2, skin_d)
    else:
        c.rect(18, ey - 1, 21, ey + 1, hexc("ffffff"))
        c.rect(27, ey - 1, 30, ey + 1, hexc("ffffff"))
        pc = hexc(spec.get("eye_color", "2a2a3a"))
        dx = 1 if eye == "side" else 0
        c.rect(19 + dx, ey - 1, 20 + dx, ey + 1, pc)
        c.rect(28 + dx, ey - 1, 29 + dx, ey + 1, pc)
        c.px(19 + dx, ey - 1, hexc("ffffff"))
        c.px(28 + dx, ey - 1, hexc("ffffff"))
        if eye == "angry":
            c.line(17, ey - 4, 22, ey - 2, OUTLINE)
            c.line(26, ey - 2, 31, ey - 4, OUTLINE)
    brow = hexc(spec.get("brow", spec.get("hair_color", "3a2a20")))
    if eye != "angry":
        if spec.get("worried_brow"):  # cejas en tejadillo: el gesto de «yo ya lo dije»
            c.line(17, ey - 3, 21, ey - 4, brow)
            c.px(22, ey - 5, brow)
            c.px(26, ey - 5, brow)
            c.line(27, ey - 4, 31, ey - 3, brow)
        elif spec.get("thick_brow"):
            c.rect(17, ey - 4, 22, ey - 3, brow)
            c.rect(26, ey - 4, 31, ey - 3, brow)
            c.px(17, ey - 4, skin)
            c.px(31, ey - 4, skin)
        elif spec.get("raised_brow"):
            c.line(17, ey - 3, 22, ey - 3, brow)
            c.line(26, ey - 4, 31, ey - 5, brow)
        else:
            c.line(17, ey - 3, 22, ey - 3, brow)
            c.line(26, ey - 3, 31, ey - 3, brow)

    # Nariz
    c.px(24, 23, skin_d)
    c.px(25, 24, skin_d)
    c.px(23, 24, skin_d)
    if spec.get("long_nose"):
        c.line(25, ey - 1, 25, 24, skin_d)
        c.rect(23, 25, 26, 25, skin_d)
        c.px(22, 24, skin_d)
        c.px(24, 22, shade(skin, 1.15))
    if spec.get("big_nose"):
        c.ellipse(24, 24, 2, 2, shade(skin, 0.9))
        c.px(25, 23, shade(skin, 1.2))

    # Boca
    m = spec.get("mouth", "smile")
    my = 28
    lip = hexc("8a3a3a")
    if m == "smile":
        c.line(20, my, 28, my, lip)
        c.px(19, my - 1, lip)
        c.px(29, my - 1, lip)
    elif m == "smug":
        c.line(21, my, 28, my - 1, lip)
        c.px(29, my - 2, lip)
    elif m == "flat":
        c.line(21, my, 27, my, lip)
    elif m == "open":
        c.rect(20, my - 1, 28, my + 2, hexc("3a1010"))
        c.rect(21, my - 1, 27, my - 1, hexc("ffffff"))
        c.rect(22, my + 2, 26, my + 2, hexc("c04848"))
    elif m == "grin":
        c.rect(19, my - 1, 29, my + 1, hexc("ffffff"))
        c.frame(19, my - 1, 29, my + 1, lip)
        for x in range(21, 29, 2):
            c.px(x, my, shade(hexc("ffffff"), 0.8))
    elif m == "tight":  # sonrisa contenida de labios finos, ladeada
        c.line(21, my, 27, my, lip)
        c.px(28, my - 1, lip)
        c.px(20, my - 1, lip)
        c.px(19, my - 3, skin_d)
        c.px(18, my - 2, skin_d)
        c.px(29, my - 3, skin_d)
        c.px(30, my - 2, skin_d)
        c.px(24, my + 3, skin_d)
    elif m == "big_smile":  # sonrisa amplia enseñando dientes
        c.rect(20, my - 1, 28, my, hexc("ffffff"))
        c.line(21, my - 2, 27, my - 2, lip)
        c.line(21, my + 1, 27, my + 1, lip)
        c.px(20, my - 2, lip)
        c.px(28, my - 2, lip)
        c.px(19, my - 3, lip)
        c.px(29, my - 3, lip)
        c.line(21, my, 27, my, shade(hexc("ffffff"), 0.85))
        rosy = hexc("e89a8a")
        for x, y in ((16, 24), (17, 24), (17, 25), (31, 24), (32, 24), (31, 25)):
            c.px(x, y, rosy)
    elif m == "frown":
        c.line(20, my + 1, 28, my + 1, lip)
        c.px(21, my, lip)
        c.px(27, my, lip)
    if spec.get("lipstick"):
        for x in range(20, 29):
            for y in range(my - 1, my + 2):
                if c.get(x, y) == lip:
                    c.px(x, y, hexc("d03050"))

    # Accesorios
    acc = spec.get("acc", [])
    if "glasses" in acc:
        gc = hexc(spec.get("glasses_color", "202028"))
        c.frame(16, 18, 22, 22, gc)
        c.frame(26, 18, 32, 22, gc)
        c.line(23, 19, 25, 19, gc)
    if "thin_glasses" in acc:  # montura fina metálica
        gc = hexc(spec.get("glasses_color", "6a7484"))
        c.frame(16, 18, 22, 22, gc)
        c.frame(26, 18, 32, 22, gc)
        c.px(23, 19, gc)
        c.px(24, 19, gc)
        c.px(25, 19, gc)
        c.line(15, 19, 14, 19, gc)
        c.line(33, 19, 34, 19, gc)
        c.px(17, 21, hexc("d8ecf8"))
        c.px(27, 21, hexc("d8ecf8"))
    if "finger" in acc:  # pulgar arriba: «todo está bajo control»
        c.rect(7, 39, 12, 47, suit)
        c.ellipse(9, 36, 3, 3, skin)
        c.rect(8, 28, 9, 34, skin)
        c.px(9, 28, skin_d)
        c.line(7, 36, 11, 36, skin_d)
        c.rect(7, 39, 12, 39, shirt)
    if "megaphone" in acc:  # megáfono de las concentraciones
        mc = hexc("e8d040")
        c.rect(6, 40, 9, 47, suit)
        c.ellipse(8, 38, 2, 2, skin)
        for i in range(7):
            c.rect(6 - i // 2, 31 - i, 8 + i // 2 + 1, 31 - i, mc)
        c.rect(6, 31, 9, 36, hexc("d84030"))
        c.rect(2, 24, 13, 24, shade(mc, 0.7))
    if "sunglasses" in acc:
        gc = hexc("101018")
        c.rect(16, 18, 22, 22, gc)
        c.rect(26, 18, 32, 22, gc)
        c.line(23, 19, 25, 19, gc)
        c.px(17, 19, hexc("6080c0"))
        c.px(27, 19, hexc("6080c0"))
    if "cigarette" in acc:
        c.line(28, my, 34, my - 1, hexc("f4f0e0"))
        c.px(35, my - 1, hexc("e05020"))
        for i, (x, y) in enumerate([(36, 25), (37, 22), (36, 19), (38, 16), (37, 13), (39, 10)]):
            c.px(x, y, hexc("c8c8d0", 200 - i * 25))
    if "cigar" in acc:
        c.rect(28, my - 1, 35, my, hexc("6a3a1a"))
        c.px(36, my - 1, hexc("e05020"))
        c.px(37, my - 3, hexc("b0b0b8"))
        c.px(38, my - 5, hexc("b0b0b8"))
    if "mic" in acc:
        c.rect(34, 30, 35, 44, hexc("303038"))
        c.ellipse(35, 28, 3, 3, hexc("505058"))
        c.px(34, 27, hexc("9090a0"))
        c.rect(33, 32, 37, 34, hexc("e0602a"))
    if "phone" in acc:
        c.rect(34, 22, 40, 34, hexc("202028"))
        c.rect(35, 23, 39, 32, hexc("60c0f0"))
        c.px(37, 33, hexc("909090"))
        c.ellipse(36, 37, 3, 3, skin)
    if "headset" in acc:
        hc = hexc("202028")
        c.line(13, 14, 24, 7, hc)
        c.line(24, 7, 35, 14, hc)
        c.rect(12, 18, 14, 23, hc)
        c.line(14, 23, 19, 28, hc)
        c.px(20, 28, hexc("e04040"))
    if "earpiece" in acc:
        c.px(35, 21, hexc("202028"))
        c.line(35, 22, 33, 33, hexc("b0b0c0"))
    if "wrench" in acc:
        wc = hexc("9098a8")
        c.line(6, 46, 14, 34, wc)
        c.line(7, 46, 15, 34, wc)
        c.rect(13, 30, 17, 33, wc)
        c.px(15, 30, (0, 0, 0, 0))
        c.px(15, 31, (0, 0, 0, 0))
    if "chart" in acc:
        c.rect(32, 32, 44, 44, hexc("f0f0e8"))
        c.rect(34, 40, 35, 43, hexc("d04040"))
        c.rect(37, 37, 38, 43, hexc("4060d0"))
        c.rect(40, 35, 41, 43, hexc("40a040"))
    if "clipboard" in acc:
        c.rect(4, 32, 13, 45, hexc("a07040"))
        c.rect(5, 34, 12, 44, hexc("f0f0e8"))
        for y in range(36, 44, 2):
            c.line(6, y, 11, y, hexc("707080"))
        c.rect(7, 31, 10, 32, hexc("909090"))
    if "crown" in acc:
        gold = hexc("f2c230")
        c.rect(16, 4, 32, 7, gold)
        for x in (16, 20, 24, 28, 32):
            c.rect(x, 1, x + 1, 4, gold)
        c.px(24, 5, hexc("d03030"))
    if "rose" in acc:
        c.ellipse(9, 38, 3, 3, hexc("d02a3a"))
        c.px(9, 37, hexc("f05a6a"))
        c.line(9, 41, 11, 47, hexc("3a8a3a"))
    if "fist" in acc:
        c.ellipse(9, 34, 4, 4, skin)
        c.line(6, 33, 12, 33, skin_d)
        c.rect(7, 38, 11, 47, suit)
    if "screen_glow" in acc:
        for y in range(10, 34):
            for x in range(12, 37):
                if c.get(x, y) in (skin, skin_d):
                    c.blend(x, y, hexc("70e0a0"), 0.25)
    c.outline()
    return c


CHARACTERS = {
    "perro_farsez": dict(skin="tan", hair="slick", hair_color="2a1e18", suit="1e2440", tie="c8283a",
                         mouth="smug", raised_brow=True, pin="d02a3a", acc=["rose"]),
    # Calva brillante con cerco canoso, cara alargada, gafas finas, cejas en tejadillo y sonrisa contenida.
    "almendro_trunez_frijol": dict(skin="light", face="long", hair="receding", hair_color="a8a8ae",
                                   brow="8a8a90", suit="203a78", tie="4a8ad8", mouth="tight",
                                   eyes="narrow", worried_brow=True, long_nose=True,
                                   acc=["thin_glasses", "finger"]),
    "sanvago_abrahamscal": dict(skin="olive", hair="slick_back", hair_color="141418", suit="2a5a34",
                                shirt="e8e8d8", mouth="smug", beard=True, eyes="angry", acc=["fist"]),
    # Media melena oscura y lisa con raya y flequillo de lado, cara redonda, sonrisa amplia,
    # camiseta verde de activista bajo una chaqueta sencilla.
    "fumada_colgau": dict(skin="pale", fem=True, face="round", hair="bob_side", hair_color="3a2418",
                          eye_color="3a2418", brow="2a1a12", thick_brow=True,
                          suit="3a3a48", tee="3a9a50", tee_logo=True, mouth="big_smile"),
}

ENEMIES = {
    "tertuliano": dict(skin="light", hair="curly", hair_color="5a3a2a", suit="c0582a", shirt="f0e8d0",
                       mouth="open", eyes="angry", acc=["glasses", "mic"]),
    "troll": dict(skin="pale", hair="hood", hood="2a3a2a", suit="2a3a2a", hoodie=True, mouth="grin",
                  eyes="normal", eye_color="40c060", acc=["screen_glow"]),
    "influencer": dict(skin="tan", fem=True, hair="pink", hair_color="e070b0", suit="40c0c0", shirt="ffffff",
                       mouth="smile", lipstick=True, acc=["sunglasses", "phone"]),
    "cacique": dict(skin="tan", hair="beret", hair_color="3a3a3a", suit="6a4a2a", shirt="e8dcc0", belly=True,
                    mustache=True, beard_color="3a3a3a", mouth="smug", double_chin=True, big_nose=True,
                    acc=["cigar"]),
    "asesor": dict(skin="light", hair="slick", hair_color="d0b070", suit="5a5a64", tie="202028",
                   mouth="flat", eyes="side", acc=["headset", "clipboard"]),
    "guru_demoscopico": dict(skin="pale", hair="white", hair_color="e8e8f0", suit="38304a", bowtie="c03030",
                             mouth="smug", raised_brow=True, acc=["glasses", "chart"]),
    "fontanero": dict(skin="light", hair="slick_back", hair_color="1a1a1a", suit="18181e", tie="18181e",
                      mouth="flat", acc=["sunglasses", "earpiece", "wrench"]),
    "baron_de_los_pactos": dict(skin="light", hair="bald_sides", hair_color="4a3a30", suit="30388a",
                                tie="f0b030", mustache=True, beard_color="4a3a30", double_chin=True,
                                belly=True, mouth="smile", big_nose=True),
    "inquilino": dict(skin="tan", hair="slick", hair_color="303038", suit="141428", tie="f2c230",
                      mouth="grin", raised_brow=True, sash="c8283a", acc=["crown"]),
}


# ---------------------------------------------------------------------------
# Fondos 320x180
# ---------------------------------------------------------------------------
W, H = 320, 180
SKY_DAY = [hexc("4a90d0"), hexc("78b4e4"), hexc("a8d4f0"), hexc("e8eef0")]
SKY_DUSK = [hexc("2a2050"), hexc("8a3a6a"), hexc("e0704a"), hexc("f0c070")]
SKY_NIGHT = [hexc("0a0a20"), hexc("16163a"), hexc("2a2050")]


def facade(c, x0, x1, ytop, ybot, wall, shutter, rnd, balcony=True):
    c.rect(x0, ytop, x1, ybot, wall)
    c.rect(x0, ytop, x1, ytop + 2, shade(wall, 0.8))
    c.rect(x0 - 1, ytop - 2, x1 + 1, ytop - 1, shade(wall, 0.6))
    for wx in range(x0 + 6, x1 - 8, 16):
        for wy in range(ytop + 8, ybot - 20, 22):
            c.rect(wx, wy, wx + 7, wy + 12, hexc("2a2a3a"))
            c.rect(wx - 3, wy, wx - 1, wy + 12, shutter)
            c.rect(wx + 8, wy, wx + 10, wy + 12, shutter)
            for yy in range(wy + 1, wy + 12, 2):
                c.line(wx - 3, yy, wx - 1, yy, shade(shutter, 0.8))
                c.line(wx + 8, yy, wx + 10, yy, shade(shutter, 0.8))
            if rnd.random() < 0.3:
                c.rect(wx + 1, wy + 1, wx + 6, wy + 11, hexc("f0d070"))
            if balcony:
                c.rect(wx - 4, wy + 13, wx + 11, wy + 13, hexc("2a2a30"))
                for bx in range(wx - 4, wx + 12, 2):
                    c.px(bx, wy + 14, hexc("2a2a30"))
                    c.px(bx, wy + 15, hexc("2a2a30"))
                c.rect(wx - 4, wy + 16, wx + 11, wy + 16, hexc("2a2a30"))
                if rnd.random() < 0.5:
                    for k in range(3):
                        fx = wx - 2 + k * 5
                        c.px(fx, wy + 12, hexc("d03040"))
                        c.px(fx + 1, wy + 12, hexc("40a040"))


def cobbles(c, y0, base):
    c.rect(0, y0, W - 1, H - 1, base)
    for y in range(y0, H, 4):
        off = (y // 4) % 2 * 4
        for x in range(-8 + off, W, 8):
            c.line(x, y, x + 6, y, shade(base, 0.85))
            c.px(x + 7, y + 1, shade(base, 0.8))
            c.px(x + 7, y + 2, shade(base, 0.8))


def bunting(c, y, colors, x0=0, x1=W):
    for x in range(x0, x1):
        yy = y + int(3 * math.sin((x - x0) / (x1 - x0) * math.pi))
        c.px(x, yy, hexc("303030"))
        if (x - x0) % 8 == 0:
            col = colors[((x - x0) // 8) % len(colors)]
            for k in range(4):
                c.line(x + k, yy + 1, x + k, yy + 5 - k, col)
                c.line(x + 6 - k, yy + 1, x + 6 - k, yy + 5 - k, col)


def crowd(c, y, colors, rnd, density=6, dark=False):
    for x in range(-6, W + 6, density):
        h = rnd.randint(0, 6)
        col = colors[rnd.randrange(len(colors))]
        if dark:
            col = shade(col, 0.35)
        c.ellipse(x + 3, y - 14 - h, 3, 4, shade(col, 0.9) if not dark else col)
        c.rect(x, y - 10 - h, x + 7, H - 1, col)
        if rnd.random() < 0.15:
            fc = colors[rnd.randrange(len(colors))]
            c.line(x + 6, y - 14 - h, x + 6, y - 30 - h, hexc("5a4a3a"))
            c.rect(x + 7, y - 30 - h, x + 16, y - 24 - h, fc)


def bg_menu():
    c = Canvas(W, H)
    c.vgrad(0, 0, W - 1, 110, SKY_DUSK)
    stone = hexc("d8c8a8")
    # escalinata
    for i in range(6):
        c.rect(60 - i * 6, 140 + i * 6, 260 + i * 6, 145 + i * 6, shade(stone, 0.9 - i * 0.03))
    # edificio
    c.rect(70, 70, 250, 140, stone)
    c.rect(66, 62, 254, 70, shade(stone, 0.85))
    for k in range(20):
        c.line(160 - 98 + k * 5 // 2, 62 - k, 160 + 98 - k * 5 // 2, 62 - k, shade(stone, 0.95))
    c.ellipse(160, 50, 8, 6, shade(stone, 0.8))
    for x in range(84, 240, 26):
        c.rect(x, 74, x + 8, 136, shade(stone, 1.1))
        c.rect(x + 7, 74, x + 8, 136, shade(stone, 0.8))
        c.rect(x - 2, 72, x + 10, 74, shade(stone, 0.85))
        c.rect(x - 2, 136, x + 10, 139, shade(stone, 0.85))
    c.rect(150, 100, 170, 139, hexc("4a3020"))
    # leones de bronce (estatuas)
    for lx in (40, 252):
        c.rect(lx, 132, lx + 28, 150, hexc("a89878"))
        c.ellipse(lx + 14, 124, 12, 7, hexc("8a6a3a"))
        c.ellipse(lx + (6 if lx < 100 else 22), 116, 6, 7, hexc("8a6a3a"))
    # banderolas genéricas
    for fx in (100, 210):
        c.line(fx, 20, fx, 62, hexc("5a5a5a"))
        c.rect(fx + 1, 20, fx + 18, 25, hexc("c8283a"))
        c.rect(fx + 1, 26, fx + 18, 31, hexc("f2c230"))
        c.rect(fx + 1, 32, fx + 18, 36, hexc("c8283a"))
    c.vgrad(0, 160, W - 1, H - 1, [hexc("5a4a3a"), hexc("3a2e26")])
    return c


def bg_plaza():
    rnd = random.Random(1)
    c = Canvas(W, H)
    c.vgrad(0, 0, W - 1, 100, SKY_DAY)
    c.ellipse(270, 26, 12, 12, hexc("fff0b0"))
    # campanario al fondo
    c.rect(140, 20, 170, 100, hexc("c8a878"))
    c.rect(146, 30, 164, 48, hexc("3a2a2a"))
    c.ellipse(155, 36, 5, 6, hexc("c09030"))
    for k in range(12):
        c.line(140 + k * 15 // 12, 20 - k, 170 - k * 15 // 12, 20 - k, hexc("a8482a"))
    c.line(155, 2, 155, 8, hexc("303030"))
    c.line(152, 4, 158, 4, hexc("303030"))
    facade(c, -4, 120, 40, 130, hexc("e0b070"), hexc("3a7a4a"), rnd)
    facade(c, 190, 330, 30, 130, hexc("d08a5a"), hexc("2a5a8a"), rnd)
    facade(c, 120, 192, 70, 130, hexc("f0e0c0"), hexc("7a4a2a"), rnd, balcony=False)
    cobbles(c, 130, hexc("a89888"))
    bunting(c, 44, [hexc("c8283a"), hexc("f2c230"), hexc("2a6ac0"), hexc("40a040")], 0, 140)
    bunting(c, 38, [hexc("c8283a"), hexc("f2c230")], 180, 320)
    # farola y banco
    c.rect(60, 90, 61, 150, hexc("2a2a30"))
    c.rect(56, 86, 65, 90, hexc("2a2a30"))
    c.rect(57, 87, 64, 89, hexc("f0e080"))
    c.rect(220, 140, 260, 142, hexc("7a4a2a"))
    c.rect(222, 143, 223, 150, hexc("2a2a30"))
    c.rect(257, 143, 258, 150, hexc("2a2a30"))
    c.rect(220, 132, 260, 133, hexc("7a4a2a"))
    # cartel electoral en la pared
    c.rect(20, 100, 46, 124, hexc("f0f0e8"))
    c.rect(22, 102, 44, 114, hexc("c8283a"))
    c.text(23, 112, "VOTA", hexc("1a1420"))
    return c


def bg_mercadillo():
    rnd = random.Random(2)
    c = Canvas(W, H)
    c.vgrad(0, 0, W - 1, 90, SKY_DAY)
    facade(c, -4, 160, 30, 120, hexc("e8c890"), hexc("8a3a2a"), rnd)
    facade(c, 160, 330, 40, 120, hexc("c8a0a0"), hexc("3a5a7a"), rnd)
    cobbles(c, 120, hexc("8a8a8a"))
    stripes = [(hexc("c8283a"), hexc("f0f0e8")), (hexc("2a8a4a"), hexc("f0f0e8")), (hexc("2a5ac0"), hexc("f2c230"))]
    for i, sx in enumerate(range(10, 320, 105)):
        a, b = stripes[i % 3]
        for k in range(0, 90, 6):
            c.rect(sx + k, 96, sx + k + 2, 106, a)
            c.rect(sx + k + 3, 96, sx + k + 5, 106, b)
        for k in range(0, 90, 6):
            c.ellipse(sx + k + 3, 107, 3, 2, a if (k // 6) % 2 == 0 else b, only_if=lambda x, y: y >= 107)
        c.rect(sx + 2, 106, sx + 3, 140, hexc("5a4a3a"))
        c.rect(sx + 86, 106, sx + 87, 140, hexc("5a4a3a"))
        c.rect(sx, 128, sx + 90, 136, hexc("8a5a3a"))
        c.rect(sx, 136, sx + 90, 150, hexc("6a4428"))
        fruit = [hexc("e04040"), hexc("f0a020"), hexc("60c040"), hexc("f0e040"), hexc("8a3aa0")]
        for fx in range(sx + 4, sx + 86, 4):
            for fy in (124, 127):
                c.ellipse(fx, fy, 2, 2, fruit[rnd.randrange(5)])
        c.rect(sx + 30, 112, sx + 58, 121, hexc("f0f0e8"))
        c.text(sx + 32, 111, "2x1", hexc("c8283a"))
    return c


def bg_bar():
    rnd = random.Random(3)
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, H - 1, hexc("d8b878"))
    # azulejos zócalo
    for y in range(70, 120, 6):
        for x in range(0, W, 6):
            col = hexc("2a5ab0") if (x // 6 + y // 6) % 2 else hexc("f0f0e8")
            c.rect(x, y, x + 5, y + 5, col)
            c.px(x + 2, y + 2, hexc("f2c230"))
    c.rect(0, 0, W - 1, 6, hexc("6a4428"))
    # estantería de botellas
    c.rect(90, 14, 230, 16, hexc("6a4428"))
    c.rect(90, 40, 230, 42, hexc("6a4428"))
    for i, bx in enumerate(range(94, 228, 7)):
        col = [hexc("2a7a3a"), hexc("8a3a1a"), hexc("e0d8b0"), hexc("3a3a8a")][i % 4]
        c.rect(bx, 26, bx + 3, 39, col)
        c.rect(bx + 1, 20, bx + 2, 25, col)
        c.rect(bx, 30, bx + 3, 33, hexc("f0f0e8"))
    # jamones colgados
    for jx in (24, 48, 262, 290):
        c.line(jx, 6, jx, 14, hexc("5a4a3a"))
        c.ellipse(jx, 30, 7, 16, hexc("8a2a1a"))
        c.ellipse(jx - 2, 28, 4, 10, hexc("c05040"))
        c.rect(jx - 1, 12, jx + 1, 16, hexc("e8d8b0"))
    # tele
    c.rect(120, 48, 200, 66, hexc("202028"))
    c.rect(122, 50, 198, 64, hexc("3a8a4a"))
    c.rect(150, 55, 170, 60, hexc("f0f0e8"))
    # tragaperras
    c.rect(280, 70, 314, 140, hexc("c8283a"))
    c.rect(284, 78, 310, 96, hexc("101018"))
    for k, col in enumerate([hexc("f2c230"), hexc("40c040"), hexc("f2c230")]):
        c.rect(286 + k * 8, 82, 291 + k * 8, 92, col)
    c.rect(284, 100, 310, 104, hexc("f2c230"))
    # barra
    c.rect(0, 118, 270, 128, hexc("8a5a3a"))
    c.rect(0, 128, 270, 150, hexc("6a4428"))
    for x in range(10, 270, 20):
        c.rect(x, 130, x + 14, 148, hexc("5a3a20"))
    for x in (40, 90, 150, 210):
        c.rect(x, 112, x + 5, 117, hexc("f0f0e8"))
        c.rect(x + 1, 113, x + 4, 116, hexc("e0b040"))
    c.vgrad(0, 150, W - 1, H - 1, [hexc("7a6a5a"), hexc("5a4a3a")])
    for x in range(0, W, 3):
        if rnd.random() < 0.3:
            c.px(x, rnd.randint(152, 178), hexc("f0f0e8"))  # servilletas por el suelo
    return c


def bg_mitin():
    rnd = random.Random(4)
    c = Canvas(W, H)
    c.vgrad(0, 0, W - 1, H - 1, [hexc("10101c"), hexc("1c1830"), hexc("2a2040")])
    # pantalla gigante
    c.rect(70, 14, 250, 74, hexc("c8283a"))
    c.frame(70, 14, 250, 74, hexc("f0f0e8"))
    tw = c.text_width("¡VOTA!", 3)
    c.text(160 - tw // 2, 22, "¡VOTA!", hexc("f0f0e8"), 3)
    # focos
    for fx in (40, 120, 200, 280):
        c.rect(fx - 4, 2, fx + 4, 6, hexc("404048"))
        for y in range(7, 140):
            spread = (y - 7) // 4
            for x in range(fx - spread, fx + spread + 1):
                c.blend(x, y, hexc("fff0c0"), 0.08)
    # escenario y atril
    c.rect(0, 100, W - 1, 112, hexc("3a2a5a"))
    c.rect(0, 112, W - 1, 116, hexc("2a1e40"))
    c.rect(150, 84, 170, 100, hexc("f0f0e8"))
    c.rect(152, 86, 168, 94, hexc("c8283a"))
    crowd(c, 180, [hexc("c8283a"), hexc("f2c230"), hexc("2a5ac0"), hexc("40a040"), hexc("8a3aa0")], rnd, 8, dark=True)
    return c


def bg_plato_tv():
    c = Canvas(W, H)
    c.vgrad(0, 0, W - 1, 120, [hexc("0a1a4a"), hexc("1a3a8a"), hexc("2a5ac0")])
    for gx in range(8, W, 44):
        for gy in (12, 52):
            c.rect(gx, gy, gx + 38, gy + 32, hexc("101020"))
            c.rect(gx + 2, gy + 2, gx + 36, gy + 30, hexc("2a6ae0") if (gx + gy) % 3 else hexc("e04a4a"))
            c.rect(gx + 6, gy + 20, gx + 30, gy + 24, hexc("f0f0e8"))
    # rótulo
    c.rect(0, 94, W - 1, 104, hexc("e04a4a"))
    c.text(6, 94, "ÚLTIMA HORA: NADIE DIMITE", hexc("f0f0e8"))
    # mesa curva
    for y in range(120, 150):
        inset = int(30 * (1 - ((y - 120) / 30)))
        c.rect(20 + inset // 2, y, W - 21 - inset // 2, y, hexc("d8d8e8") if y < 124 else hexc("8a8aa8"))
    c.rect(0, 150, W - 1, H - 1, hexc("1a1a2a"))
    for x in range(0, W, 12):
        c.line(x, 150, x - 30, H - 1, hexc("2a2a3a"))
    # cámaras
    for cx_ in (12, 290):
        c.rect(cx_, 130, cx_ + 20, 142, hexc("303038"))
        c.rect(cx_ + 20, 133, cx_ + 26, 139, hexc("505058"))
        c.line(cx_ + 10, 142, cx_ + 4, 178, hexc("303038"))
        c.line(cx_ + 10, 142, cx_ + 16, 178, hexc("303038"))
    return c


def bg_noche_electoral():
    rnd = random.Random(5)
    c = Canvas(W, H)
    c.vgrad(0, 0, W - 1, 120, SKY_NIGHT)
    for _ in range(60):
        c.px(rnd.randrange(W), rnd.randrange(90), hexc("f0f0ff", 200))
    # edificios
    for bx in range(0, W, 40):
        h = rnd.randint(40, 80)
        c.rect(bx, 120 - h, bx + 36, 130, hexc("1a1a30"))
        for wy in range(120 - h + 4, 126, 6):
            for wx in range(bx + 3, bx + 34, 6):
                if rnd.random() < 0.4:
                    c.rect(wx, wy, wx + 2, wy + 2, hexc("f0d070"))
    # pantallón de resultados
    c.rect(80, 20, 240, 96, hexc("101018"))
    c.rect(84, 24, 236, 92, hexc("e8e8f0"))
    bars = [(hexc("c8283a"), 40), (hexc("2a5ac0"), 52), (hexc("8a3aa0"), 22), (hexc("40a040"), 30), (hexc("f0a020"), 12)]
    for i, (col, hgt) in enumerate(bars):
        x = 96 + i * 28
        c.rect(x, 88 - hgt, x + 16, 88, col)
    c.text(90, 24, "ESCRUTADO 98%", hexc("1a1420"))
    # balcón
    c.rect(40, 120, 280, 128, hexc("d8d0c0"))
    for x in range(44, 280, 8):
        c.rect(x, 128, x + 3, 146, hexc("d8d0c0"))
    c.rect(40, 146, 280, 150, hexc("c8c0b0"))
    c.rect(0, 150, W - 1, H - 1, hexc("2a2a3a"))
    # confeti
    for _ in range(160):
        col = [hexc("c8283a"), hexc("f2c230"), hexc("2a5ac0"), hexc("40c040"), hexc("f070c0")][rnd.randrange(5)]
        x, y = rnd.randrange(W), rnd.randrange(H)
        c.px(x, y, col)
        c.px(x + 1, y, col)
    return c


def bg_pasillo():
    c = Canvas(W, H)
    wall = hexc("e8dcc0")
    c.rect(0, 0, W - 1, H - 1, wall)
    # techo y suelo en perspectiva
    vx, vy = 160, 80
    for y in range(0, 40):
        c.rect(0, y, W - 1, y, shade(hexc("f0e8d8"), 0.9 + y / 400))
    c.rect(0, 120, W - 1, H - 1, hexc("6a4428"))
    for y in range(120, H):
        t = (y - 120) / 60
        w = int(20 + t * 120)
        c.rect(vx - w, y, vx + w, y, hexc("a82838"))
        c.px(vx - w, y, hexc("f2c230"))
        c.px(vx + w, y, hexc("f2c230"))
    # pared del fondo
    c.rect(130, 40, 190, 120, shade(wall, 0.85))
    c.rect(150, 60, 170, 120, hexc("6a4428"))
    c.px(167, 90, hexc("f2c230"))
    # cuadros
    for px_, col in ((20, hexc("3a6a4a")), (70, hexc("6a3a5a")), (230, hexc("3a4a7a")), (275, hexc("7a5a2a"))):
        c.rect(px_, 50, px_ + 30, 90, hexc("c09030"))
        c.rect(px_ + 3, 53, px_ + 27, 87, col)
        c.ellipse(px_ + 15, 65, 5, 6, hexc("e8c8a0"))
        c.rect(px_ + 8, 72, px_ + 22, 87, shade(col, 0.6))
    # lámpara de araña
    c.line(160, 0, 160, 14, hexc("c09030"))
    c.ellipse(160, 18, 14, 4, hexc("c09030"))
    for x in range(148, 174, 4):
        c.px(x, 22, hexc("fff0b0"))
        c.px(x, 15, hexc("fff0b0"))
    # zócalo de madera
    c.rect(0, 100, 130, 120, hexc("8a5a3a"))
    c.rect(190, 100, W - 1, 120, hexc("8a5a3a"))
    return c


def bg_consejo():
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, H - 1, hexc("d8d0b8"))
    # ventanales con cortinas
    for wx in (20, 130, 240):
        c.rect(wx, 14, wx + 60, 90, hexc("a8d4f0"))
        c.rect(wx + 28, 14, wx + 32, 90, hexc("f0f0e8"))
        c.rect(wx, 50, wx + 60, 52, hexc("f0f0e8"))
        c.rect(wx - 6, 10, wx + 8, 96, hexc("8a1a2a"))
        c.rect(wx + 52, 10, wx + 66, 96, hexc("8a1a2a"))
        for k in range(0, 14, 4):
            c.line(wx - 6 + k, 10, wx - 6 + k, 96, hexc("6a1020"))
            c.line(wx + 52 + k, 10, wx + 52 + k, 96, hexc("6a1020"))
        c.rect(wx - 8, 6, wx + 68, 10, hexc("c09030"))
    # banderas genéricas
    for fx in (106, 216):
        c.line(fx, 20, fx, 110, hexc("c09030"))
        c.rect(fx + 1, 24, fx + 12, 34, hexc("c8283a"))
        c.rect(fx + 1, 34, fx + 12, 44, hexc("f2c230"))
        c.rect(fx + 1, 44, fx + 12, 54, hexc("c8283a"))
    # mesa larga
    c.rect(0, 112, W - 1, 116, hexc("4a2a18"))
    c.rect(0, 116, W - 1, 140, hexc("6a4428"))
    for x in range(10, W, 40):
        c.rect(x, 104, x + 6, 111, hexc("f0f0e8"))
        c.rect(x + 14, 108, x + 24, 111, hexc("f0f0e8"))
        c.rect(x, 96, x + 24, 104, hexc("5a1a1a"))  # respaldos
    c.rect(0, 140, W - 1, H - 1, hexc("3a2a20"))
    for x in range(0, W, 10):
        c.line(x, 140, x, H - 1, hexc("4a3428"))
    return c


def bg_despacho():
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, H - 1, hexc("2a3a5a"))
    for x in range(0, W, 8):
        c.line(x, 0, x, 120, hexc("26344f"))
    # estanterías
    for sx in (0, 240):
        c.rect(sx, 10, sx + 80, 120, hexc("4a2a18"))
        for sy in range(16, 116, 20):
            c.rect(sx + 3, sy + 16, sx + 77, sy + 18, hexc("6a4428"))
            x = sx + 5
            i = 0
            while x < sx + 74:
                w = 3 + (i * 7) % 4
                col = [hexc("8a1a2a"), hexc("1a4a2a"), hexc("2a2a6a"), hexc("c09030"), hexc("e8dcc0")][i % 5]
                c.rect(x, sy + 3 + (i % 3), x + w - 1, sy + 15, col)
                x += w + 1
                i += 1
    # ventana con jardín
    c.rect(110, 16, 210, 86, hexc("c09030"))
    c.vgrad(114, 20, 206, 82, [hexc("78b4e4"), hexc("a8d4f0")])
    c.rect(114, 62, 206, 82, hexc("3a8a3a"))
    for tx in (130, 170, 195):
        c.ellipse(tx, 58, 9, 9, hexc("2a6a2a"))
    c.rect(158, 20, 161, 82, hexc("c09030"))
    # retrato oficial (silueta)
    c.rect(140, 90, 180, 92, hexc("c09030"))
    # mesa de despacho
    c.rect(60, 120, 260, 128, hexc("5a3420"))
    c.rect(66, 128, 254, 160, hexc("4a2a18"))
    c.rect(90, 112, 104, 119, hexc("101018"))  # teléfono rojo
    c.rect(92, 110, 102, 112, hexc("c8283a"))
    c.line(210, 104, 214, 119, hexc("c09030"))
    c.ellipse(212, 102, 6, 3, hexc("2a7a3a"))
    c.rect(150, 114, 172, 119, hexc("f0f0e8"))
    c.rect(0, 160, W - 1, H - 1, hexc("8a1a2a"))
    for x in range(0, W, 6):
        c.px(x, 164, hexc("c09030"))
    return c


BACKGROUNDS = {
    "menu": bg_menu,
    "act1_plaza": bg_plaza,
    "act1_mercadillo": bg_mercadillo,
    "act1_bar": bg_bar,
    "act2_mitin": bg_mitin,
    "act2_plato_tv": bg_plato_tv,
    "act2_noche_electoral": bg_noche_electoral,
    "act3_pasillo": bg_pasillo,
    "act3_consejo": bg_consejo,
    "act3_despacho": bg_despacho,
}


# ---------------------------------------------------------------------------
# Iconos 9x9 (arte por caracteres)
# ---------------------------------------------------------------------------
PAL = {
    "k": OUTLINE, "w": hexc("f0f0e8"), "r": hexc("d03040"), "R": hexc("8a1a2a"), "y": hexc("f2c230"),
    "Y": hexc("b08010"), "b": hexc("4a8ae0"), "B": hexc("2a4a8a"), "g": hexc("50c050"), "G": hexc("2a7a2a"),
    "s": hexc("b0b0c0"), "S": hexc("6a6a7a"), "p": hexc("b050d0"), "o": hexc("f08030"), "n": hexc("8a5a3a"),
}
ICONS = {
    "heart": [".kk.kk...", "krrkrrk..", "krrrrrk..", ".krrrk...", "..krk....", "...k.....", ".........", ".........", "........."],
    "block": ["kkkkkkk..", "kbbbbbk..", "kbwbbbk..", "kbbbbbk..", ".kbbbk...", "..kbk....", "...k.....", ".........", "........."],
    "energy": ["....kk...", "...kyk...", "..kyk....", ".kyyyyk..", "....kyk..", "...kyk...", "..kk.....", ".........", "........."],
    "strength": ["..kk.....", ".koook...", "koooook..", "kooooook.", ".kooooook", "..kooook.", "...kkkk..", ".........", "........."],
    "dexterity": [".kk......", "kbbk.....", "kbbk.....", "kbbk.....", "kbbbkk...", "kbbbbbk..", ".kkkkk...", ".........", "........."],
    "regen": ["...kk....", "...gk....", ".kkgkk...", ".gggggk..", ".kkgkk...", "...gk....", "...kk....", ".........", "........."],
    "power": ["....k....", "...kyk...", "kkkyyykkk", ".kyyyyyk.", "..kyyyk..", ".kyk.kyk.", ".kk...kk.", ".........", "........."],
}


def icon(rows, scale=1):
    c = Canvas(9, 9)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                c.px(x, y, PAL[ch])
    return c


def title_logo():
    txt = "ANOTOP"
    scale = 4
    c = Canvas(160, 56)
    tw = c.text_width(txt, scale)
    x0 = (160 - tw) // 2
    c.text(x0 + 3, 7, txt, hexc("1a1420"), scale)  # sombra (con offset)
    c.text(x0, 4, txt, hexc("f2c230"), scale)
    # bandera en las letras: roja / gualda / roja en proporción 1:2:1
    top = 4 + 2 * scale  # el glifo ocupa las filas 2..8 (7 filas)
    h = 7 * scale
    band = h // 4
    for y in list(range(top, top + band)) + list(range(top + h - band, top + h)):
        for x in range(160):
            if c.get(x, y) == hexc("f2c230"):
                c.px(x, y, hexc("c8283a"))
    c.outline()
    return c


def prop_outline(c, col=OUTLINE):
    """Decorado con contorno de tinta como los sprites (1 px de margen alrededor)."""
    o = Canvas(c.w + 2, c.h + 2)
    o.img.paste(c.img, (1, 1))
    o.outline(col)
    return o


def main():
    os.makedirs(ASSETS, exist_ok=True)
    fdir = os.path.join(ASSETS, "fonts")
    os.makedirs(fdir, exist_ok=True)
    n = font.build(os.path.join(fdir, "anotop_pixel.png"), os.path.join(fdir, "anotop_pixel.fnt"), 1)
    font.build(os.path.join(fdir, "anotop_pixel_x2.png"), os.path.join(fdir, "anotop_pixel_x2.fnt"), 2, "AnotopPixelX2")
    print(f"fuente: {n} glifos")
    for cid, spec in CHARACTERS.items():
        portrait(spec).save(os.path.join(ASSETS, "sprites", "characters", f"{cid}.png"))
    for eid, spec in ENEMIES.items():
        portrait(spec).save(os.path.join(ASSETS, "sprites", "enemies", f"{eid}.png"))
    for bid, fn in BACKGROUNDS.items():
        fn().save(os.path.join(ASSETS, "backgrounds", f"{bid}.png"))
    for iid, rows in ICONS.items():
        icon(rows).save(os.path.join(ASSETS, "icons", f"{iid}.png"))
    title_logo().save(os.path.join(ASSETS, "ui", "title.png"))
    import survivors  # noqa: E402  (sprites de campo, armas, papeletas, fases)
    survivors.main()
    import weapons  # noqa: E402  (armas nuevas y fusiones)
    weapons.main()
    import trenes  # noqa: E402  (locomotora, vagones, traviesa y explosión de los trenes)
    trenes.main()
    import objetos  # noqa: E402  (objetos del mapa y rompibles)
    objetos.main()
    import mapas  # noqa: E402  (mapas 2 y 3, enemigos nuevos, comisión, iconos de la tienda)
    mapas.main()
    import ui  # noqa: E402  (marcos 9-slice y candado de la interfaz)
    ui.main()
    import web  # noqa: E402  (icono del proyecto/favicon y og.png para compartir)
    web.main()
    print("ok:", len(CHARACTERS), "personajes,", len(ENEMIES), "enemigos,", len(BACKGROUNDS), "fondos,", len(ICONS), "iconos")


if __name__ == "__main__":
    main()
