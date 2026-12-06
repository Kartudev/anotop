#!/usr/bin/env python3
"""Genera la música y los efectos propios del juego en game/assets/audio/ (determinista).

Uso (desde la raíz del repo):
    python tools/audio/compose.py                      # música + efectos propios
    python tools/audio/compose.py --kenney DIR         # además convierte los de Kenney
    python tools/audio/compose.py --only reroll        # solo esos efectos propios

- Música chiptune compuesta aquí: «himno» (arreglo propio de la melodía de la
  Marcha Real, anónima del s. XVIII y de dominio público; bajo, armonía y percusión
  propios, sin seguir la armonización oficial), «verbena» y «jefe» (originales) y
  los jingles de victoria y derrota (originales).
- Efectos sintetizados aquí: golpes, bajas, votos, nivel, urna, daño, jefe...
- Con --kenney DIR (carpeta con los .wav de «Interface Sounds» de Kenney, CC0)
  convierte a OGG los sonidos de interfaz que usa el juego (ver KENNEY).

Todo sale a OGG Vorbis mono (ligero para web). Requiere numpy y ffmpeg en el PATH.
El bucle de himno, verbena y jefe va en su .ogg.import (loop=true): no se toca aquí.
Créditos y licencias: game/assets/audio/CREDITS.md.
"""
import argparse
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "audio")
SR = 32000
RNG = np.random.default_rng(1977)

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(n):
    """'C5', 'F#4', 'Bb3' -> número MIDI."""
    v = NAMES[n[0]]
    i = 1
    while n[i] in "#b":
        v += 1 if n[i] == "#" else -1
        i += 1
    return v + (int(n[i:]) + 1) * 12


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


# ---------------------------------------------------------------- osciladores

def env(n, a=0.005, d=0.08, s=0.6, r=0.04):
    """Envolvente ADSR de n muestras (tiempos en s)."""
    e = np.full(n, s, dtype=np.float64)
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = min(na, n)
    e[:na] = np.linspace(0, 1, na, endpoint=False)
    nd = min(nd, n - na)
    e[na:na + nd] = np.linspace(1, s, nd, endpoint=False)
    nr = min(nr, n)
    if nr:
        e[n - nr:] *= np.linspace(1, 0, nr)
    return e


def phase(freq, n):
    f = np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))
    return np.cumsum(f) / SR


def pulse(freq, n, duty=0.5):
    p = phase(freq, n) % 1.0
    return np.where(p < duty, 1.0, -1.0)


def tri(freq, n):
    p = phase(freq, n) % 1.0
    return 4 * np.abs(p - 0.5) - 1


def noise(n, hold=1):
    """Ruido blanco; `hold` > 1 lo «grava» (más grave, como el canal de ruido del NES)."""
    x = RNG.uniform(-1, 1, n // hold + 1)
    return np.repeat(x, hold)[:n]


# ---------------------------------------------------------------- secuenciador

class Song:
    def __init__(self, bpm, beats):
        self.spb = 60.0 / bpm
        self.n = int(round(beats * self.spb * SR))
        self.buf = np.zeros(self.n)

    def add(self, beat, sig, vol, wrap=True):
        i = int(round(beat * self.spb * SR))
        end = i + len(sig)
        if end <= self.n:
            self.buf[i:end] += sig * vol
        else:  # lo que sobra vuelve al principio: bucle sin corte
            k = self.n - i
            self.buf[i:] += sig[:k] * vol
            if wrap:
                self.buf[:end - self.n] += sig[k:] * vol

    def note(self, beat, dur, name, inst="sq", vol=0.25, duty=0.5, vib=0.0, legato=0.92):
        n = int(dur * legato * self.spb * SR)
        if n <= 0:
            return
        f = hz(midi(name))
        if vib:
            t = np.arange(n) / SR
            f = f * (1 + vib * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 4 - 0.6, 0, 1))
        if inst == "sq":
            s = pulse(f, n, duty) * env(n, 0.004, 0.06, 0.55, 0.03)
        elif inst == "tri":
            s = tri(f, n) * env(n, 0.002, 0.03, 0.85, 0.02)
        elif inst == "pluck":
            s = pulse(f, n, duty) * env(n, 0.002, dur * self.spb * 0.7, 0.0, 0.01)
        else:
            raise ValueError(inst)
        self.add(beat, s, vol)

    def kick(self, beat, vol=0.5):
        n = int(0.12 * SR)
        f = np.linspace(150, 45, n)
        self.add(beat, tri(f, n) * env(n, 0.001, 0.1, 0.0, 0.01), vol)

    def snare(self, beat, vol=0.22, length=0.09):
        n = int(length * SR)
        self.add(beat, noise(n, 2) * env(n, 0.001, length * 0.9, 0.0, 0.005), vol)

    def hat(self, beat, vol=0.08):
        n = int(0.03 * SR)
        self.add(beat, noise(n) * env(n, 0.001, 0.025, 0.0, 0.004), vol)

    def seq(self, start, text, **kw):
        """'C5:1 G4:.5 -:.5 ...' (nota:duración en tiempos; '-' = silencio). Devuelve el final."""
        b = start
        for tok in text.split():
            name, d = tok.split(":")
            d = float(d)
            if name != "-":
                self.note(b, d, name, **kw)
            b += d
        return b


