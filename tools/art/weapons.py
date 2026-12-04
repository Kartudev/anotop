#!/usr/bin/env python3
"""Proyectiles e iconos de las armas comunes y de las de cada personaje, sus fusiones
y sus ultra fusiones (lo llama generate.py; también se puede ejecutar solo) -> assets/sprites/weapons/

Mismo sistema que survivors.PROJ: filas de caracteres con la paleta PAL de generate.py
(k contorno, w blanco, r/R rojo, y/Y amarillo, b/B azul, g/G verde, s/S gris,
p morado, o naranja, n marrón) más unos pocos colores propios (EXTRA).
Las filas cortas se rellenan con transparente por la derecha.
Los proyectiles que van en una dirección (trenes, caballos, avión) miran a la derecha.
Objetos y símbolos: ningún parecido con personas reales.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from generate import ASSETS, PAL, hexc  # noqa: E402
from survivors import chars_art  # noqa: E402

EXTRA = {"e": hexc("e8c09a"), "m": hexc("e05a8a"), "c": hexc("60d0e0"), "t": hexc("5a3a1a"),
         "i": hexc("1a4fc8"), "h": hexc("ffd860"), "H": hexc("d89020")}


def recolor(rows, mapping):
    return ["".join(mapping.get(ch, ch) for ch in r) for r in rows]


GOLD = {"w": "y", "s": "y", "S": "Y", "n": "y", "b": "Y", "r": "Y", "B": "Y", "g": "y", "G": "Y", "t": "Y"}

# --- Perro Farsez
CARTA = ["kkkkkkkkk", "kwkwwwkwk", "kwwkwkwwk", "kwwwrwwwk", "kwwwwwwwk", "kkkkkkkkk"]
TREN = ["..kkkkkkkkkkk...", ".kwwwwwwwwwwwkk.", "kwbwbwbwbwbwwwwk", "kwwwwwwwwwwwwwwk", "kppppppppppppppk",
        ".kkkkkkkkkkkkkk.", "..kSk.kSk.kSk..."]
LIBRO = ["kkkkkkkk", "krrrrrwk", "kryyyrwk", "krrrrrwk", "kryyrrwk", "krrrrrwk", "krrrrrwk", "kkkkkkkk"]
CAMBIO = [".kkkkk...", "kyyyyyk..", "kykkkyyk.", "kyk..kyk.", "kyk.kyyyk", "kyk..kyk.", "kyk...k..", "kkk......"]
FALCON = ["....kk..........", "....kwk.........", "....kwwk........", ".kkkkkkkkkkkkk..", "kwwwbbbbbbbbwwkk",
          ".kkwwwwwwwwwwwwk", "...kkkkwwkkkkkk.", ".......kwk......", ".......kk......."]
PAQUETE = ["..kk..", ".kssk.", "kSSSSk", "kSrrSk", "kSSSSk", ".kkkk."]
MURO = ["kkkkkkkkk", "knnnknnnk", "kkkkkkkkk", "knnknnnnk", "kkkkkkkkk", "knnnknnnk", "kkkkkkkkk"]
FANGO = ["..kkkkk...", ".kkntkkkk.", "kktttttnkk", "kntttttttk", ".kttttttk.", "..kk..kk..", "..k....k.."]
GEOMETRIA = ["....k....", "...krk...", "..krkbk..", ".krk.kbk.", "krk...kbk", "kkkkkkkkk"]

# --- Almendro Truñez Frijol
YATE = [".....k........", ".....kk.......", "....kkkkk.....", "..kkwbwbwkk...", "kkwwwwwwwwwwkk", ".kwwwwwwwwwwk.",
        "..kbbbbbbbbk..", "...kkkkkkkk..."]
# El yate de un amigo (cruza y persigue; mira a la derecha): casco blanco con franja
# azul, cabina con cristales oscuros, antena y banderín en la popa.
YATE_AMIGO = ["............k.........", "...........kk.........", ".kk....kkkkkkkkk......",
              ".krk..kwiwiwiwiwk.....", ".kk.kkkwwwwwwwwwkkk...", "..kkwwwiiwiiwiiwwwwkk.",
              ".kwwwwwwwwwwwwwwwwwwwwk", "..kbbbbbbbbbbbbbbbbbbk.", "...kwwwwwwwwwwwwwwwkk..",
              "....kkkkkkkkkkkkkkkk..."]
# Préstame tu voto: sobre de papeleta con la solapa azul y una etiqueta de «préstamo».
VOTO_PRESTADO = ["kkkkkkkkk", "kwbwwwbwk", "kwwbwbwwk", "kwwwbwwwk", "kwwwwwwhk", "kwwwwwhHk", "kkkkkkkkk"]
FARDO = ["kkkkkkkk", "knnnsnnk", "knnnsnnk", "kssssssk", "knnnsnnk", "knnnsnnk", "kkkkkkkk"]
RAYO = ["....kk...", "...kyk...", "..kyk....", ".kyyyyk..", "....kyk..", "...kyk...", "..kyk....", "..kk....."]
RAYO2 = ["..kk..kk.", ".kyk.kyk.", "kyk.kyk..", "kyyykyyyk", "..kyk.kyk", ".kyk.kyk.", ".kk..kk.."]
INTERROGANTE = [".kkkkk.", "kwwwwwk", "kwkkkwk", "..kkwwk", "..kwwk.", "..kwk..", "..kkk..", "..kwk..", "..kkk.."]
LISTA = ["kkkkkkkk", "kwwwwwwk", "kbbwsssk", "kwwwwwwk", "kwwwsssk", "kwwwwwwk", "kwwwsssk", "kkkkkkkk"]
GAVIOTA = ["kk.......kk", "kwkk...kkwk", ".kwwkkkwwk.", "..kkwywkk..", "....kkk...."]
CAMARA = ["..kkk....", "kkkwkkkkk", "kSSSSSSSk", "kSSkkkSSk", "kSSkbkSSk", "kSSkkkSSk", "kSSSSSSSk", "kkkkkkkkk"]

# --- Sanvago Abrahamscal
CABALLO = ["..........kk..", ".........knnk.", "........knnnnk", "........knnkkk", "..kkkkkkknnk..",
           ".knnnnnnnnnk..", "knnnnnnnnnnk..", "knknnnnnnnk...", "k.knkk.knk....", "..kk.k.kk.k...",
           "..k..k.k..k..."]
JINETE = ["....kk........", "...kggk.......", "...kggkk......", "..kgggggk.....", "..kgggk......."]
BANDERA = ["kkkkkkkk.", "krrrrrrrk", "kyyyyyyyk", "kyyyyyyyk", "krrrrrrrk", "kkkkkkkkk", "k........",
           "k........", "k........"]
TORO = [".........w.w", "........kkkk", "..kkkkkkkSSk", ".kSSSSSSSSk.", "kSSSSSSSSSk.", "k.kSSSSSSk..",
        "..kSk.kSk...", "..kk..kk...."]
CHIRINGUITO = ["kkkkkkkkkk", "krwrwrwrwk", "kkkkkkkkkk", ".kn....nk.", ".kn....nk.", ".knnnnnnk.", ".kyyyyyyk.",
               ".knnnnnnk.", ".kkkkkkkk."]
GORRA = ["..kkkkk....", ".krrrrrk...", "krrwrrrrk..", "krrrrrrrkkk", "kkkkkkkrrrk", ".......kkk."]


def hexagram(size=15):
    """Estrella de seis puntas en azul sobre blanco (icono de la Bendición): dos
    triángulos rasterizados, trazo azul, relleno blanco y contorno de tinta."""
    import math
    c = (size - 1) / 2.0
    r = c - 0.3
    tri = []
    for flip in (0, 1):
        tri.append([(c + r * math.cos(-math.pi / 2 + flip * math.pi + k * 2 * math.pi / 3),
                     c + r * math.sin(-math.pi / 2 + flip * math.pi + k * 2 * math.pi / 3)) for k in range(3)])

    def seg_d(px, py, a, b):
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
        return math.hypot(px - ax - t * dx, py - ay - t * dy)

    def inside(px, py, t):
        s = []
        for k in range(3):
            (ax, ay), (bx, by) = t[k], t[(k + 1) % 3]
            s.append((bx - ax) * (py - ay) - (by - ay) * (px - ax))
        return all(v >= 0 for v in s) or all(v <= 0 for v in s)

    grid = [["." for _ in range(size)] for _ in range(size)]
    for y in range(size):
        for x in range(size):
            d = min(seg_d(x, y, t[k], t[(k + 1) % 3]) for t in tri for k in range(3))
            if d < 0.55:
                grid[y][x] = "i"
            elif any(inside(x, y, t) for t in tri):
                grid[y][x] = "w"
    out = [row[:] for row in grid]
    for y in range(size):
        for x in range(size):
            if grid[y][x] == "." and any(0 <= y + dy < size and 0 <= x + dx < size and grid[y + dy][x + dx] != "."
                                         for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = "k"
    return ["".join(r) for r in out]


# Icono de 13 px dibujado a mano (a la escala de los demás iconos: x2 en las
# fichas cabe en su marco); hexagram() queda para estrellas más grandes.
ESTRELLA = ["......k......",
            ".....kik.....",
            "....kiwik....",
            ".kkkiwwwikkk.",
            "kiiiiiiiiiiik",
            ".kiwwwwwwwik.",
            "..kiwwwwwik..",
            ".kiwwwwwwwik.",
            "kiiiiiiiiiiik",
            ".kkkiwwwikkk.",
            "....kiwik....",
            ".....kik.....",
            "......k......"]
APOYO = ["...kk...", "..kek...", "..kek...", "kkkeekkk", "kbkeeeek", "kbkeeeek", "kbkeeeek", "kbkkkkk.", "kkk....."]
NOMINA = ["kkkkkkk", "kwwwwwk", "kwsssgk", "kwwwwwk", "kwsssgk", "kwwwwwk", "kkkkkkk"]
SELLO = ["...kkk...", "...knk...", "...knk...", "..kkkkk..", ".knnnnnk.", "kkkkkkkkk", "krrrrrrrk", "kkkkkkkkk"]

# --- Fumada Colgau
PANCARTA = ["kkkkkkkkkk", "kggggggggk", "kgwwgwwggk", "kgggggggGk", "kgwwwgwwgk", "kggggggggk", "kkkkkkkkkk",
            "....kn....", "....kn....", "....kk...."]
TODES = [".kkkkkkk.", "kwwwwwwwk", "kwwkkkwwk", "kwkwwwkwk", "kwkkkkkwk", "kwkwwwwwk", "kwwkkkwwk", ".kkkkkkk.",
         "..kk.....", "..k......"]
CADENA = [".kkk..kkk..", "kgggkkgggk.", "kgkkgkgkkgk", "kgk.kgk.kgk", "kgkkgkgkkgk", ".kgggkkgggk", "..kkk..kkk."]
ABEJA = ["...kkk.kkk..", "..kwwwkwwwk.", "...kwwkwwk..", ".kkkkkkkkkk.", "kyykyykyykkk", "kyykyykyykwk",
         ".kkkkkkkkkk."]
MINI_ABEJA = [".kk...", "kwwkk.", "kykyyk", ".kkkk."]
# Celda del panal (hexágono plano de 12x10): encaja en columnas cada 9 px y filas
# cada 9 px, las impares bajadas 4 o 5 px (World/WorldView: la colmena).
CELDA = ["...kkkkkk...", "..kHhhhhhk..", ".kHhwhhhhyk.", "kHhwhhhhhyHk", "kHhhhhyyyyHk", "kHhhyyyyyyHk",
         "kHhyyyyyyHHk", ".kHyyyyyHHk.", "..kHHHHHHk..", "...kkkkkk..."]

# --- Comunes
COMISION = ["..kkkk...", ".kwccwk..", "kwcccck..", "kwcccck..", ".kwccwk..", "..kkkkk..", "......kk.", ".......kk"]
HUMO = ["...kkk....", "..ksssk...", ".ksssssk..", "ksssssssk.", "ksssssssskk", ".kssssssssk", "..kkkkkkkk."]
SUPERILLA = [".........", ".yy...bb.", ".yy...bb.", ".........", "....gg...", "....gg...", ".........",
             ".mm...yy.", ".mm...yy."]
MACETON = ["..g.g.g..", ".gGgGgGg.", "kkkkkkkkk", "ksssssssk", "kssSsSssk", "ksssssssk", ".kkkkkkk."]
MEGAFONO = ["......kk.", ".....kgk.", "kkkkkggk.", "kwwwgggk.", "kwwwgggk.", "kkkkkggk.", ".....kgk.", "......kk."]
PUNO = ["..kkkk..", ".keeeek.", "keekeekk", "keeeeeek", ".keeeek.", "..kook..", "..kook..", "..kook.."]
MALETA = ["..kkkk..", "..k..k..", "kkkkkkkk", "kbbbbbbk", "kbwbbwbk", "kbbbbbbk", "kbwbbwbk", "kbbbbbbk", "kkkkkkkk",
          ".k....k."]
ZBE = ["..kkkkk..", ".krrrrrk.", "krrgggrrk", "krgggggrk", "krgwgwgrk", "krgggggrk", "krrgggrrk", ".krrrrrk.",
       "..kkkkk.."]
MAREA = ["...kkk...", "..kgggk..", ".kggwggk.", "kgggggggk", "kgkgkgkgk", "kkkkkkkkk"]
SUPERILLA_TOTAL = ["kkkkkkkkkkk", "kyy.bb.ggyk", "kyy.bb.gg.k", "k.........k", "kmm.yy.bbmk", "kmm.yy.bb.k",
                   "k.........k", "kgg.mm.yygk", "kgg.mm.yy.k", "kkkkkkkkkkk"]

# --- Arsenal de mecánicas únicas (armas nuevas y las que cambiaron de mecánica)
BULO = [".kkkkkkk.", "kwwwwwwwk", "kwwwrwwwk", "kwwwrwwwk", "kwwwwwwwk", "kwwwrwwwk", ".kkkkwkkk", "....kwk..",
        "....kk..."]
ENCUESTA = ["..kkkkk..", ".kbbbrrk.", "kbbbbrrrk", "kbbbbrrrk", "kbbbkkkkk", "kbbbyyyyk", ".kbbyyyk.", "..kkkkk.."]
PUERTAS = ["..kkkkk..", ".kcckcck.", "kcccwccck", "kccckccck", "kkkkkkkkk", "kccckccck", "kcccwccck", ".kcckcck.",
           "..kkkkk.."]
REENVIADO = [".kk...kk...", ".kwk..kwk..", "..kwk..kwk.", "...kwk..kwk", "..kwk..kwk.", ".kwk..kwk..", ".kk...kk..."]
SILLON = [".kkkkkkk.", "krrrrrrrk", "krRRRRRrk", "krRRRRRrk", "kkkkkkkkk", "krrrrrrrk", "kkkkkkkkk", ".kn...nk."]
COLCHON = [".kkkkkkkkkkkk.", "kwbwwbwwbwwbwk", "kwwwwwwwwwwwwk", "kwbwwbwwbwwbwk", ".kkkkkkkkkkkk.",
           ".kn........nk."]
MONEDA = ["..kkkkk..", ".kbbbwwk.", "kbbbbwwwk", "kbbkbwkwk", "kbbbbwwwk", ".kbbbwwk.", "..kkkkk.."]
NI_SI_NI_NO = ["..kkkkk..", ".kmmmwwk.", "kmmkmwwwk", "kmkmkwkwk", "kmmmmwkwk", ".kmmmwwk.", "..kkkkk.."]
MOTOSIERRA = [".kkkk...........", "kooook.kkkkkkk..", "koooookksssssskk", "kooooooksSsSsSsk",
              "koooookksssssskk", ".kkkkk..kkkkkkk."]
COHETE = ["..kk.......", ".kyrkkkkk..", "kyrrwwwwwk.", "kyrrwbbwwwk", "kyrrwwwwwk.", ".kyrkkkkk..", "..kk......."]
PENA = ["...kkkk...", "..ksssSk..", ".kssssSSk.", "kssSssSSSk", "ksssssSSSk", ".kkkkkkkk."]
MESA = ["..kkkk......", ".krrrwk.....", ".krrrwk.....", "kkkkkkkkkkkk", "knnnnnnnnnnk", "kkkkkkkkkkkk",
        ".kn......nk.", ".kn......nk.", ".kk......kk."]
LOCAL = ["kkkkkkkkkkkk", "kgwgwgwgwgwk", "kkkkkkkkkkkk", ".kwwwwwwwwk.", ".kwccwwnnwk.", ".kwccwwnnwk.",
         ".kwwwwwnnwk.", ".kkkkkkkkkk."]

WEAPONS = {
    # Perro Farsez
    "carta": CARTA, "carta_oro": recolor(CARTA, GOLD | {"r": "r"}),
    "tren": TREN, "tren_oro": recolor(TREN, {"w": "y", "b": "w", "p": "Y"}),
    "libro": LIBRO, "veleta": CAMBIO, "muro": MURO, "muro_oro": recolor(MURO, {"n": "y"}), "fango": FANGO,
    "falcon": FALCON, "paquete": PAQUETE, "geometria": GEOMETRIA,
    # Almendro Truñez Frijol
    "yate": YATE, "yate_oro": recolor(YATE, {"w": "y", "b": "Y"}), "yate_amigo": YATE_AMIGO, "voto_prestado": VOTO_PRESTADO, "fardo": FARDO,
    "mayoria": RAYO, "mayoria_oro": RAYO2, "interrogante": INTERROGANTE, "camara": CAMARA,
    "lista": LISTA, "gaviota": GAVIOTA,
    # Sanvago Abrahamscal
    "caballo": CABALLO, "caballo_oro": recolor(CABALLO, {"n": "y"}), "caballero": JINETE + CABALLO,
    "bandera": BANDERA, "toro": recolor(TORO, {"S": "n"}), "toro_oro": recolor(TORO, {"S": "y", "w": "r"}),
    "chiringuito": CHIRINGUITO, "sello": SELLO,
    "gorra": GORRA, "gorra_oro": recolor(GORRA, {"r": "y", "w": "r"}), "estrella": ESTRELLA, "apoyo": APOYO,
    "nomina": NOMINA,
    # Fumada Colgau
    "superilla": SUPERILLA, "maceton": MACETON, "megafono_verde": MEGAFONO, "zbe": ZBE,
    "marea_violeta": recolor(MAREA, {"g": "p", "w": "m"}), "superilla_total": SUPERILLA_TOTAL,
    "pancarta": PANCARTA, "pancarta_oro": recolor(PANCARTA, {"g": "y", "G": "Y", "n": "Y"}), "todes": TODES,
    "cadena_humana": CADENA, "abeja": ABEJA, "panal_celda": CELDA,
    # Comunes (sin dueño): las que eran de alguien conservan su dibujo
    "humo": HUMO, "escrache": PUNO, "maleta": MALETA, "maleta_oro": recolor(MALETA, {"b": "y"}),
    "comision": COMISION,
    # Arsenal de mecánicas únicas
    "bulo": BULO, "encuesta": ENCUESTA, "puertas": PUERTAS, "reenviado": REENVIADO, "sillon": SILLON,
    "colchon": COLCHON, "depende": MONEDA, "ni_si_ni_no": NI_SI_NI_NO, "motosierra": MOTOSIERRA,
    "cohete": COHETE, "pena": PENA, "mesa": MESA, "local": LOCAL,
}


def main():
    PAL.update(EXTRA)
    out = os.path.join(ASSETS, "sprites", "weapons")
    for wid, rows in WEAPONS.items():
        w = max(len(r) for r in rows)
        chars_art([r.ljust(w, ".") for r in rows]).save(os.path.join(out, f"{wid}.png"))
    panal_icon().save(os.path.join(out, "panal.png"))
    print("armas:", len(WEAPONS) + 1, "sprites")


def panal_icon():
    """Icono de La colmena del barrio: una celda del panal con una abeja encima
    (13x13, a la escala de los demás iconos)."""
    from PIL import Image
    cell = chars_art(CELDA).img
    bee = chars_art(MINI_ABEJA).img
    img = Image.new("RGBA", (13, 13), (0, 0, 0, 0))
    img.alpha_composite(cell, (0, 3))
    img.alpha_composite(bee, (7, 0))
    return img


if __name__ == "__main__":
    main()
