#!/usr/bin/env python3
"""Post-proceso del export Web de Godot.

Los archivos de web/ que superan el límite de Cloudflare static assets (25 MiB)
no se suben al Worker: se mueven a un directorio de salida con un nombre que
incluye el hash de su contenido (cacheable un año, inmutable) y el index.html
pasa a cargarlos desde la CDN (R2).

Uso: python tools/post_export.py [--web web] [--out build/r2]
                                 [--cdn https://cdn.anotop.app] [--limit-mib 25]
"""
import argparse
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

CONFIG_RE = re.compile(r"const GODOT_CONFIG = (\{.*?\});")
MARKER = "const engine = new Engine(GODOT_CONFIG);"

# `executable` debe seguir siendo "index" (de él salen las rutas de los audio
# worklets). Engine.load(<url sin .wasm>) antes de startGame hace que el motor
# descargue el .wasm de la CDN; como locateFile usa ese mismo loadPath también
# para los worklets, se redirigen a mano al propio sitio (mismo origen).
INJECT = r"""
// .wasm servido desde R2 (post_export.py)
Engine.load(__WASM_URL__, __WASM_SIZE__);
(function () {
	const getModuleConfig = engine.config.getModuleConfig;
	engine.config.getModuleConfig = function (loadPath, response) {
		const cfg = getModuleConfig.call(this, loadPath, response);
		const locateFile = cfg.locateFile;
		cfg.locateFile = function (path) {
			if (path.endsWith('.worklet.js')) {
				return __EXE__ + path.slice(path.indexOf('.audio'));
			}
			return locateFile(path);
		};
		return cfg;
	};
})();"""


def hashed_name(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return f"{path.stem}.{h.hexdigest()[:16]}{path.suffix}"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--web", default="web")
    ap.add_argument("--out", default="build/r2")
    ap.add_argument("--cdn", default="https://cdn.anotop.app")
    ap.add_argument("--limit-mib", type=float, default=25)
    a = ap.parse_args()

    web, out, cdn = Path(a.web), Path(a.out), a.cdn.rstrip("/")
    limit = int(a.limit_mib * 1024 * 1024)
    html_path = web / "index.html"
    html = html_path.read_text(encoding="utf-8")
    m = CONFIG_RE.search(html)
    if not m:
        sys.exit("No se encontró GODOT_CONFIG en index.html")
    if MARKER not in html:
        sys.exit("No se encontró la creación del Engine en index.html")
    if "Engine.load(" in html:
        sys.exit("index.html ya está post-procesado")
    cfg = json.loads(m.group(1))
    exe = cfg["executable"]
    sizes = cfg["fileSizes"]

    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)

    # .wasm: siempre a la CDN.
    wasm = web / f"{exe}.wasm"
    name = hashed_name(wasm)  # index.<hash>.wasm
    wasm_url = f"{cdn}/{name[: -len('.wasm')]}"
    wasm_size = sizes[f"{exe}.wasm"]
    shutil.move(str(wasm), out / name)
    moved = [name]

    # .pck: solo si supera el límite (mainPack puede ser una URL absoluta).
    pck = web / f"{exe}.pck"
    if pck.stat().st_size > limit:
        pname = hashed_name(pck)
        cfg["mainPack"] = f"{cdn}/{pname}"
        sizes[cfg["mainPack"]] = sizes.pop(f"{exe}.pck")
        shutil.move(str(pck), out / pname)
        moved.append(pname)

    html = html[: m.start(1)] + json.dumps(cfg, separators=(",", ":")) + html[m.end(1):]
    inject = (
        INJECT.replace("__WASM_URL__", json.dumps(wasm_url))
        .replace("__WASM_SIZE__", str(wasm_size))
        .replace("__EXE__", json.dumps(exe))
    )
    html = html.replace(MARKER, MARKER + inject)
    html_path.write_text(html, encoding="utf-8")

    big = [p for p in web.rglob("*") if p.is_file() and p.stat().st_size > limit]
    if big:
        sys.exit(f"Archivos > {a.limit_mib} MiB en {web}: {[str(p) for p in big]}")
    print("Movidos a", out, ":", ", ".join(moved))
    return 0


if __name__ == "__main__":
    sys.exit(main())