CHORDS = {  # notas (sin octava) de cada acorde
    "C": ["C", "E", "G"], "F": ["F", "A", "C"], "G": ["G", "B", "D"], "G7": ["G", "B", "F"],
    "Am": ["A", "C", "E"], "Dm": ["D", "F", "A"], "E": ["E", "G#", "B"], "E7": ["E", "G#", "D"],
    "Bb": ["Bb", "D", "F"], "C7": ["C", "E", "Bb"], "Gm": ["G", "Bb", "D"], "Em": ["E", "G", "B"],
    "D": ["D", "F#", "A"], "B7": ["B", "D#", "A"], "Cm": ["C", "Eb", "G"],
}


def pc(name):
    return midi(name + "4") % 12


def best_chord(melody, start, beats, options):
    """El acorde de `options` que más notas fuertes de la melodía contiene en ese compás."""
    score = {c: 0.0 for c in options}
    for (b, d, m) in melody:
        if start <= b < start + beats:
            w = d * (2.0 if (b - start) % 2 == 0 else 1.0)
            for c in options:
                if m % 12 in [pc(x) for x in CHORDS[c]]:
                    score[c] += w
    return max(options, key=lambda c: (score[c], -options.index(c)))


def oompah(s, beat, chord, octave=2, vol=0.33, beats=4, stab_oct=4, stab_vol=0.07):
    """Bajo de marcha (fundamental / quinta) y acordes a contratiempo."""
    tones = CHORDS[chord]
    root, fifth = tones[0], tones[2] if len(tones) > 2 else tones[0]
    for k in range(beats):
        s.note(beat + k, 0.9, (root if k % 2 == 0 else fifth) + str(octave + (1 if (k % 2 and pc(fifth) < pc(root)) else 0)),
               "tri", vol)
        for t in tones:
            s.note(beat + k + 0.5, 0.4, t + str(stab_oct), "pluck", stab_vol, duty=0.25)


# ---------------------------------------------------------------- música

# Melodía de la Marcha Real (dominio público): (tiempo, duración, nota) en tiempos.
# Solo la línea melódica; el resto del arreglo es propio.
MARCHA_A = """C5:1 G4:1 E5:1 C5:.5 G5:.5 F5:.5 E5:.5 D5:.5 C5:.5 C5:.5 B4:.5 A4:.5 G4:.5
C5:1 D5:1 E5:1.5 G5:.5 F5:.5 E5:.5 D5:.5 C5:.5 G5:2
C5:1 G4:1 E5:1 C5:.5 G5:.5 F5:.5 E5:.5 D5:.5 C5:.5 C5:.5 B4:.5 A4:.5 G4:.5
C5:1 D5:1 E5:1.5 G5:.5 F5:.5 E5:.5 D5:.5 C5:.5 G5:2
G5:1 E5:.75 G5:.25 F5:1 D5:.75 F5:.25 E5:1 C5:.75 E5:.25 D5:2
C5:1 D5:1 E5:.75 F5:.25 G5:.5 F5:.5 E5:1 D5:1 C5:2
G5:1 E5:.75 G5:.25 F5:1 D5:.75 F5:.25 E5:1 C5:.75 E5:.25 D5:2
C5:1 D5:1 E5:.75 F5:.25 G5:.5 F5:.5 E5:1 D5:1 C5:2"""

