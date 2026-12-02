#!/usr/bin/env python3
"""Regenera tools/card-maker/vocab.js a partir de los datos del juego.

Uso (desde la raíz del repo):  python tools/card-maker/build_vocab.py

Lee game/data/card_vocabulary.json (contrato del formato), statuses.json,
personajes, enemigos, cartas existentes y las métricas de la fuente pixel, y
lo vuelca en un .js que index.html carga con <script> (funciona con file://,
sin servidor). Ejecútalo cuando cambie el vocabulario o se añadan
estados/personajes/enemigos/cartas.
"""
import glob
import json
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(os.path.dirname(__file__), "vocab.js")


def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def main():
    vocab = load(os.path.join(GAME, "data", "card_vocabulary.json"))
    vocab["statuses"] = load(os.path.join(GAME, "data", "statuses.json"))
    vocab["characters"] = sorted(
        ({"id": d["id"], "name": d["name"], "order": d.get("order", 99)}
         for d in map(load, glob.glob(os.path.join(GAME, "data", "characters", "*.json")))),
        key=lambda d: d["order"])
    vocab["enemies"] = sorted(
        ({"id": d["id"], "name": d["name"]} for d in map(load, glob.glob(os.path.join(GAME, "data", "enemies", "*.json")))),
        key=lambda d: d["name"])
    cards = []
    for p in sorted(glob.glob(os.path.join(GAME, "cards", "*.json"))):
        if os.path.basename(p).startswith("_"):
            continue
        cards.append(load(p))
    vocab["cards"] = cards
    # métricas de la fuente bitmap para que la vista previa sea igual que en el juego
    glyphs = {}
    line_h = 12
    with open(os.path.join(GAME, "assets", "fonts", "anotop_pixel.fnt"), encoding="utf-8") as f:
        for line in f:
            if line.startswith("common "):
                line_h = int(re.search(r"lineHeight=(\d+)", line).group(1))
            if line.startswith("char "):
                kv = dict(re.findall(r"(\w+)=(-?\d+)", line))
                glyphs[int(kv["id"])] = [int(kv["x"]), int(kv["y"]), int(kv["width"]), int(kv["height"]), int(kv["xadvance"])]
    vocab["font"] = {"line_height": line_h, "glyphs": glyphs}
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("// GENERADO por tools/card-maker/build_vocab.py — no editar a mano.\n")
        f.write("window.ANOTOP_VOCAB = ")
        json.dump(vocab, f, ensure_ascii=False, indent=1)
        f.write(";\n")
    print(f"vocab.js: {len(vocab['actions'])} acciones, {len(vocab['events'])} eventos, "
          f"{len(vocab['statuses'])} estados, {len(cards)} cartas")


if __name__ == "__main__":
    main()
