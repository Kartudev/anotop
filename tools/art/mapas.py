#!/usr/bin/env python3
"""Arte pixel de los mapas 2 y 3 y de la meta-progresión (lo llama generate.py; también va solo).

- Mapa 2, «Campaña» (pabellón de mitin): parqué en mosaico 64x64 con confeti; atril, globos, sillas plegables, altavoz, pancartas y furgoneta electoral.
- Mapa 3, «La Moncloa» (jardines de palacio): césped con losas y flores; setos,
  fuente, columnas, macetones, coche oficial y farol.
- Sprites de campo de los enemigos nuevos (influencer, asesor, fontanero, gurú
  demoscópico, el inquilino): reutilizan los retratos que ya había.
- La comisión (objeto del mapa que sueltan los jefes) e icono 9x9 de recuperación (el de suerte lo hace survivors.py).

Arquetipos caricaturescos sin parecido buscado con personas, partidos o lugares reales
(los carteles llevan siglas inventadas).
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from generate import prop_outline, ASSETS, OUTLINE, Canvas, hexc, icon, shade  # noqa: E402
from survivors import chars_art, field_sprite  # noqa: E402

# enemigos nuevos (pistas de vestuario para el chibi de 16x24)
FIELD_ENEMIES = {
    "influencer": dict(skin="tan", hair="bob_side", hair_color="e070b0", suit="40c0c0", shirt="ffffff",
                       mouth="smile", lipstick=True, acc=["phone"]),
    "asesor": dict(skin="light", hair="slick", hair_color="d0b070", suit="5a5a64", tie="202028", acc=["thin_glasses"]),
    "fontanero": dict(skin="light", hair="slick_back", hair_color="1a1a1a", suit="18181e", tie="18181e",
                      shirt="d0d0d8", acc=["glasses"]),
    "guru_demoscopico": dict(skin="pale", hair="receding", hair_color="e8e8f0", suit="38304a", shirt="f0e8d0",
                             tie="c03030", raised_brow=True, acc=["glasses"]),
    "inquilino": dict(skin="tan", hair="slick", hair_color="303038", suit="141428", tie="f2c230", shirt="f0f0f0",
                      raised_brow=True, mouth="big_smile"),
}

PICKUPS = {
    # comisión: saca de dinero con lazo dorado
    "comision": ["...kkk...", "..kyYyk..", "...kyk...", "..kkkkk..", ".kyyyyyk.", "kyywwyyyk", "kyywkkyyk",
                 "kyyykwyyk", "kyywwyyyk", ".kyyyyyk.", "..kkkkk.."],
}
ICONS9 = {
    "recovery": ["...kkk...", "...krk...", ".kkkrkkk.", ".krrrrrk.", ".kkkrkkk.", "...krk...", "...kkk...",
                 ".kwwwwwk.", "..kkkkk.."],
}


# ---------------------------------------------------------------------------
# Mapa 2: Campaña (pabellón de mitin)
# ---------------------------------------------------------------------------

def parquet_tile():
    """Parqué de polideportivo 64x64 (tablas desfasadas) con confeti del mitin."""
    base = hexc("b07a44")
    c = Canvas(64, 64, base)
    rnd = random.Random(11)
    for y in range(0, 64, 4):
        off = (y // 4) % 4 * 6
        for x in range(-24 + off, 64, 24):
            tone = shade(base, rnd.choice([0.9, 0.96, 1.0, 1.05]))
            c.rect(max(0, x), y, min(63, x + 22), y + 2, tone)
        c.line(0, y + 3, 63, y + 3, shade(base, 0.78))
    # confeti
    for _ in range(14):
        x, y = rnd.randrange(64), rnd.randrange(64)
        c.px(x, y, hexc(rnd.choice(["d03040", "f2c230", "4a8ae0", "50c050", "b050d0", "f0f0e8"])))
    return c


def prop_atril():
    c = Canvas(16, 22)
    wood = hexc("6a3a20")
    c.rect(3, 6, 12, 21, wood)
    c.rect(3, 6, 12, 7, shade(wood, 1.3))
    c.rect(1, 3, 14, 6, shade(wood, 0.8))
    c.rect(5, 10, 10, 14, hexc("f0e8d8"))  # escudo inventado
    c.rect(6, 11, 9, 13, hexc("c8283a"))
    c.rect(7, 0, 7, 3, hexc("2a2a34"))  # micro
    c.px(7, 0, hexc("4a4a54"))
    c.outline()
    return c


def prop_globos():
    c = Canvas(16, 30)
    cols = ["d03040", "f2c230", "4a8ae0"]
    pos = [(4, 5), (11, 4), (8, 10)]
    for (x, y), col in zip(pos, cols):
        c.line(x, y + 4, 8, 28, hexc("e0e0e0"))
    for (x, y), col in zip(pos, cols):
        c.ellipse(x, y, 3, 4, hexc(col))
        c.px(x - 1, y - 2, shade(hexc(col), 1.5))
    c.rect(6, 27, 10, 29, hexc("3a3a44"))
    c.outline()
    return c


def prop_silla():
    c = Canvas(10, 14)
    m = hexc("4a4a58")
    c.rect(1, 0, 8, 5, hexc("c8283a"))
    c.rect(1, 6, 8, 7, m)
    c.line(2, 8, 7, 13, m)
    c.line(7, 8, 2, 13, m)
    c.outline()
    return c


def prop_altavoz():
    c = Canvas(12, 20)
    b = hexc("24242c")
    c.rect(0, 0, 11, 19, b)
    c.ellipse(5, 5, 3, 3, hexc("4a4a58"))
    c.ellipse(5, 13, 4, 4, hexc("4a4a58"))
    c.px(5, 13, hexc("8a8a98"))
    c.outline()
    return c


def prop_pancarta(col, col2):
    """Pancarta entre dos palos con siglas inventadas (rayas, sin letras reales)."""
    c = Canvas(32, 24)
    pole = hexc("4a3a2a")
    c.rect(1, 0, 2, 23, pole)
    c.rect(29, 0, 30, 23, pole)
    c.rect(3, 2, 28, 12, hexc(col))
    c.rect(3, 2, 28, 3, shade(hexc(col), 1.25))
    for x in range(6, 26, 5):
        c.rect(x, 6, x + 2, 9, hexc(col2))
    c.outline()
    return c


def prop_furgoneta():
    c = Canvas(34, 20)
    body = hexc("f0e8d8")
    c.rect(1, 3, 32, 15, body)
    c.rect(24, 4, 31, 9, hexc("8ab0d0"))  # parabrisas
    c.rect(1, 10, 23, 12, hexc("c8283a"))  # franja
    c.rect(4, 0, 16, 3, hexc("2a2a34"))  # megáfono del techo
    c.rect(16, 0, 18, 2, hexc("2a2a34"))
    for x in (7, 26):
        c.ellipse(x, 16, 3, 3, hexc("1a1a20"))
        c.px(x, 16, hexc("8a8a98"))
    c.outline()
    return c


# ---------------------------------------------------------------------------
# Mapa 3: La Moncloa (jardines de palacio)
# ---------------------------------------------------------------------------

def garden_tile():
    """Césped de palacio 64x64 segado a franjas (dos tonos de 32 px), con matas y
    alguna margarita; encaja consigo mismo y no forma cuadrícula de puntos."""
    bands = [hexc("4a8a3a"), hexc("559a44")]
    c = Canvas(64, 64)
    for y in range(64):
        c.rect(0, y, 63, y, bands[(y // 32) % 2])
    rnd = random.Random(23)
    for _ in range(260):
        x, y = rnd.randrange(64), rnd.randrange(64)
        base = bands[(y // 32) % 2]
        c.px(x, y, shade(base, rnd.choice([0.84, 0.9, 1.08])))
    # matas: una «v» oscura de dos píxeles
    for _ in range(14):
        x, y = rnd.randrange(1, 63), rnd.randrange(1, 64)
        d = shade(bands[(y // 32) % 2], 0.72)
        c.px(x - 1, y - 1, d)
        c.px(x, y, d)
        c.px(x + 1, y - 1, d)
    # margaritas y algún diente de león
    for _ in range(5):
        x, y = rnd.randrange(1, 63), rnd.randrange(1, 63)
        petal = hexc(rnd.choice(["f0f0e8", "f0f0e8", "f2c230"]))
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            c.px(x + dx, y + dy, petal)
        c.px(x, y, hexc("e8a020"))
    return c


def prop_seto():
    c = Canvas(28, 14)
    g = hexc("2a6a2a")
    c.rect(1, 2, 26, 13, g)
    rnd = random.Random(3)
    for _ in range(40):
        c.px(rnd.randrange(2, 26), rnd.randrange(2, 13), shade(g, rnd.choice([0.8, 1.25])))
    c.rect(1, 2, 26, 3, shade(g, 1.3))
    c.outline()
    return c


def prop_fuente():
    c = Canvas(30, 22)
    st = hexc("b8b0a0")
    c.ellipse(14, 15, 13, 5, st)
    c.ellipse(14, 15, 11, 3, hexc("4a8ad0"))
    c.rect(13, 4, 15, 14, st)
    c.ellipse(14, 4, 4, 2, st)
    c.px(14, 1, hexc("a0d0f0"))
    c.px(13, 2, hexc("a0d0f0"))
    c.px(15, 2, hexc("a0d0f0"))
    c.px(10, 14, hexc("c0e0f8"))
    c.px(18, 16, hexc("c0e0f8"))
    c.outline()
    return c


def prop_columna():
    c = Canvas(12, 34)
    st = hexc("e0d8c8")
    c.rect(1, 0, 10, 3, st)
    c.rect(2, 4, 9, 29, st)
    for x in (4, 7):
        c.line(x, 5, x, 28, shade(st, 0.82))
    c.rect(1, 30, 10, 33, shade(st, 0.9))
    c.outline()
    return c


def prop_macetero():
    c = Canvas(14, 20)
    c.rect(3, 12, 10, 19, hexc("a05a30"))
    c.rect(2, 11, 11, 12, hexc("c07040"))
    c.ellipse(6, 6, 5, 5, hexc("3a7a2a"))
    c.ellipse(5, 4, 2, 2, hexc("5aa04a"))
    c.outline()
    return c


def prop_coche():
    c = Canvas(34, 16)
    body = hexc("1a1a22")
    c.rect(1, 5, 32, 12, body)
    c.rect(8, 1, 24, 5, body)
    c.rect(10, 2, 15, 4, hexc("6a8aa8"))
    c.rect(17, 2, 22, 4, hexc("6a8aa8"))
    c.rect(1, 6, 32, 6, shade(body, 1.8))
    c.px(32, 8, hexc("f0d070"))
    c.px(30, 1, hexc("c8283a"))  # banderín
    c.px(30, 2, hexc("f2c230"))
    for x in (7, 26):
        c.ellipse(x, 13, 2, 2, hexc("0a0a10"))
    c.outline()
    return c


def prop_farol():
    c = Canvas(10, 30)
    iron = hexc("2a2a34")
    c.rect(4, 7, 5, 27, iron)
    c.rect(2, 27, 7, 29, iron)
    c.rect(1, 1, 8, 7, iron)
    c.rect(2, 2, 7, 6, hexc("f8e090"))
    c.outline()
    return c


def main():
    fdir = os.path.join(ASSETS, "sprites", "field")
    for eid, spec in FIELD_ENEMIES.items():
        field_sprite(spec).save(os.path.join(fdir, f"{eid}.png"))
    for pid, rows in PICKUPS.items():
        chars_art(rows).save(os.path.join(ASSETS, "sprites", "pickups", f"{pid}.png"))
    for iid, rows in ICONS9.items():
        icon(rows).save(os.path.join(ASSETS, "icons", f"{iid}.png"))
    d2 = os.path.join(ASSETS, "stage", "campana")
    os.makedirs(d2, exist_ok=True)
    parquet_tile().save(os.path.join(d2, "suelo.png"))
    prop_outline(prop_atril()).save(os.path.join(d2, "atril.png"))
    prop_outline(prop_globos()).save(os.path.join(d2, "globos.png"))
    prop_outline(prop_silla()).save(os.path.join(d2, "silla.png"))
    prop_outline(prop_altavoz()).save(os.path.join(d2, "altavoz.png"))
    prop_outline(prop_pancarta("c8283a", "f0e8d8")).save(os.path.join(d2, "pancarta_roja.png"))
    prop_outline(prop_pancarta("2a5ac0", "f2c230")).save(os.path.join(d2, "pancarta_azul.png"))
    prop_outline(prop_furgoneta()).save(os.path.join(d2, "furgoneta.png"))
    d3 = os.path.join(ASSETS, "stage", "moncloa")
    os.makedirs(d3, exist_ok=True)
    garden_tile().save(os.path.join(d3, "suelo.png"))
    prop_outline(prop_seto()).save(os.path.join(d3, "seto.png"))
    prop_outline(prop_fuente()).save(os.path.join(d3, "fuente.png"))
    prop_outline(prop_columna()).save(os.path.join(d3, "columna.png"))
    prop_outline(prop_macetero()).save(os.path.join(d3, "macetero.png"))
    prop_outline(prop_coche()).save(os.path.join(d3, "coche_oficial.png"))
    prop_outline(prop_farol()).save(os.path.join(d3, "farol.png"))
    print("mapas:", len(FIELD_ENEMIES), "sprites de campo,", len(PICKUPS), "objetos,", len(ICONS9), "iconos, 2 fases")


if __name__ == "__main__":
    main()
