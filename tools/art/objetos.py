#!/usr/bin/env python3
"""Arte pixel de los objetos del mapa del modo survivors (lo llama generate.py;
también se puede ejecutar solo).

- Objetos que se recogen (folleto, tortilla, moción, jornada de reflexión,
  aforamiento, sobre, puerta giratoria, la urna del escrutinio y los de las
  sinergias: decreto ley, subidón, coche blindado, cordón sanitario, traca,
  fondos europeos y décimo)
  -> assets/sprites/pickups/
- Rompible de la fase (saca del voto por correo): tira de 2 fotogramas de 16x16
  -> assets/sprites/field/saca_de_correos.png

Objetos genéricos y caricaturescos: ni logotipos ni siglas reales.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from generate import ASSETS, OUTLINE, Canvas, hexc, shade  # noqa: E402

W = hexc("f0f0e8")
GOLD = hexc("f2c230")
GOLD_D = hexc("b08010")
RED = hexc("d03040")
RED_D = hexc("8a1a2a")
BLUE = hexc("4a8ae0")
BLUE_D = hexc("2a4a8a")
GREY = hexc("b0b0c0")
GREY_D = hexc("6a6a7a")


def folleto():
    """Tríptico de propaganda: tres caras de colores y una sonrisa."""
    c = Canvas(14, 12)
    c.rect(1, 2, 4, 10, W)
    c.rect(5, 1, 8, 9, shade(W, 0.92))
    c.rect(9, 2, 12, 10, W)
    c.rect(1, 2, 4, 4, RED)
    c.rect(5, 1, 8, 3, GOLD)
    c.rect(9, 2, 12, 4, BLUE)
    # cara sonriente en el centro
    c.px(6, 5, OUTLINE)
    c.px(7, 5, OUTLINE)
    c.px(5, 7, OUTLINE)
    c.rect(6, 8, 7, 8, OUTLINE)
    c.px(8, 7, OUTLINE)
    # renglones
    c.rect(2, 6, 3, 6, GREY_D)
    c.rect(2, 8, 3, 8, GREY_D)
    c.rect(10, 6, 11, 6, GREY_D)
    c.rect(10, 8, 11, 8, GREY_D)
    c.outline()
    return c


def tortilla():
    """Pincho de tortilla con palillo."""
    c = Canvas(13, 12)
    egg = hexc("f6d860")
    crust = hexc("c88a30")
    for y in range(4, 10):
        c.rect(1, y, 1 + (y - 4) * 2, y, egg)
    c.rect(1, 10, 11, 10, crust)
    c.line(1, 4, 11, 9, crust)
    c.px(4, 7, hexc("fff0a0"))
    c.px(3, 9, shade(egg, 0.85))
    c.px(7, 9, shade(egg, 0.85))
    # palillo
    c.line(3, 2, 3, 6, hexc("e8c890"))
    c.outline()
    return c


def mocion():
    """Documento de moción con sello de lacre."""
    c = Canvas(12, 14)
    c.rect(1, 1, 9, 12, W)
    c.rect(8, 1, 9, 2, GREY)
    for y in (3, 5, 7):
        c.rect(2, y, 7, y, GREY_D)
    c.rect(2, 9, 4, 9, GREY_D)
    c.ellipse(8, 10, 2.5, 2.5, RED)
    c.px(8, 10, RED_D)
    c.px(7, 9, hexc("f07080"))
    c.outline()
    return c


def reflexion():
    """Calendario de mesa con «Zz»: la jornada de reflexión."""
    c = Canvas(13, 13)
    c.rect(1, 2, 11, 11, W)
    c.rect(1, 2, 11, 4, RED)
    c.rect(3, 0, 3, 3, GREY_D)
    c.rect(9, 0, 9, 3, GREY_D)
    # Z grande
    c.rect(3, 6, 7, 6, BLUE_D)
    c.line(7, 6, 3, 10, BLUE_D)
    c.rect(3, 10, 7, 10, BLUE_D)
    # z pequeña
    c.rect(8, 7, 10, 7, BLUE)
    c.px(9, 8, BLUE)
    c.rect(8, 9, 10, 9, BLUE)
    c.outline()
    return c


def aforamiento():
    """Credencial dorada en forma de escudo."""
    c = Canvas(12, 13)
    c.rect(1, 1, 9, 6, GOLD)
    for y in range(7, 11):
        k = y - 6
        c.rect(1 + k, y, 9 - k, y, GOLD)
    c.rect(1, 1, 9, 1, hexc("fff0a0"))
    c.rect(9, 2, 9, 6, GOLD_D)
    # estrella azul
    c.rect(4, 4, 6, 6, BLUE)
    c.px(5, 3, BLUE)
    c.px(3, 5, BLUE)
    c.px(7, 5, BLUE)
    c.px(5, 7, BLUE)
    c.px(5, 5, W)
    c.outline()
    return c


def sobre():
    """Sobre marrón con una B."""
    c = Canvas(14, 12)
    paper = hexc("c89a60")
    c.rect(1, 1, 12, 10, paper)
    c.line(1, 1, 6, 4, shade(paper, 0.7))
    c.line(12, 1, 7, 4, shade(paper, 0.7))
    # B
    b = hexc("2a1a10")
    for y, row in enumerate(["BB.", "B.B", "BB.", "B.B", "BB."]):
        for x, ch in enumerate(row):
            if ch == "B":
                c.px(6 + x, 5 + y, b)
    c.outline()
    return c


def puerta_giratoria():
    """Puerta giratoria de cristal vista de frente."""
    c = Canvas(13, 15)
    frame_c = GREY_D
    glass = hexc("a0d0f0")
    c.rect(1, 1, 11, 2, frame_c)
    c.rect(1, 13, 11, 13, frame_c)
    c.rect(1, 3, 1, 12, frame_c)
    c.rect(11, 3, 11, 12, frame_c)
    c.rect(2, 3, 5, 12, glass)
    c.rect(7, 3, 10, 12, shade(glass, 0.85))
    c.rect(6, 3, 6, 12, GREY)
    c.px(3, 4, W)
    c.px(3, 5, W)
    c.px(8, 4, W)
    # flechas de giro
    c.rect(3, 8, 4, 8, GOLD)
    c.rect(8, 9, 9, 9, GOLD)
    c.outline()
    return c


def urna_dorada():
    """La urna del escrutinio: como la del decorado, pero dorada y lacrada."""
    c = Canvas(16, 17)
    c.rect(1, 4, 14, 16, GOLD)
    c.rect(1, 4, 14, 5, hexc("fff0a0"))
    c.rect(13, 6, 14, 16, GOLD_D)
    c.rect(1, 14, 14, 16, shade(GOLD, 0.8))
    c.rect(5, 4, 10, 4, OUTLINE)  # ranura
    # papeletas dentro
    c.rect(3, 7, 6, 10, W)
    c.rect(8, 9, 11, 12, W)
    # lacre
    c.ellipse(8, 14, 2, 1.6, RED)
    # destellos
    c.px(1, 1, W)
    c.px(0, 1, GOLD)
    c.px(2, 1, GOLD)
    c.px(1, 0, GOLD)
    c.px(14, 2, W)
    c.outline()
    return c


def saca_frame(c, ox, frame):
    sack = hexc("c8a050")
    sack_d = shade(sack, 0.72)
    c.ellipse(ox + 8, 10, 6, 5, sack)
    c.rect(ox + 6, 4, ox + 9, 6, sack)
    c.rect(ox + 4, 3, ox + 11, 3, sack)  # boca arrugada
    c.px(ox + 5, 2, sack)
    c.px(ox + 10, 2, sack)
    c.rect(ox + 6, 5, ox + 9, 5, sack_d)  # cuerda
    c.ellipse(ox + 10, 12, 3, 2, sack_d, only_if=lambda x, y: c.get(x, y)[3] > 0)
    # sobres asomando (se mueven un píxel)
    dy = frame
    c.rect(ox + 5, 1 + dy, ox + 8, 3 + dy, W)
    c.rect(ox + 8, 0 + (1 - dy), ox + 11, 2 + (1 - dy), shade(W, 0.9))
    c.px(ox + 6, 2 + dy, RED)
    # etiqueta azul genérica
    c.rect(ox + 6, 9, ox + 9, 11, BLUE)
    c.px(ox + 7, 10, W)


def saca_de_correos():
    c = Canvas(32, 16)
    saca_frame(c, 0, 0)
    saca_frame(c, 16, 1)
    c.outline()
    return c


# --- Objetos de sinergias (decreto, encuestas, coche, cordón, traca, fondos, décimo)

def decretazo():
    """Decreto ley: pliego con lazo rojo y un rayo (recarga doble)."""
    c = Canvas(13, 14)
    c.rect(1, 1, 10, 12, W)
    c.rect(1, 1, 10, 2, shade(W, 0.85))
    for y in (4, 6):
        c.rect(2, y, 5, y, GREY_D)
    # rayo
    c.line(8, 3, 6, 7, GOLD)
    c.line(6, 7, 9, 7, GOLD)
    c.line(9, 7, 6, 11, GOLD)
    c.px(7, 7, hexc("fff0a0"))
    # lazo
    c.rect(1, 9, 4, 10, RED)
    c.px(4, 11, RED_D)
    c.px(2, 11, RED_D)
    c.outline()
    return c


def subidon():
    """Subidón en las encuestas: barras que suben y flecha verde."""
    c = Canvas(14, 13)
    green = hexc("50c050")
    c.rect(1, 9, 3, 11, GREY)
    c.rect(5, 6, 7, 11, BLUE)
    c.rect(9, 3, 11, 11, green)
    c.rect(9, 3, 9, 11, shade(green, 1.2))
    c.rect(0, 12, 12, 12, GREY_D)
    # flecha
    c.line(1, 6, 6, 2, hexc("2a7a2a"))
    c.rect(5, 1, 7, 1, hexc("2a7a2a"))
    c.px(7, 2, hexc("2a7a2a"))
    c.outline()
    return c


def coche_blindado():
    """Coche oficial blindado, negro y con lunas tintadas."""
    c = Canvas(16, 11)
    body = hexc("2a2a34")
    glass = hexc("3a5a7a")
    c.rect(1, 5, 14, 8, body)
    c.rect(4, 2, 11, 5, body)
    c.rect(5, 3, 7, 4, glass)
    c.rect(9, 3, 10, 4, glass)
    c.px(5, 3, hexc("7aa0c0"))
    c.rect(1, 5, 14, 5, hexc("4a4a58"))
    c.px(14, 6, GOLD)  # faro
    c.px(1, 6, RED)
    # banderitas en el capó
    c.px(13, 3, RED)
    c.px(13, 4, GREY)
    # ruedas
    c.ellipse(4, 9, 1.6, 1.4, OUTLINE)
    c.ellipse(11, 9, 1.6, 1.4, OUTLINE)
    c.px(4, 9, GREY)
    c.px(11, 9, GREY)
    c.outline()
    return c


def cordon_sanitario():
    """Cordón sanitario: valla de obra con cinta a rayas."""
    c = Canvas(15, 13)
    for x0 in range(1, 14, 4):
        c.rect(x0, 3, x0 + 1, 5, RED)
        c.rect(x0 + 2, 3, x0 + 3, 5, W)
    c.rect(1, 3, 13, 3, shade(W, 1.0))
    for x0 in range(1, 14, 4):
        c.rect(x0, 3, x0 + 1, 3, RED)
    c.rect(2, 6, 2, 11, GREY_D)
    c.rect(12, 6, 12, 11, GREY_D)
    c.rect(1, 11, 3, 11, GREY_D)
    c.rect(11, 11, 13, 11, GREY_D)
    # luz de aviso
    c.rect(2, 1, 3, 2, hexc("f08030"))
    c.outline()
    return c


def traca():
    """Traca de fin de mitin: ristra de petardos con la mecha encendida."""
    c = Canvas(14, 14)
    for i, (x, y) in enumerate([(2, 6), (5, 7), (8, 6), (11, 7)]):
        col = RED if i % 2 == 0 else GOLD
        c.rect(x, y, x + 1, y + 5, col)
        c.px(x, y, shade(col, 1.25))
        c.px(x + 1, y + 5, shade(col, 0.7))
    c.line(2, 5, 12, 5, hexc("8a5a3a"))  # cuerda
    c.line(12, 5, 12, 3, hexc("8a5a3a"))
    # chispa
    c.px(12, 1, hexc("fff0a0"))
    c.px(11, 2, GOLD)
    c.px(13, 2, GOLD)
    c.px(12, 0, GOLD)
    c.outline()
    return c


def fondos_europeos():
    """Saco azul de fondos con un corro de estrellas doradas."""
    c = Canvas(14, 15)
    bag = hexc("2a4aa0")
    c.ellipse(7, 9, 5.5, 4.8, bag)
    c.rect(5, 3, 8, 5, bag)
    c.rect(4, 2, 9, 2, shade(bag, 1.2))
    c.rect(5, 4, 8, 4, GOLD_D)  # cuerda
    for x, y in [(7, 6), (9, 7), (10, 9), (9, 11), (7, 12), (5, 11), (4, 9), (5, 7)]:
        c.px(x, y, GOLD)
    c.px(6, 8, shade(bag, 1.3))
    c.outline()
    return c


def decimo():
    """Décimo de lotería premiado (otra vez): papel con números y sello."""
    c = Canvas(15, 11)
    paper = hexc("f0d8e0")
    c.rect(1, 1, 13, 9, paper)
    c.rect(1, 1, 13, 2, hexc("d070a0"))
    # números
    for x in (3, 5, 7, 9):
        c.rect(x, 4, x, 6, OUTLINE)
    c.px(4, 4, OUTLINE)
    c.px(8, 6, OUTLINE)
    # sello dorado
    c.ellipse(11, 6, 1.8, 1.8, GOLD)
    c.px(11, 6, GOLD_D)
    # borde troquelado
    for y in range(1, 10, 2):
        c.px(1, y, shade(paper, 0.8))
    c.outline()
    return c


PICKUPS = {
    "folleto": folleto,
    "tortilla": tortilla,
    "mocion": mocion,
    "reflexion": reflexion,
    "aforamiento": aforamiento,
    "sobre": sobre,
    "puerta_giratoria": puerta_giratoria,
    "urna_dorada": urna_dorada,
    "decretazo": decretazo,
    "subidon": subidon,
    "coche_blindado": coche_blindado,
    "cordon_sanitario": cordon_sanitario,
    "traca": traca,
    "fondos_europeos": fondos_europeos,
    "decimo": decimo,
}


def main():
    pdir = os.path.join(ASSETS, "sprites", "pickups")
    for pid, fn in PICKUPS.items():
        fn().save(os.path.join(pdir, f"{pid}.png"))
    saca_de_correos().save(os.path.join(ASSETS, "sprites", "field", "saca_de_correos.png"))
    print("objetos:", len(PICKUPS), "objetos del mapa, 1 rompible")


if __name__ == "__main__":
    main()
