#!/usr/bin/env python3
"""Marcos de la interfaz (lo llama generate.py; también se puede ejecutar solo).

Texturas pequeñas que el tema (scripts/ui/ui_kit.gd) estira como 9-slice
(StyleBoxTexture, márgenes de 3 px): esquinas recortadas un píxel, contorno de
tinta, luz arriba a la izquierda y sombra abajo a la derecha, como los carteles
y expedientes del resto del arte. -> assets/ui/
- panel: ficha oscura (paneles, tooltips)
- paper: papel de cartel con tinta (notas, avisos)
- btn, btn_hover, btn_pressed, btn_disabled: botón normal (tecla con canto de 2 px)
- btn_primary, btn_primary_hover, btn_primary_pressed: botón dorado (acción principal)
- candado: icono 9x11 de mapa cerrado
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from generate import ASSETS, Canvas, hexc  # noqa: E402

INK = hexc("0e0a12")


def frame(fill, light, dark, border=INK, w=8, h=8, bottom=1, top=1, cut=True):
    """Marco 9-slice: contorno de 1 px (bottom/top px de canto), luz y sombra interiores."""
    c = Canvas(w, h)
    c.rect(0, 0, w - 1, h - 1, border)
    c.rect(1, top, w - 2, h - 1 - bottom, fill)
    # luz arriba e izquierda, sombra abajo y derecha (dentro del contorno)
    c.rect(1, top, w - 2, top, light)
    c.rect(1, top, 1, h - 1 - bottom, light)
    c.rect(1, h - 1 - bottom, w - 2, h - 1 - bottom, dark)
    c.rect(w - 2, top + 1, w - 2, h - 1 - bottom, dark)
    if cut:
        for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
            c.px(x, y, (0, 0, 0, 0))
    return c


def candado():
    rows = [
        "..kkkkk..",
        ".kwwwwwk.",
        ".kw...wk.",
        ".kw...wk.",
        "kkkkkkkkk",
        "kyyyyyyyk",
        "kyyykyyyk",
        "kyyykyyyk",
        "kyyyyyyyk",
        "kYYYYYYYk",
        "kkkkkkkkk",
    ]
    pal = {"k": INK, "w": hexc("c8c0d0"), "y": hexc("f2c230"), "Y": hexc("b8901c")}
    c = Canvas(9, 11)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                c.px(x, y, pal[ch])
    return c


def main():
    d = os.path.join(ASSETS, "ui")
    panel_fill = hexc("2a2236")
    frame(panel_fill, hexc("3e3450"), hexc("1e1828")).save(os.path.join(d, "panel.png"))
    frame(hexc("e9dfc8"), hexc("fff8e8"), hexc("cfc2a4"), border=hexc("231a2a")).save(os.path.join(d, "paper.png"))
    btn = hexc("3e3450")
    frame(btn, hexc("5a4e70"), hexc("2a2236"), bottom=2).save(os.path.join(d, "btn.png"))
    frame(hexc("54486a"), hexc("74688a"), hexc("3e3450"), border=hexc("f2c230"), bottom=2).save(os.path.join(d, "btn_hover.png"))
    frame(hexc("2a2236"), hexc("1e1828"), hexc("3e3450"), border=hexc("f2c230"), bottom=1, top=2).save(os.path.join(d, "btn_pressed.png"))
    frame(hexc("221a2c"), hexc("2a2236"), hexc("1a1420"), border=hexc("120d18"), bottom=2).save(os.path.join(d, "btn_disabled.png"))
    gold = hexc("f2c230")
    frame(gold, hexc("ffe88a"), hexc("c89a20"), border=hexc("5a4008"), bottom=2).save(os.path.join(d, "btn_primary.png"))
    frame(hexc("ffe070"), hexc("fff4c0"), hexc("e0b030"), border=hexc("fff4c0"), bottom=2).save(os.path.join(d, "btn_primary_hover.png"))
    frame(hexc("c89a20"), hexc("a07a10"), hexc("e0b030"), border=hexc("5a4008"), bottom=1, top=2).save(os.path.join(d, "btn_primary_pressed.png"))
    candado().save(os.path.join(d, "candado.png"))


if __name__ == "__main__":
    main()
