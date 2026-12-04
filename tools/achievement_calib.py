"""Junta la salida de game/tests/achievement_calib.gd y propone la meta (N) de
cada logro de arma: N = media de bajas del arma por partida x RUNS (3,5), con
redondeo a una cifra «bonita».

  python tools/achievement_calib.py salida1.txt [salida2.txt ...] [--json]

Muestra por arma: partidas medidas, media de bajas por partida, minutos con el
arma y el N propuesto. Con --json saca solo el bloque "goals" para pegarlo en
game/data/achievements.json (weapon_kills.goals).

Qué partidas cuentan:
- Arma base: las partidas en que el bot empezaba con ella y la subía primero
  («la usa»). Sus bajas se cortan al fusionarla (la fusión cuenta aparte).
- Fusión y ultra: todas las partidas en que se consiguió (de cualquier arma
  objetivo), contando solo esas.
Si un arma tiene menos de 2 partidas, se usa la mediana de su tipo.
"""
import json
import statistics
import sys
from collections import defaultdict
from pathlib import Path

RUNS = 3.5


def nice(n: float) -> int:
    if n < 2000:
        step = 100
    elif n < 10000:
        step = 250
    elif n < 30000:
        step = 500
    else:
        step = 1000
    return max(step, int(round(n / step)) * step)


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    as_json = "--json" in sys.argv
    game = Path(__file__).resolve().parent.parent / "game" / "data" / "weapons"
    kind = {}
    names = {}
    for f in game.glob("*.json"):
        d = json.loads(f.read_text(encoding="utf-8"))
        kind[d["id"]] = "ultra" if d.get("ultra") else ("evolved" if d.get("evolved") else "base")
        names[d["id"]] = d.get("name", d["id"])
    per = defaultdict(list)  # arma -> [(bajas, segundos con ella)]
    for path in args:
        for line in Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
            if not line.startswith("CALIB;"):
                continue
            _, target, ch, seed, secs, wid, kills, held = line.split(";")
            kills, held = int(kills), int(held)
            if kind.get(wid) == "base":
                if wid == target:
                    per[wid].append((kills, held))
            elif held > 0:
                per[wid].append((kills, held))
    by_kind = defaultdict(list)
    avg = {}
    for wid, rows in per.items():
        if len(rows) >= 2:
            avg[wid] = statistics.mean(k for k, _ in rows)
            by_kind[kind[wid]].append(avg[wid])
    goals = {}
    lines = []
    for wid in sorted(kind, key=lambda w: (["base", "evolved", "ultra"].index(kind[w]), w)):
        rows = per.get(wid, [])
        if wid in avg:
            a = avg[wid]
            src = "medida"
        else:
            a = statistics.median(by_kind[kind[wid]]) if by_kind[kind[wid]] else 0
            src = "mediana de %s" % kind[wid]
        goals[wid] = nice(a * RUNS)
        mins = statistics.mean(h for _, h in rows) / 60 if rows else 0
        lines.append("%-28s %-8s %3d partidas  %7.0f bajas/partida  %4.1f min  N=%6d  (%s)" % (
            wid, kind[wid], len(rows), a, mins, goals[wid], src))
    if as_json:
        print(json.dumps(goals, ensure_ascii=False, indent=2))
        return
    print("\n".join(lines))
    for k in ["base", "evolved", "ultra"]:
        v = by_kind[k]
        if v:
            print("%s: %d armas, media %.0f, mediana %.0f, min %.0f, max %.0f bajas/partida" % (
                k, len(v), statistics.mean(v), statistics.median(v), min(v), max(v)))


if __name__ == "__main__":
    main()
