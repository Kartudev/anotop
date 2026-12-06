#!/usr/bin/env python3
"""Arte pixel del modo survivors (lo llama generate.py; también se puede ejecutar solo).

- Sprites de campo de personajes y enemigos: tira de 2 fotogramas de 16x24 (andar),
  mirando a la derecha (el juego voltea en horizontal) -> assets/sprites/field/
- Proyectiles e iconos de armas -> assets/sprites/weapons/
- Papeletas (gemas de experiencia) -> assets/sprites/pickups/
- Suelo en mosaico 64x64 y objetos del decorado por fase -> assets/stage/
- Iconos 9x9 de mejoras pasivas -> assets/icons/

Todo son arquetipos caricaturescos con apodos: ningún parecido buscado con personas reales.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from generate import prop_outline, ASSETS, CHARACTERS, OUTLINE, PAL, SKIN, Canvas, hexc, icon, shade  # noqa: E402

FW, FH = 16, 24  # fotograma de campo

# Pistas de vestuario de los enemigos de campo (arquetipos, sin nombres reales).
FIELD_ENEMIES = {
    "troll": dict(skin="pale", hood="2a4a2a", suit="2a4a2a", eye_color="50e070", acc=["phone"]),
    "tertuliano": dict(skin="light", hair="curly", hair_color="5a3a2a", suit="c0582a", shirt="f0e8d0",
                       acc=["mic", "glasses"]),
    "cacique": dict(skin="tan", hair="beret", hair_color="3a3a3a", suit="6a4a2a", shirt="e8dcc0", belly=True,
                    mustache=True, acc=["cigar"]),
    "baron_de_los_pactos": dict(skin="light", hair="bald_sides", hair_color="4a3a30", suit="30388a",
                                tie="f0b030", belly=True, mustache=True),
}


def chibi_frame(c, ox, spec, frame):
    """Dibuja un personaje cabezón de 16x24 en la columna ox."""
    skin = SKIN[spec.get("skin", "light")]
    skin_d = shade(skin, 0.8)
    hair = hexc(spec.get("hair_color", "2a2020"))
    suit = hexc(spec.get("suit", "283048"))
    suit_d = shade(suit, 0.72)
    shirt = hexc(spec.get("shirt", "f0f0e8"))
    style = spec.get("hair", "slick")
    belly = spec.get("belly", False)
    bob = 1 if frame == 1 else 0  # sube un píxel al dar el paso
    hood = spec.get("hood")

    # piernas
    legs = hexc("2a2430")
    if frame == 0:
        c.rect(ox + 5, 19, ox + 6, 22, legs)
        c.rect(ox + 9, 19, ox + 10, 22, legs)
        c.rect(ox + 5, 23, ox + 7, 23, OUTLINE)
        c.rect(ox + 9, 23, ox + 11, 23, OUTLINE)
    else:
        c.rect(ox + 4, 19, ox + 5, 21, legs)
        c.rect(ox + 10, 18, ox + 11, 22, legs)
        c.rect(ox + 4, 22, ox + 6, 22, OUTLINE)
        c.rect(ox + 10, 23, ox + 12, 23, OUTLINE)
    # cuerpo
    x0, x1 = (ox + 3, ox + 12) if belly else (ox + 4, ox + 11)
    c.rect(x0, 12 - bob, x1, 19 - bob, suit)
    c.rect(x1 - 1, 12 - bob, x1, 19 - bob, suit_d)
    if belly:
        c.rect(x0 + 1, 18 - bob, x1 - 1, 19 - bob, suit_d)
    if spec.get("tee"):
        c.rect(ox + 6, 12 - bob, ox + 10, 17 - bob, hexc(spec["tee"]))
        if spec.get("tee_logo"):
            c.px(ox + 8, 14 - bob, hexc("f4f0e8"))
            c.rect(ox + 7, 15 - bob, ox + 9, 15 - bob, hexc("f4f0e8"))
    elif not hood:
        c.rect(ox + 7, 12 - bob, ox + 9, 14 - bob, shirt)
    if spec.get("tie"):
        c.rect(ox + 8, 12 - bob, ox + 8, 16 - bob, hexc(spec["tie"]))
    if spec.get("pin"):
        c.px(ox + 5, 13 - bob, hexc(spec["pin"]))
    # brazo delantero (balanceo)
    ay = 14 - bob + (1 if frame == 0 else 0)
    c.rect(ox + 10, ay, ox + 11, ay + 3, suit_d)
    c.px(ox + 11, ay + 4, skin)
    # cabeza
    if hood:
        c.ellipse(ox + 8, 7 - bob, 6, 6, hexc(hood))
    c.ellipse(ox + 8, 7 - bob, 5, 5, skin)
    c.rect(ox + 11, 4 - bob, ox + 12, 10 - bob, skin_d)
    if hood:
        hc = hexc(hood)
        c.rect(ox + 3, 1 - bob, ox + 13, 3 - bob, hc)
        c.rect(ox + 3, 1 - bob, ox + 5, 11 - bob, hc)
    # pelo
    if style == "slick":
        c.rect(ox + 3, 1 - bob, ox + 12, 3 - bob, hair)
        c.rect(ox + 3, 1 - bob, ox + 4, 7 - bob, hair)
        c.px(ox + 10, 4 - bob, hair)
    elif style == "slick_back":
        c.rect(ox + 3, 1 - bob, ox + 11, 3 - bob, hair)
        c.rect(ox + 3, 1 - bob, ox + 5, 8 - bob, hair)
    elif style == "bald_sides":
        c.rect(ox + 3, 4 - bob, ox + 4, 8 - bob, hair)
        c.px(ox + 7, 2 - bob, shade(skin, 1.25))
    elif style == "receding":
        c.rect(ox + 3, 4 - bob, ox + 4, 8 - bob, hair)
        c.px(ox + 5, 4 - bob, hair)
        c.px(ox + 7, 2 - bob, shade(skin, 1.35))
        c.px(ox + 8, 2 - bob, shade(skin, 1.35))
    elif style == "bob_side":
        dk = shade(hair, 0.7)
        c.rect(ox + 3, 1 - bob, ox + 12, 2 - bob, hair)
        c.rect(ox + 3, 1 - bob, ox + 6, 12 - bob, hair)
        c.rect(ox + 7, 3 - bob, ox + 10, 3 - bob, hair)
        c.px(ox + 11, 3 - bob, hair)
        c.px(ox + 12, 4 - bob, hair)
        c.px(ox + 13, 4 - bob, hair)
        c.px(ox + 5, 12 - bob, dk)
    elif style == "curly":
        for x, y in ((4, 2), (7, 1), (10, 2), (4, 5), (12, 3)):
            c.ellipse(ox + x, y - bob, 2, 2, hair)
    elif style == "beret":
        c.rect(ox + 3, 1 - bob, ox + 12, 3 - bob, hair)
        c.px(ox + 8, 0, hair)
    elif style == "messy_bun":
        c.rect(ox + 3, 1 - bob, ox + 12, 3 - bob, hair)
        c.rect(ox + 3, 1 - bob, ox + 4, 10 - bob, hair)
        c.ellipse(ox + 5, 0 if bob == 0 else 0, 2, 2, hair)
    # ojos (mirando a la derecha)
    eye = hexc(spec.get("eye_color", "1a1420"))
    c.px(ox + 9, 6 - bob, eye)
    c.px(ox + 12, 6 - bob, eye)
    if spec.get("sleepy"):
        c.px(ox + 9, 5 - bob, skin_d)
        c.px(ox + 12, 5 - bob, skin_d)
    if spec.get("angry"):
        c.px(ox + 9, 4 - bob, OUTLINE)
        c.px(ox + 12, 4 - bob, OUTLINE)
    if spec.get("raised_brow"):
        c.px(ox + 12, 4 - bob, hair)
    # boca / barba / bigote
    if spec.get("beard"):
        bc = hexc(spec.get("beard_color", spec.get("hair_color", "3a3a3a")))
        c.rect(ox + 7, 9 - bob, ox + 12, 11 - bob, bc)
        c.px(ox + 11, 9 - bob, OUTLINE)
    elif spec.get("mustache"):
        c.rect(ox + 9, 8 - bob, ox + 12, 8 - bob, hexc(spec.get("hair_color", "3a3a3a")))
    elif spec.get("mouth") == "big_smile":
        c.rect(ox + 10, 9 - bob, ox + 11, 9 - bob, hexc("ffffff"))
        c.px(ox + 12, 8 - bob, hexc("8a3030"))
        c.px(ox + 11, 7 - bob, hexc("e89a8a"))
    else:
        c.rect(ox + 10, 9 - bob, ox + 11, 9 - bob, hexc("8a3030") if spec.get("lipstick") else OUTLINE)
    acc = spec.get("acc", [])
    if "glasses" in acc:
        c.rect(ox + 8, 6 - bob, ox + 13, 6 - bob, hexc("202028"))
        c.px(ox + 9, 6 - bob, hexc("a0d0f0"))
        c.px(ox + 12, 6 - bob, hexc("a0d0f0"))
    if "thin_glasses" in acc:
        gc = hexc("606878")
        c.px(ox + 8, 6 - bob, gc)
        c.px(ox + 10, 6 - bob, gc)
        c.px(ox + 11, 6 - bob, gc)
        c.px(ox + 13, 6 - bob, gc)
        c.px(ox + 9, 5 - bob, gc)
        c.px(ox + 12, 5 - bob, gc)
    if spec.get("worried_brow"):
        c.px(ox + 9, 4 - bob, hexc(spec.get("brow", "8a8a90")))
        c.px(ox + 12, 4 - bob, hexc(spec.get("brow", "8a8a90")))
    if spec.get("thick_brow"):
        c.rect(ox + 9, 4 - bob, ox + 10, 4 - bob, hexc(spec.get("brow", "2a1a12")))
        c.px(ox + 12, 4 - bob, hexc(spec.get("brow", "2a1a12")))
    if "rose" in acc:
        c.px(ox + 5, 12 - bob, hexc("d02a3a"))
        c.px(ox + 5, 13 - bob, hexc("3a8a3a"))
    if "cigarette" in acc or "cigar" in acc:
        c.rect(ox + 12, 9 - bob, ox + 14, 9 - bob, hexc("f0f0e8") if "cigarette" in acc else hexc("6a3a20"))
        c.px(ox + 15, 9 - bob, hexc("f08030"))
        c.px(ox + 15, 7 - bob - frame, hexc("b0b0c0"))
    if "fist" in acc:
        c.rect(ox + 11, 9 - bob, ox + 13, 11 - bob, skin)
        c.rect(ox + 11, 12 - bob, ox + 12, 13 - bob, suit_d)
    if "mic" in acc:
        c.rect(ox + 12, ay - 1, ox + 13, ay, hexc("909098"))
        c.px(ox + 12, ay + 1, OUTLINE)
    if "phone" in acc:
        c.rect(ox + 11, ay, ox + 12, ay + 2, hexc("101018"))
        c.px(ox + 12, ay, hexc("70e0a0"))


def field_sprite(spec):
    c = Canvas(FW * 2, FH)
    for f in range(2):
        chibi_frame(c, f * FW, spec, f)
    c.outline()
    return c


def char_field_spec(cid):
    s = dict(CHARACTERS[cid])
    s.setdefault("acc", [])
    if s.get("eyes") == "sleepy":
        s["sleepy"] = True
    if s.get("eyes") == "angry":
        s["angry"] = True
    return s


# ---------------------------------------------------------------------------
# Proyectiles, papeletas e iconos
# ---------------------------------------------------------------------------
PROJ = {
    # zasca: golpe en abanico (el resto de armas, en weapons.py)
    "zasca": ["..kkkkk....", ".kyyyyykk..", "kwwwwwwyyk.", ".kyyyyykk..", "..kkkkk...."],
}
PICKUPS = {
    # papeletas: 1 voto, 5 votos, 25 votos
    "voto_1": [".kkkk.", "kwwwwk", "kwsswk", "kwwwwk", "kwsswk", "kwwwwk", ".kkkk."],
    "voto_5": [".kkkk.", "kbbbbk", "kbwwbk", "kbbbbk", "kbwwbk", "kbbbbk", ".kkkk."],
    "voto_25": [".kkkk.", "kyyyyk", "kyrryk", "kyyyyk", "kyrryk", "kyyyyk", ".kkkk."],
    # café: cura (aparece al romper objetos o de premio)
    "cafe": ["..w.w..", ".kkkkk.", "kwnnnwkk", "kwnnnwk.k", "kwwwwwkk", ".kkkkk."],
}
ICONS9 = {
    "move_speed": ["....kk...", "...kbbk..", "...kbbk..", "...kbbk..", "..kbbbk..", ".kbbbbbk.", "kbbbbbbbk", "kkkkkkkkk", "........."],
    "magnet": [".kkk.kkk.", ".krk.ksk.", ".krk.ksk.", ".krk.ksk.", ".krkkksk.", ".krrrrsk.", "..krrsk..", "...kkk...", "........."],
    "cooldown": ["..kkkkk..", ".kwwwwwk.", "kwwwkwwwk", "kwwwkwwwk", "kwwwkkkwk", "kwwwwwwwk", ".kwwwwwk.", "..kkkkk..", "........."],
    "area": ["..kkkkk..", ".kpppppk.", "kpp...ppk", "kp.....pk", "kp..k..pk", "kp.....pk", "kpp...ppk", ".kpppppk.", "..kkkkk.."],
    "amount": ["...kkk...", "...kgk...", "...kgk...", "kkkkgkkkk", "kggggggk.", "kkkkgkkkk", "...kgk...", "...kgk...", "...kkk..."],
    "growth": ["....k....", "...kyk...", "kkkkykkkk", "kyyyyyyyk", ".kyyyyyk.", "..kyyyk..", ".kyykyyk.", ".kk...kk.", "........."],
    # estadísticas de las sinergias: suerte (trébol), duración (reloj de arena),
    # querella (denuncia), indignación (llama) y resurrección (corazón con flecha)
    "luck": ["..kk.kk..", ".kggkggk.", ".kgGkGgk.", "..kkgkk..", ".kgGkGgk.", ".kggkggk.", "..kkGkk..", "....Gk...", ".....k..."],
    "duration": ["kkkkkkkk.", ".kwwwwk..", "..kyyk...", "...kk....", "..kwyk...", ".kwyyyk..", "kkkkkkkk.", ".........", "........."],
    "thorns": ["kkkkkk...", "kwwwwkk..", "kwwrwwwk.", "kwwrwwwk.", "kwwrwwwk.", "kwwwwwwk.", "kwwrwwwk.", "kwwwwwwk.", "kkkkkkkk."],
    "fury": ["...k.....", "..kok....", "..korok..", ".korrok..", "korryrok.", "koryyrok.", ".koyyok..", "..kkkk...", "........."],
    # re-roll (tienda «Recuento de votos»): un dado con tres puntos
    "reroll": [".kkkkkkk.", "kwwwwwwwk", "kwrwwwwwk", "kwwwwwwwk", "kwwwrwwwk", "kwwwwwwwk", "kwwwwwrwk", "kwwwwwwwk", ".kkkkkkk."],
    "revival": [".kkk.kkk.", "krrrkrrrk", "krrrwrrrk", "krrwwwrrk", ".krrwrrk.", "..krwrk..", "...krk...", "....k....", "........."],
}


def chars_art(rows):
    w = max(len(r) for r in rows)
    c = Canvas(w, len(rows))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                c.px(x, y, PAL[ch])
    return c


# ---------------------------------------------------------------------------
# Fase 1: Las calles (suelo en mosaico y objetos del decorado)
# ---------------------------------------------------------------------------

def street_tile():
    """Adoquinado 64x64 que encaja consigo mismo en todas direcciones."""
    base = hexc("6a6070")
    c = Canvas(64, 64, base)
    rnd = random.Random(7)
    for y in range(0, 64, 8):
        off = (y // 8) % 2 * 8
        for x in range(-16 + off, 64, 16):
            tone = shade(base, rnd.choice([0.92, 1.0, 1.06, 0.96]))
            c.rect(x + 1, y + 1, x + 14, y + 6, tone)
            c.line(x + 1, y + 1, x + 14, y + 1, shade(tone, 1.12))
    for y in range(0, 64, 8):
        c.line(0, y, 63, y, shade(base, 0.7))
        off = (y // 8) % 2 * 8
        for x in range(off, 64 + 16, 16):
            c.line(x % 64, y, x % 64, y + 7, shade(base, 0.7))
    for _ in range(10):
        x, y = rnd.randrange(64), rnd.randrange(64)
        c.px(x, y, shade(base, 0.8))
    return c


def prop_farola():
    c = Canvas(12, 36)
    iron = hexc("2a2a34")
    c.rect(5, 6, 6, 33, iron)
    c.rect(3, 33, 8, 35, iron)
    c.rect(2, 2, 9, 6, iron)
    c.rect(3, 3, 8, 5, hexc("f0d070"))
    c.rect(5, 0, 6, 1, iron)
    c.outline()
    return c


def prop_banco():
    c = Canvas(24, 12)
    wood = hexc("8a5a30")
    c.rect(1, 2, 22, 3, wood)
    c.rect(1, 6, 22, 7, wood)
    c.rect(2, 8, 3, 11, hexc("2a2a34"))
    c.rect(20, 8, 21, 11, hexc("2a2a34"))
    c.outline()
    return c


def prop_urna():
    c = Canvas(14, 16)
    glass = hexc("c0d8e8")
    c.rect(1, 3, 12, 15, glass)
    c.rect(1, 3, 12, 4, hexc("f0f0f8"))
    c.rect(5, 3, 8, 3, OUTLINE)
    c.rect(3, 6, 6, 9, hexc("f0f0e8"))
    c.rect(7, 9, 10, 12, hexc("f0f0e8"))
    c.rect(1, 13, 12, 15, shade(glass, 0.8))
    c.outline()
    return c


def prop_cartel(col):
    """Cartel electoral genérico (sin caras): siglas inventadas y lema."""
    c = Canvas(18, 28)
    c.rect(8, 18, 9, 27, hexc("4a3a2a"))
    c.rect(1, 1, 16, 18, hexc("f0e8d8"))
    c.rect(1, 1, 16, 6, hexc(col))
    c.rect(3, 9, 14, 10, hexc(col))
    c.rect(3, 12, 11, 13, shade(hexc(col), 0.7))
    c.rect(3, 15, 13, 16, shade(hexc(col), 0.7))
    c.outline()
    return c


def prop_papelera():
    c = Canvas(10, 14)
    g = hexc("3a7a3a")
    c.rect(1, 2, 8, 13, g)
    c.rect(1, 2, 8, 3, shade(g, 1.2))
    c.rect(3, 0, 6, 1, hexc("f0f0e8"))
    c.outline()
    return c


def main():
    fdir = os.path.join(ASSETS, "sprites", "field")
    for cid in CHARACTERS:
        field_sprite(char_field_spec(cid)).save(os.path.join(fdir, f"{cid}.png"))
        # busto de 14x14 (primer fotograma) para los logros del candidato
        from PIL import Image
        Image.open(os.path.join(fdir, f"{cid}.png")).crop((1, 0, 15, 14)).save(
            os.path.join(ASSETS, "icons", f"cand_{cid}.png"))
    for eid, spec in FIELD_ENEMIES.items():
        field_sprite(spec).save(os.path.join(fdir, f"{eid}.png"))
    for pid, rows in PROJ.items():
        chars_art(rows).save(os.path.join(ASSETS, "sprites", "weapons", f"{pid}.png"))
    for pid, rows in PICKUPS.items():
        chars_art(rows).save(os.path.join(ASSETS, "sprites", "pickups", f"{pid}.png"))
    for iid, rows in ICONS9.items():
        icon(rows).save(os.path.join(ASSETS, "icons", f"{iid}.png"))
    sdir = os.path.join(ASSETS, "stage", "calles")
    street_tile().save(os.path.join(sdir, "suelo.png"))
    prop_outline(prop_farola()).save(os.path.join(sdir, "farola.png"))
    prop_outline(prop_banco()).save(os.path.join(sdir, "banco.png"))
    prop_outline(prop_urna()).save(os.path.join(sdir, "urna.png"))
    prop_outline(prop_cartel("c8283a")).save(os.path.join(sdir, "cartel_rojo.png"))
    prop_outline(prop_cartel("2a5ac0")).save(os.path.join(sdir, "cartel_azul.png"))
    prop_outline(prop_cartel("6a2a7a")).save(os.path.join(sdir, "cartel_morado.png"))
    prop_outline(prop_papelera()).save(os.path.join(sdir, "papelera.png"))
    print("survivors:", len(CHARACTERS) + len(FIELD_ENEMIES), "sprites de campo,", len(PROJ), "proyectiles,",
          len(PICKUPS), "objetos,", len(ICONS9), "iconos, 1 fase")


if __name__ == "__main__":
    main()
