#!/usr/bin/env python3
"""Trenes de Alta velocidad y Caos ferroviario (lo llama generate.py; también se puede
ejecutar solo) -> assets/sprites/weapons/

- tren_loco.png / tren_vagon.png: locomotora (morro a la derecha) y vagón, 36x16,
  vistos de lado como los demás cuerpos "line". Versión _oro para la fusión.
- traviesa.png: una traviesa de la vía (4x20); los raíles los pinta el juego.
- tren_boom.png: explosión de un vagón en 4 fotogramas de 32x32 (bola de fuego,
  chispas y humo).
Trenes genéricos, sin logotipos ni marcas.
"""
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from generate import ASSETS, PAL, hexc  # noqa: E402
from survivors import chars_art  # noqa: E402

W, H = 36, 16


def blank():
    return [["."] * W for _ in range(H)]


def rows_of(g):
    return ["".join(r) for r in g]


def body(g, x0, x1, top, bottom, nose=False):
    """Caja del coche con contorno; con nose, el morro (derecha) en cuña."""
    for y in range(top, bottom + 1):
        cut = max(0, 5 - (y - top)) * 2 if nose else 0
        xe = x1 - cut
        nxt = x1 - (max(0, 5 - (y - top + 1)) * 2 if nose else 0)
        for x in range(x0, xe + 1):
            edge = y in (top, bottom) or x in (x0, xe) or (nose and x > nxt - 1 and y < bottom)
            g[y][x] = "k" if edge else "w"


def bogies(g, xs):
    for bx in xs:
        for x in range(bx, bx + 6):
            g[13][x] = "k"
        for dx in (1, 4):
            g[14][bx + dx] = "S"
            g[14][bx + dx + 1] = "S"
            g[15][bx + dx] = "k"
            g[15][bx + dx + 1] = "k"


def loco():
    g = blank()
    body(g, 1, 34, 2, 12, nose=True)
    # franja morada a lo largo y faldón
    for x in range(2, 34):
        if g[9][x] == "w":
            g[9][x] = "p"
        if g[10][x] == "w":
            g[10][x] = "B"
    # ventanas de viajeros y luna de la cabina (en la cuña)
    for x in range(4, 20):
        if x % 4 != 3:
            g[5][x] = "b"
            g[6][x] = "b"
    for y in range(4, 8):
        xe = max(x for x in range(W) if g[y][x] == "k")
        for x in range(xe - 6, xe):
            if g[y][x] == "w":
                g[y][x] = "B"
    # faro
    g[11][32] = "y"
    g[11][33] = "y"
    bogies(g, [4, 24])
    return rows_of(g)


def vagon():
    g = blank()
    body(g, 1, 34, 2, 12)
    for x in range(2, 34):
        g[9][x] = "p"
        g[10][x] = "B"
    for x in range(4, 32):
        if x % 5 != 4:
            g[5][x] = "b"
            g[6][x] = "b"
    # puertas
    for y in range(4, 9):
        g[y][3] = "S"
        g[y][32] = "S"
    # fuelle de unión a la izquierda
    for y in range(4, 10):
        g[y][0] = "S"
    bogies(g, [4, 26])
    return rows_of(g)


def recolor(rows, mapping):
    return ["".join(mapping.get(ch, ch) for ch in r) for r in rows]


GOLD = {"w": "y", "p": "r", "B": "Y", "b": "w"}

TRAVIESA = ["kkkk"] + ["knnk"] * 18 + ["kkkk"]


def explosion():
    """4 fotogramas de 32x32: destello, bola de fuego con chispas, fuego y humo."""
    rnd = random.Random(7)
    img = Image.new("RGBA", (32 * 4, 32), (0, 0, 0, 0))
    cols = [hexc("ffffff"), hexc("fff4a0"), hexc("f2c230"), hexc("f08030"), hexc("d03040"),
            hexc("5a4a50"), hexc("3a3038")]
    specs = [  # (radio, [(fracción de radio, color)...], chispas)
        (6, [(0.6, 0), (1.0, 1)], 6),
        (11, [(0.35, 1), (0.65, 2), (1.0, 3)], 12),
        (14, [(0.3, 2), (0.6, 3), (0.85, 4), (1.0, 5)], 10),
        (15, [(0.5, 5), (1.0, 6)], 4),
    ]
    for f, (r, rings, sparks) in enumerate(specs):
        ox = f * 32
        for y in range(32):
            for x in range(32):
                dx, dy = x - 15.5, y - 15.5
                # borde irregular (pixelado, no un círculo perfecto)
                wob = 1.0 + 0.18 * math.sin(math.atan2(dy, dx) * 5 + f)
                d = math.hypot(dx, dy) / (r * wob)
                if d > 1.0:
                    continue
                if f == 3 and rnd.random() < 0.25:
                    continue  # el humo se deshace
                for frac, ci in rings:
                    if d <= frac:
                        img.putpixel((ox + x, y), cols[ci])
                        break
        for _ in range(sparks):
            a = rnd.random() * math.tau
            rr = r + rnd.randint(1, 4)
            x, y = int(15.5 + math.cos(a) * rr), int(15.5 + math.sin(a) * rr)
            if 0 <= x < 32 and 0 <= y < 32:
                img.putpixel((ox + x, y), cols[1] if f < 2 else cols[2])
    return img


def main():
    out = os.path.join(ASSETS, "sprites", "weapons")
    lo, va = loco(), vagon()
    sprites = {
        "tren_loco": lo, "tren_vagon": va,
        "tren_loco_oro": recolor(lo, GOLD), "tren_vagon_oro": recolor(va, GOLD),
        "traviesa": TRAVIESA,
    }
    for name, rows in sprites.items():
        w = max(len(r) for r in rows)
        chars_art([r.ljust(w, ".") for r in rows]).save(os.path.join(out, f"{name}.png"))
    explosion().save(os.path.join(out, "tren_boom.png"))
    print("trenes:", len(sprites) + 1, "sprites")


if __name__ == "__main__":
    PAL.setdefault("n", hexc("8a5a3a"))
    main()