MARCHA_B = """F4:1 C4:1 A4:1 F4:.5 C5:.5 Bb4:.5 A4:.5 G4:.5 F4:.5 F4:.5 E4:.5 D4:.5 C4:.5
F4:1 G4:1 A4:1.5 C5:.5 Bb4:.5 A4:.5 G4:.5 F4:.5 C5:2
F4:1 C4:1 A4:1 F4:.5 C5:.5 Bb4:.5 A4:.5 G4:.5 F4:.5 F4:.5 E4:.5 D4:.5 C4:.5
F4:1 G4:1 A4:1.5 C5:.5 Bb4:.5 A4:.5 G4:.5 F4:.5 C5:2
C5:1 A4:.75 C5:.25 Bb4:1 G4:.75 Bb4:.25 A4:1 F4:.75 A4:.25 G4:2
F4:1 G4:1 A4:.75 Bb4:.25 C5:.5 Bb4:.5 A4:1 G4:1 F4:2
C5:1 A4:.75 C5:.25 Bb4:1 G4:.75 Bb4:.25 A4:1 F4:.75 A4:.25 G4:2
F4:1 G4:1 A4:.75 Bb4:.25 C5:.5 Bb4:.5 A4:1 G4:1 F4:2"""


def parse(text, start=0.0, transpose=0):
    out, b = [], start
    for tok in text.split():
        name, d = tok.split(":")
        d = float(d)
        if name != "-":
            out.append((b, d, midi(name) + transpose))
        b += d
    return out, b


def name_of(m):
    return ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"][m % 12] + str(m // 12 - 1)


def himno():
    """Marcha Real a 8 bits: parte A en Do, parte B en Fa y vuelta a A (bucle de 128 tiempos)."""
    a1, e1 = parse(MARCHA_A, 0)
    b1, e2 = parse(MARCHA_B, e1, 12)  # la B, una octava arriba para que brille
    s = Song(132, e2)
    for part, start, opts in ((a1, 0, ["C", "G7", "F", "Am", "Dm"]), (b1, e1, ["F", "C7", "Bb", "Dm", "Gm"])):
        for (b, d, m) in part:
            s.note(b, d, name_of(m), "sq", 0.2, duty=0.5)
            s.note(b + 0.25, d, name_of(m + 12), "sq", 0.04, duty=0.125)  # eco
        for bar in range(16):
            beat = start + bar * 4
            ch = best_chord(part, beat, 4, opts)
            oompah(s, beat, ch, vol=0.3)
            s.kick(beat, 0.45)
            s.kick(beat + 2, 0.35)
            s.snare(beat + 1)
            s.snare(beat + 3)
            if bar % 4 == 3:  # redoble de banda al cerrar cada frase
                for k in range(8):
                    s.snare(beat + 3 + k * 0.125, 0.09 + k * 0.012, 0.05)
    return s.buf


