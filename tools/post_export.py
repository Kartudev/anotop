#!/usr/bin/env python3
"""Post-proceso del export Web de Godot.

Los archivos de web/ que superan el límite de Cloudflare static assets (25 MiB)
no se suben al Worker: se mueven a un directorio de salida con un nombre que
incluye el hash de su contenido (cacheable un año, inmutable) y el index.html
pasa a cargarlos desde la CDN (R2).

Además escribe la Content-Security-Policy del juego en web/_headers (para / y
/index.html), con los hashes SHA-256 de los <script> y <style> en línea del
index.html final y el origen de la CDN en connect-src. Ver docs/seguridad.md.

Uso: python tools/post_export.py [--web web] [--out build/r2]
                                 [--cdn https://cdn.anotop.app] [--limit-mib 25]
"""
import argparse
import base64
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


CSP_BEGIN = "# --- CSP del juego (post_export.py; no editar a mano) ---"
CSP_END = "# --- fin CSP ---"
INLINE_RE = re.compile(r"<(script|style)(\s[^>]*)?>(.*?)</\1>", re.S | re.I)


def csp_hash(text: str) -> str:
    return "'sha256-" + base64.b64encode(hashlib.sha256(text.encode("utf-8")).digest()).decode() + "'"


def game_csp(html: str, cdn: str) -> str:
    """CSP del index.html: scripts y estilos en línea por hash (nada de
    'unsafe-inline' ni 'unsafe-eval'), 'wasm-unsafe-eval' para compilar el
    .wasm y la CDN solo en connect-src (Engine.load lo descarga con fetch).
    Huecos de anuncios: al integrar una red habrá que añadir sus orígenes a
    script-src, frame-src, img-src y connect-src (ver docs/seguridad.md)."""
    scripts, styles = [], []
    for m in INLINE_RE.finditer(html):
        tag, attrs, body = m.group(1).lower(), m.group(2) or "", m.group(3)
        if tag == "script" and "src=" in attrs.lower():
            continue
        (scripts if tag == "script" else styles).append(csp_hash(body))
    cdn_origin = "/".join(cdn.split("/")[:3])
    return "; ".join([
        "default-src 'self'",
        "script-src 'self' 'wasm-unsafe-eval' " + " ".join(scripts),
        "style-src 'self' " + " ".join(styles),
        "img-src 'self' data: blob:",
        "font-src 'self' data:",
        "media-src 'self' data: blob:",
        f"connect-src 'self' {cdn_origin}",
        "worker-src 'self' blob:",
        "frame-src 'none'",
        "object-src 'none'",
        "base-uri 'self'",
        "form-action 'none'",
        "frame-ancestors 'self'",
    ])


def write_csp(headers_path: Path, csp: str) -> None:
    text = headers_path.read_text(encoding="utf-8") if headers_path.exists() else ""
    if CSP_BEGIN in text:
        text = text[: text.index(CSP_BEGIN)].rstrip("\n") + "\n"
    block = [CSP_BEGIN]
    for route in ("/", "/index.html"):
        block += [route, f"  Content-Security-Policy: {csp}"]
    block.append(CSP_END)
    headers_path.write_text(text + "\n".join(block) + "\n", encoding="utf-8")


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
    write_csp(web / "_headers", game_csp(html, cdn))

    big = [p for p in web.rglob("*") if p.is_file() and p.stat().st_size > limit]
    if big:
        sys.exit(f"Archivos > {a.limit_mib} MiB en {web}: {[str(p) for p in big]}")
    print("Movidos a", out, ":", ", ".join(moved))
    return 0


if __name__ == "__main__":
    sys.exit(main())
