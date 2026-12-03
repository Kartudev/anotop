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

EXTRA = {"e": hexc("e8c09a"), "m": hexc("e05a8a"), "c": hexc("60d0e0"), "t": hexc("5a3a1a")}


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
PLANEADORA = ["....kkk.....", "...kSSSk....", "kkkkkkkkkkk.", "kssssssssssk", ".kkkkkkkkkk."]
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
PATRIOTA = ["..kkkk..", ".kbgbbk.", "kbggbgbk", "kbbgggbk", "kgbbgbbk", "kbbbgbbk", ".kbbbbk.", "..kkkk.."]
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
    "yate": YATE, "yate_oro": recolor(YATE, {"w": "y", "b": "Y"}), "planeadora": PLANEADORA, "fardo": FARDO,
    "mayoria": RAYO, "mayoria_oro": RAYO2, "interrogante": INTERROGANTE, "camara": CAMARA,
    "lista": LISTA, "gaviota": GAVIOTA,
    # Sanvago Abrahamscal
    "caballo": CABALLO, "caballo_oro": recolor(CABALLO, {"n": "y"}), "caballero": JINETE + CABALLO,
    "bandera": BANDERA, "toro": recolor(TORO, {"S": "n"}), "toro_oro": recolor(TORO, {"S": "y", "w": "r"}),
    "chiringuito": CHIRINGUITO, "sello": SELLO,
    "gorra": GORRA, "gorra_oro": recolor(GORRA, {"r": "y", "w": "r"}), "patriota": PATRIOTA, "apoyo": APOYO,
    "nomina": NOMINA,
    # Fumada Colgau
    "superilla": SUPERILLA, "maceton": MACETON, "megafono_verde": MEGAFONO, "zbe": ZBE,
    "marea_violeta": recolor(MAREA, {"g": "p", "w": "m"}), "superilla_total": SUPERILLA_TOTAL,
    "pancarta": PANCARTA, "pancarta_oro": recolor(PANCARTA, {"g": "y", "G": "Y", "n": "Y"}), "todes": TODES,
    "cadena_humana": CADENA, "abeja": ABEJA,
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
    print("armas:", len(WEAPONS), "sprites")


if __name__ == "__main__":
    main()