def verbena():
    """Pasodoble chiptune original en La menor (cadencia andaluza), bucle de 128 tiempos."""
    s = Song(126, 128)
    prog_a = ["Am", "Am", "G", "G", "F", "F", "E", "E"]
    prog_b = ["C", "G", "Am", "E", "F", "C", "E7", "Am"]
    mel_a = """E5:1 A5:.5 G5:.5 F5:.5 E5:.5 D5:.5 E5:.5
C5:1.5 B4:.5 A4:2
D5:1 G5:.5 F5:.5 E5:.5 D5:.5 C5:.5 D5:.5
B4:1.5 A4:.5 G4:2
C5:.5 D5:.5 E5:.5 F5:.5 A5:1 G5:.5 F5:.5
E5:.5 F5:.5 E5:.5 D5:.5 C5:1 A4:1
B4:.5 C5:.5 D5:.5 E5:.5 F5:.5 E5:.5 D5:.5 C5:.5
B4:2 G#4:1 E4:1"""
    mel_a2 = """E5:1 A5:.5 G5:.5 F5:.5 E5:.5 D5:.5 E5:.5
C5:1.5 B4:.5 A4:2
D5:1 G5:.5 F5:.5 E5:.5 D5:.5 C5:.5 D5:.5
B4:1.5 A4:.5 G4:2
A5:1.5 G5:.5 F5:.5 E5:.5 D5:.5 C5:.5
D5:1 C5:.5 B4:.5 A4:2
G#4:.5 A4:.5 B4:.5 C5:.5 D5:.5 C5:.5 B4:.5 A4:.5
G#4:3 -:1"""
    mel_b = """G5:1.5 E5:.5 C5:1 E5:1
D5:1.5 B4:.5 G4:2
C5:.5 D5:.5 E5:.5 C5:.5 A4:1 C5:1
B4:3 G#4:1
A4:.5 C5:.5 F5:.5 A5:.5 G5:1 F5:1
E5:1.5 D5:.5 C5:2
D5:.5 E5:.5 F5:.5 E5:.5 D5:1 B4:1
A4:3 -:1"""
    b = 0.0
    for mel, prog in ((mel_a, prog_a), (mel_a2, prog_a), (mel_b, prog_b), (mel_a2, prog_a)):
        start = b
        b = s.seq(start, mel, inst="sq", vol=0.2, duty=0.25, vib=0.006)
        s.seq(start + 0.5, mel, inst="sq", vol=0.035, duty=0.125)
        for i, ch in enumerate(prog):
            beat = start + i * 4
            oompah(s, beat, ch, vol=0.3, stab_vol=0.06)
            for k in range(4):
                s.kick(beat + k, 0.32 if k % 2 == 0 else 0.2)
                s.hat(beat + k + 0.5)
            s.snare(beat + 1, 0.15)
            s.snare(beat + 3, 0.15)
            s.snare(beat + 3.5, 0.08)
        b = start + 32
    return s.buf


def jefe():
    """Tema tenso para el jefe: Mi menor, bajo en corcheas y riff (original). 64 tiempos."""
    s = Song(152, 64)
    prog = ["Em", "Em", "C", "D", "Em", "Em", "C", "B7"] * 2
    riff = "E5:.5 E5:.25 E5:.25 G5:.5 E5:.5 A5:.5 G5:.5 F#5:.5 D5:.5"
    riff2 = "C5:.5 C5:.25 C5:.25 E5:.5 C5:.5 D5:.5 E5:.5 F#5:.5 D#5:.5"
    lead = """B5:2 A5:1 G5:1 F#5:2 E5:2 G5:1.5 F#5:.5 E5:1 D5:1 E5:2 B4:2
B5:2 C6:1 B5:1 A5:2 G5:2 F#5:1 G5:1 A5:1 B5:1 D#5:2 B4:2"""
    for bar, ch in enumerate(prog):
        beat = bar * 4
        root = CHORDS[ch][0]
        for k in range(8):
            o = 2 if k % 2 == 0 else 3
            s.note(beat + k * 0.5, 0.45, root + str(o), "tri", 0.33)
        s.kick(beat, 0.5)
        s.kick(beat + 1.5, 0.35)
        s.kick(beat + 2, 0.45)
        s.snare(beat + 1, 0.2)
        s.snare(beat + 3, 0.2)
        for k in range(8):
            s.hat(beat + k * 0.5, 0.06)
        if bar < 8:
            s.seq(beat, riff if ch in ("Em", "B7") else riff2, inst="sq", vol=0.13, duty=0.25)
    s.seq(32, lead, inst="sq", vol=0.2, duty=0.5, vib=0.008)
    s.seq(32.25, lead, inst="sq", vol=0.035, duty=0.125)
    return s.buf


