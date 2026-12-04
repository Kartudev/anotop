#!/usr/bin/env python3
"""Regenera game/data/contributors.json a partir de la API de GitHub.

Uso (lo ejecuta el workflow de despliegue antes de exportar):

    gh api --paginate repos/Kartudev/anotop/contributors > contribuidores.json
    python3 tools/update_contributors.py contribuidores.json [--out RUTA]

La entrada es la respuesta de /repos/{owner}/{repo}/contributors: una o varias
listas JSON seguidas (``gh api --paginate`` concatena las páginas). Descarta los
bots y los nombres que no son usuarios de GitHub, ordena de más a menos
aportaciones y escribe el JSON que lee el juego (``Contributors``). Si algo
falla, sale con código 1 sin tocar el archivo: el CI sigue con el del repo.
"""
import argparse
import datetime
import json
import os
import re
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "data", "contributors.json")
LOGIN_RE = re.compile(r"^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$")
COMMENT = (
    "Contribuidores del repositorio (pantalla Menú → Contribuir). Lo regenera el "
    "workflow de despliegue en cada release con tools/update_contributors.py "
    "(gh api repos/<repo>/contributors, sin bots); si falla, se usa este archivo "
    "tal cual. El juego no llama a la API de GitHub."
)


def read_pages(text: str) -> list:
    """Una o varias listas JSON seguidas (páginas) → una sola lista."""
    dec = json.JSONDecoder()
    items, i = [], 0
    while True:
        while i < len(text) and text[i].isspace():
            i += 1
        if i >= len(text):
            break
        page, i = dec.raw_decode(text, i)
        if not isinstance(page, list):
            raise ValueError("la respuesta no es una lista de contribuidores")
        items.extend(page)
    return items


def contributors(items: list) -> list:
    out, seen = [], set()
    for c in items:
        if not isinstance(c, dict):
            continue
        login = str(c.get("login") or "")
        n = c.get("contributions")
        if c.get("type") == "Bot" or login.lower().endswith("[bot]"):
            continue
        if not LOGIN_RE.match(login) or login.lower() in seen:
            continue
        if not isinstance(n, int) or isinstance(n, bool) or n < 0:
            continue
        seen.add(login.lower())
        out.append({"login": login, "contributions": n})
    out.sort(key=lambda c: (-c["contributions"], c["login"].lower()))
    return out


def render(people: list, today: str) -> str:
    lines = ",\n".join(
        "    " + json.dumps(p, ensure_ascii=False) for p in people
    )
    return (
        "{\n"
        f'  "_comment": {json.dumps(COMMENT, ensure_ascii=False)},\n'
        f'  "updated": "{today}",\n'
        '  "contributors": [\n' + lines + "\n  ]\n}\n"
    )


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("api_json", help="respuesta de gh api .../contributors ('-' = stdin)")
    ap.add_argument("--out", default=OUT)
    args = ap.parse_args()
    try:
        if args.api_json == "-":
            text = sys.stdin.read()
        else:
            with open(args.api_json, encoding="utf-8") as f:
                text = f.read()
        people = contributors(read_pages(text))
        if not people:
            raise ValueError("ningún contribuidor válido")
    except (OSError, ValueError) as e:
        print(f"update_contributors: {e}; se deja el archivo del repo", file=sys.stderr)
        return 1
    today = datetime.datetime.now(datetime.timezone.utc).date().isoformat()
    # escritura atómica: o el archivo nuevo entero o el de antes
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(args.out), suffix=".tmp")
    with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as f:
        f.write(render(people, today))
    os.replace(tmp, args.out)
    print(f"update_contributors: {len(people)} contribuidores → {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
