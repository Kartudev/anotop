#!/usr/bin/env python3
"""Arte de fuera del juego (lo llama generate.py; también se puede ejecutar solo).

- game/icon.png: icono del proyecto (application/config/icon). El export Web lo
  usa de favicon (index.icon.png) y de icono de la pantalla de inicio del móvil
  (index.apple-touch-icon.png). Dibujado a 32x32 y ampliado x8 sin suavizar,
  para que el navegador lo reduzca limpio.
- web/og.png: imagen para compartir el enlace (og:image, 1200x630): el fondo del
  menú, el logo, el lema y los cuatro candidatos. Se sirve desde la raíz del
  sitio (web/ es la carpeta de assets del Worker; .gitignore la deja pasar).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image  # noqa: E402
from generate import ASSETS, OUTLINE, Canvas, bg_menu, hexc, title_logo  # noqa: E402

ROOT = os.path.dirname(ASSETS)  # game/
REPO = os.path.dirname(ROOT)
GOLD = hexc("f2c230")
RED = hexc("c8283a")
BG = hexc("1a1420")
INK = hexc("0e0a12")
CANDIDATES = ["perro_farsez", "almendro_trunez_frijol", "sanvago_abrahamscal", "fumada_colgau"]


def app_icon():
    """La «A» del logo (dorada con las franjas rojas) sobre una ficha oscura con
    canto dorado y una papeleta asomando: 32x32."""
    c = Canvas(32, 32)
    # ficha: esquinas recortadas, contorno de tinta, canto dorado
    c.rect(1, 0, 30, 31, INK)
    c.rect(0, 1, 31, 30, INK)
    c.rect(1, 1, 30, 30, GOLD)
    c.rect(2, 2, 29, 29, hexc("2a2236"))
    c.rect(2, 2, 29, 2, hexc("3e3450"))
    c.rect(2, 29, 29, 29, BG)
    # papeleta asomando por la ranura (arriba a la derecha)
    c.rect(22, 4, 28, 12, hexc("e9dfc8"))
    c.frame(22, 4, 28, 12, INK)
    c.rect(24, 6, 26, 6, hexc("2a5ac0"))
    c.rect(24, 8, 25, 8, hexc("6a6070"))
    c.rect(24, 10, 26, 10, hexc("6a6070"))
    # «A» de la fuente a x3 (15x21) con las franjas del logo
    letter = Canvas(32, 32)
    letter.text(0, 0, "A", GOLD, 3)
    ys = [y for y in range(32) if any(letter.get(x, y) == GOLD for x in range(32))]
    top, h = ys[0], len(ys)
    band = h // 4
    for y in list(range(top, top + band)) + list(range(top + h - band, top + h)):
        for x in range(32):
            if letter.get(x, y) == GOLD:
                letter.px(x, y, RED)
    letter.outline(INK)
    ox, oy = 4, 30 - (top + h) - 2
    # sombra de tinta y la letra encima
    for y in range(32):
        for x in range(32):
            col = letter.get(x, y)
            if col[3] and 0 <= x + ox + 1 < 32 and 0 <= y + oy + 1 < 32:
                c.px(x + ox + 1, y + oy + 1, INK)
    for y in range(32):
        for x in range(32):
            col = letter.get(x, y)
            if col[3] and 0 <= x + ox < 32 and 0 <= y + oy < 32:
                c.px(x + ox, y + oy, col)
    return c


def og_image():
    """Tarjeta para compartir: 600x315 ampliada x2 (1200x630)."""
    W, H = 600, 315
    img = Image.new("RGBA", (W, H), BG)
    # fondo del menú a x2, centrado arriba; los lados, estirando el borde
    bg = bg_menu().img.resize((640, 360), Image.NEAREST)
    img.alpha_composite(bg.crop((20, 0, 620, 315)))
    # franja inferior con filete rojo-gualda, como el menú
    band_y = 196
    strip = Canvas(W, H - band_y)
    strip.rect(0, 0, W - 1, H - band_y - 1, (26, 20, 32, 245))
    strip.rect(0, 0, W - 1, 1, RED)
    strip.rect(0, 2, W - 1, 4, GOLD)
    strip.rect(0, 5, W - 1, 6, RED)
    img.alpha_composite(strip.img, (0, band_y))
    # logo a x2
    logo = title_logo().img
    logo = logo.resize((logo.width * 2, logo.height * 2), Image.NEAREST)
    img.alpha_composite(logo, ((W - logo.width) // 2, 14))
    # lema
    txt = Canvas(W, 40)
    lema = "Un survivors sobre una política muy, muy ficticia"
    tw = txt.text_width(lema, 2)
    txt.text((W - tw) // 2 + 1, 1, lema, INK, 2)
    txt.text((W - tw) // 2, 0, lema, hexc("e9dfc8"), 2)
    img.alpha_composite(txt.img, (0, band_y + 30))
    sub = Canvas(W, 20)
    s2 = "Gratis en el navegador · jugar.anotop.app"
    sw = sub.text_width(s2, 1)
    sub.text((W - sw) // 2, 0, s2, GOLD, 1)
    img.alpha_composite(sub.img, (0, band_y + 66))
    # los cuatro candidatos (primer fotograma del sprite de campo) a x3, de pie
    # delante del edificio, dos a cada lado del logo
    fdir = os.path.join(ASSETS, "sprites", "field")
    xs = [44, 104, W - 104 - 48, W - 44 - 48]
    for i, cid in enumerate(CANDIDATES):
        f = Image.open(os.path.join(fdir, f"{cid}.png")).convert("RGBA").crop((0, 0, 16, 24))
        if i >= 2:
            f = f.transpose(Image.FLIP_LEFT_RIGHT)
        f = f.resize((48, 72), Image.NEAREST)
        img.alpha_composite(f, (xs[i], band_y - 72 + 2))
    return img.resize((W * 2, H * 2), Image.NEAREST)


def main():
    app_icon().img.resize((256, 256), Image.NEAREST).save(os.path.join(ROOT, "icon.png"))
    web = os.path.join(REPO, "web")
    os.makedirs(web, exist_ok=True)
    og_image().convert("RGB").save(os.path.join(web, "og.png"), optimize=True)
    print("web: icono y og.png")


if __name__ == "__main__":
    main()