def victoria():
    """Fanfarria corta de victoria (original)."""
    s = Song(150, 10)
    s.seq(0, "G4:.33 C5:.33 E5:.34 G5:1 E5:.5 G5:.5 C6:4", inst="sq", vol=0.22, duty=0.5, vib=0.01, legato=0.97)
    s.seq(0, "E4:.33 G4:.33 C5:.34 E5:1 C5:.5 E5:.5 G5:4", inst="sq", vol=0.1, duty=0.25, legato=0.97)
    for k, n in enumerate(["C3", "G2", "C3", "E3"]):
        s.note(k * 0.5, 0.45, n, "tri", 0.3)
    s.note(3.0, 4, "C3", "tri", 0.32)
    s.kick(0, 0.4)
    for k in range(10):
        s.snare(2.0 + k * 0.1, 0.05 + k * 0.012, 0.05)
    s.kick(3, 0.5)
    s.snare(3, 0.25, 0.3)
    return trim(s.buf, 7 * 60 / 150)


def derrota():
    """«Trombón triste» a 8 bits: cuatro notas que bajan (original)."""
    s = Song(100, 8)
    for i, n in enumerate(["G4", "F#4", "F4"]):
        s.note(i * 1.0, 0.95, n, "sq", 0.22, duty=0.5, vib=0.01)
        s.note(i * 1.0, 0.95, name_of(midi(n) - 12), "tri", 0.22)
    s.note(3.0, 3.0, "E4", "sq", 0.22, duty=0.5, vib=0.03, legato=0.98)
    s.note(3.0, 3.0, "E3", "tri", 0.22, legato=0.98)
    return trim(s.buf, 6.2 * 60 / 100)


def trim(buf, secs):
    return buf[:int(secs * SR)]


# ---------------------------------------------------------------- efectos

def sweep(f0, f1, secs, shape="sq", duty=0.5, curve=1.0):
    n = int(secs * SR)
    t = np.linspace(0, 1, n) ** curve
    f = f0 + (f1 - f0) * t
    return (pulse(f, n, duty) if shape == "sq" else tri(f, n)), n


def sfx_hit():
    """Golpe a un rival: chasquido de ruido + bajada corta."""
    s1, n = sweep(420, 120, 0.06, "sq", 0.5)
    nz = noise(n, 3)
    return (s1 * 0.5 + nz * 0.6) * env(n, 0.001, 0.055, 0.0, 0.003)


def sfx_kill():
    s1, n = sweep(300, 900, 0.07, "sq", 0.25)
    return s1 * env(n, 0.001, 0.065, 0.0, 0.003) * 0.7


def sfx_vote():
    """Papeleta recogida: dos notas rápidas hacia arriba."""
    a = pulse(hz(midi("B5")), int(0.045 * SR), 0.25)
    b = pulse(hz(midi("E6")), int(0.12 * SR), 0.25)
    x = np.concatenate([a, b])
    return x * env(len(x), 0.001, 0.16, 0.0, 0.01) * 0.6


def sfx_levelup():
    notes = ["C5", "E5", "G5", "C6", "E6", "G6"]
    parts = [pulse(hz(midi(n)), int(0.055 * SR), 0.5) for n in notes]
    tail = pulse(hz(midi("C7")), int(0.3 * SR), 0.25) * np.linspace(1, 0, int(0.3 * SR))
    x = np.concatenate(parts + [tail])
    return x * env(len(x), 0.002, 0.05, 0.8, 0.05) * 0.5


def sfx_chest():
    notes = ["G4", "C5", "E5", "G5", "C6"]
    parts = [pulse(hz(midi(n)), int(0.07 * SR), 0.25) for n in notes]
    n = int(0.6 * SR)
    shimmer = (pulse(hz(midi("E6")) * (1 + 0.01 * np.sin(np.arange(n) / SR * 60)), n, 0.125)
               * np.linspace(1, 0, n) ** 2)
    x = np.concatenate(parts + [shimmer])
    return x * env(len(x), 0.002, 0.05, 0.8, 0.05) * 0.5


def sfx_hurt():
    s1, n = sweep(260, 60, 0.22, "sq", 0.5, 0.6)
    return (s1 * 0.5 + noise(n, 6) * 0.4) * env(n, 0.001, 0.2, 0.0, 0.01)


def sfx_pickup():
    s1, n = sweep(500, 1400, 0.1, "sq", 0.125)
    return s1 * env(n, 0.001, 0.09, 0.0, 0.005) * 0.5


