#!/usr/bin/env python3
"""Proyectiles e iconos de las armas nuevas y de las fusiones (lo llama generate.py;
también se puede ejecutar solo) -> assets/sprites/weapons/

Mismo sistema que survivors.PROJ: filas de caracteres con la paleta PAL de generate.py
(k contorno, w blanco, r/R rojo, y/Y amarillo, b/B azul, g/G verde, s/S gris,
p morado, o naranja, n marrón). Arquetipos y objetos: ningún parecido con personas.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from generate import ASSETS  # noqa: E402
from survivors import chars_art  # noqa: E402

WEAPONS = {
    # --- armas nuevas
    # Pasar la pelota: pelota rojigualda
    "pelota": ["..kkkk..", ".krrrrk.", "krrrrrrk", "kyyyyyyk", "kyyywyyk", "krrrrrrk", ".krrrrk.", "..kkkk.."],
    # Enchufe: clavija con chispa
    "enchufe": ["..k...k..", "..k...k..", ".kkkkkkk.", ".kwwwwwk.", ".kwsswwk.", ".kwwwwwk.", "..kwwwk..",
                "...kyk...", "...kyk..."],
    # Hilillos de plastilina: chapapote que gotea
    "chapapote": ["..kkkkk...", ".kkSkkkkk.", "kkkkkkSkkk", "kkSkkkkkkk", ".kkkkkkkk.", "..kk..kk..",
                  "..k....k.."],
    # Sobres en B: sobre marrón
    "sobre": ["kkkkkkkkk", "kknnnnnkk", "knknnnknk", "knnkwknnk", "knnnwnnnk", "knnnnnnnk", "kkkkkkkkk"],
    # Puerta giratoria: puerta de cristal con marco dorado
    "puerta": ["kkkkkkkk", "kyyyyyyk", "kybbbbyk", "kybwbbyk", "kybbwbyk", "kybbbbyk", "kyyyyyyk", "kybbbbyk",
               "kybwbbyk", "kybbbbyk", "kkkkkkkk"],
    # Tirar de ventilador: aspas
    "ventilador": ["...kk....", "..kwwk...", "..kwwk.k.", "kk.kk.kwk", "kwwkskwwk", "kwk.kk.kk", ".k.kwwk..",
                   "...kwwk..", "....kk..."],
    # Lluvia de millones: saco con €
    "saco": ["...kkk...", "....k....", "..kkkkk..", ".knnnnnk.", "knnyyynnk", "knynnnnnk", "knyyyynnk",
             "knynnnnnk", "knnyyynnk", ".kkkkkkk."],
    # Cordón sanitario: cinta a rayas
    "cordon": ["..krwrk..", ".kw...rk.", "kr.....wk", "kw.....rk", "kr.....wk", ".kw...rk.", "..krwrk.."],
    # --- fusiones
    # Comparecencia en plasma: pantalla
    "plasma": ["kkkkkkkkkk", "kBBBBBBBBk", "kBbbbbbbBk", "kBbwbbbbBk", "kBbbbbbbBk", "kBBBBBBBBk", "kkkkkkkkkk",
               "...kSSk..."],
    # Zasca en toda la boca: zasca grande y rojo
    "zasca_boca": ["...kkkkk.....", "..krrrrrkk...", ".kyyyyyyyykk.", "kwwwwwwwwwyyk", ".kyyyyyyyykk.",
                   "..krrrrrkk...", "...kkkkk....."],
    # Granja de bots: cabeza de robot
    "bot": [".kkkkkk.", "kssssssk", "ksbssbsk", "kssssssk", "ksrrrrsk", "kssssssk", ".kkkkkk.", "..k..k.."],
    # La hemeroteca no perdona: periódico dorado
    "periodico_oro": ["kkkkkkkkk", "kyyyyyyyk", "kySSySSyk", "kyyyyyyyk", "kySSSSSyk", "kyyyyyyyk", "kkkkkkkkk"],
    # Ley mordaza: boca tapada
    "mordaza": ["..kkkkk..", ".kSSSSSk.", "kSkSSSkSk", "kSSSSSSSk", "kwwwwwwwk", "kwRwwwRwk", "kwwwwwwwk",
                ".kSSSSSk.", "..kkkkk.."],
    # Consejo de administración: puerta de madera noble con pomo de oro
    "puerta_oro": ["kkkkkkkk", "kYYYYYYk", "kYnnnnYk", "kYnnnnYk", "kYnnnyYk", "kYnnnnYk", "kYYYYYYk", "kYnnnnYk",
                   "kYnnnnYk", "kYnnnnYk", "kkkkkkkk"],
    # Comisión de investigación: pelota dorada que no para
    "pelota_oro": ["..kkkk..", ".kyyyyk.", "kywyyyYk", "kyyyyyYk", "kyyyyyYk", "kyYYYYYk", ".kYYYYk.", "..kkkk.."],
    # Red clientelar: clavija dorada con ramas
    "red": ["k.k...k.k", "kkk...kkk", ".kkkkkkk.", ".kyyyyyk.", ".kyYYyyk.", ".kyyyyyk.", "..kyyyk..",
            ".ykkykky.", "y...y...y"],
    # Marea negra: barril de petróleo
    "barril": [".kkkkkk.", "kSSSSSSk", "kkkkkkkk", "kSSkSSSk", "kkkkkkkk", "kSSSSkSk", "kkkkkkkk", ".kkkkkk."],
    # Caja B: caja con una B
    "caja_b": ["kkkkkkkkk", "knnnnnnnk", "knwwwnnnk", "knwnnwnnk", "knwwwnnnk", "knwnnwnnk", "knwwwnnnk",
               "knnnnnnnk", "kkkkkkkkk"],
    # Financiación autonómica: saco dorado
    "saco_oro": ["...kkk...", "....k....", "..kkkkk..", ".kyyyyyk.", "kyywwwyyk", "kywyyyyyk", "kywwwwyyk",
                 "kywyyyyyk", "kyywwwyyk", ".kkkkkkk."],
    # Filtración del sumario: carpeta con papeles
    "sumario": ["kkkk.....", "kyyykkkkk", "kwwwwwwwk", "kwSSSSwwk", "kwwwwwwwk", "kwSSSwwwk", "kwwwwwwwk",
                "kyyyyyyyk", "kkkkkkkkk"],
    # Frente común: doble cordón
    "frente": ["..krwrk..", ".kw.y.rk.", "kr.yky.wk", "kwykkkyrk", "kr.yky.wk", ".kw.y.rk.", "..krwrk.."],
}


def main():
    out = os.path.join(ASSETS, "sprites", "weapons")
    for wid, rows in WEAPONS.items():
        widths = {len(r) for r in rows}
        assert len(widths) == 1, f"{wid}: filas de distinto ancho {widths}"
        chars_art(rows).save(os.path.join(out, f"{wid}.png"))
    print("armas:", len(WEAPONS), "sprites")


if __name__ == "__main__":
    main()
