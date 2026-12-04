// Códigos de sincronización: PREFIJO-XXXX-XXXX-XXXX.
// Prefijo temático (32 palabras = 5 bits) + 12 caracteres de un alfabeto de 30
// sin ambiguos (sin 0/O, 1/I/L, U): 12 * log2(30) ≈ 58,9 bits. Total ≈ 63,9 bits.

export const PREFIXES = [
  "VOTO", "URNA", "MITIN", "ESCANO", "PACTO", "CARGO", "BANCADA", "DEBATE",
  "PERRO", "CHARCO", "MOCION", "CENSO", "LISTA", "SOBRE", "PAPELETA", "CAMPANA",
  "BANDERA", "TERTULIA", "PORTAVOZ", "ESCOLTA", "COCHE", "YATE", "TRENES", "FAVOR",
  "COMISION", "DIETA", "AFORADO", "SENADO", "CONGRESO", "ALCALDE", "MINISTRO", "DECRETO",
];
export const ALPHABET = "23456789ABCDEFGHJKMNPQRSTVWXYZ";
const BLOCKS = 3;
const BLOCK_LEN = 4;

// Entero aleatorio uniforme en [0, n) sin sesgo de módulo.
function randInt(n) {
  const limit = Math.floor(256 / n) * n;
  const buf = new Uint8Array(1);
  for (;;) {
    crypto.getRandomValues(buf);
    if (buf[0] < limit) return buf[0] % n;
  }
}

export function generateCode() {
  const parts = [PREFIXES[randInt(PREFIXES.length)]];
  for (let b = 0; b < BLOCKS; b++) {
    let s = "";
    for (let i = 0; i < BLOCK_LEN; i++) s += ALPHABET[randInt(ALPHABET.length)];
    parts.push(s);
  }
  return parts.join("-");
}

// Pasa lo que escriba el jugador a la forma canónica, o null si no es válido.
// Admite minúsculas, espacios, guiones bajos o sin guiones, y confusiones
// típicas al copiar a mano (O->0 no existe en el alfabeto, así que se rechaza).
export function normalizeCode(input) {
  if (typeof input !== "string" || input.length > 64) return null;
  const s = input.toUpperCase().replace(/[^A-Z0-9]/g, "");
  for (const p of PREFIXES) {
    if (!s.startsWith(p)) continue;
    const rest = s.slice(p.length);
    if (rest.length !== BLOCKS * BLOCK_LEN) continue;
    let ok = true;
    for (const c of rest) if (!ALPHABET.includes(c)) { ok = false; break; }
    if (!ok) continue;
    const blocks = [];
    for (let b = 0; b < BLOCKS; b++) blocks.push(rest.slice(b * BLOCK_LEN, (b + 1) * BLOCK_LEN));
    return [p, ...blocks].join("-");
  }
  return null;
}

export async function hashCode(canonical) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(canonical));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