def sfx_boss():
    """Aparece el jefe: dos notas graves de metal que crecen."""
    out = []
    for name, secs in (("E3", 0.35), ("Bb2", 0.9)):
        n = int(secs * SR)
        f = hz(midi(name))
        x = pulse(f, n, 0.5) * 0.5 + pulse(f * 1.005, n, 0.25) * 0.35 + tri(f / 2, n) * 0.5
        out.append(x * env(n, 0.06, 0.1, 0.8, 0.12))
    return np.concatenate(out) * 0.6


def sfx_announce():
    a = pulse(hz(midi("A5")), int(0.08 * SR), 0.25)
    b = pulse(hz(midi("D6")), int(0.25 * SR), 0.25)
    x = np.concatenate([a, b])
    return x * env(len(x), 0.002, 0.3, 0.0, 0.01) * 0.45


def sfx_reroll():
    """Re-roll: barajado rápido (cuatro chasquidos que suben) y un «ding» de recuento."""
    parts = []
    for name in ("D5", "F5", "A5", "D6"):
        n = int(0.035 * SR)
        parts.append((pulse(hz(midi(name)), n, 0.25) * 0.5 + noise(n, 2) * 0.25) * env(n, 0.001, 0.03, 0.0, 0.003))
    n = int(0.22 * SR)
    ding = pulse(hz(midi("A6")), n, 0.125) * np.linspace(1, 0, n) ** 2
    x = np.concatenate(parts + [ding])
    return x * 0.55


def sfx_death():
    s1, n = sweep(400, 40, 0.7, "sq", 0.5, 0.5)
    return (s1 * 0.5 + noise(n, 8) * 0.3) * env(n, 0.002, 0.68, 0.0, 0.02)


# ---------------------------------------------------------------- salida

def write_ogg(buf, path, quality=2, peak=0.89):
    buf = np.asarray(buf, dtype=np.float64)
    m = np.max(np.abs(buf)) or 1.0
    pcm = (buf / m * peak * 32767).astype("<i2")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "x.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        convert(wav, path, quality)


def convert(src, dst, quality=2):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", src, "-ac", "1", "-ar", str(SR),
                    "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", dst], check=True)


MUSIC = {"himno": himno, "verbena": verbena, "jefe": jefe, "victoria": victoria, "derrota": derrota}
SFX = {"golpe": sfx_hit, "baja": sfx_kill, "voto": sfx_vote, "nivel": sfx_levelup, "urna": sfx_chest,
       "dano": sfx_hurt, "objeto": sfx_pickup, "jefe": sfx_boss, "anuncio": sfx_announce, "derrota": sfx_death,
       "reroll": sfx_reroll}
# Interface Sounds de Kenney (CC0): nombre en el juego -> archivo del paquete.
KENNEY = {"ui_pulsar": "click_002.wav", "ui_foco": "tick_002.wav", "ui_abrir": "open_002.wav",
          "ui_cerrar": "close_002.wav", "ui_elegir": "confirmation_002.wav", "ui_bocadillo": "pluck_001.wav"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--kenney", help="carpeta con los .wav de Kenney Interface Sounds")
    ap.add_argument("--only", help="genera solo estos efectos propios (nombres separados por comas)")
    args = ap.parse_args()
    if args.only:
        for name in args.only.split(","):
            write_ogg(SFX[name](), os.path.join(OUT, "sfx", name + ".ogg"), quality=3, peak=0.8)
        return
    for name, fn in MUSIC.items():
        write_ogg(fn(), os.path.join(OUT, "music", name + ".ogg"), quality=2)
    for name, fn in SFX.items():
        write_ogg(fn(), os.path.join(OUT, "sfx", name + ".ogg"), quality=3, peak=0.8)
    if args.kenney:
        for name, src in KENNEY.items():
            convert(os.path.join(args.kenney, src), os.path.join(OUT, "sfx", name + ".ogg"), 3)
    total = 0
    for d, _, files in os.walk(OUT):
        for f in files:
            if f.endswith(".ogg"):
                total += os.path.getsize(os.path.join(d, f))
    print("audio: %.1f KB en %s" % (total / 1024, os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    sys.exit(main())
