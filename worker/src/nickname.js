// Apodos de la clasificación: longitud y caracteres limitados y un filtro de
// palabrotas e insultos. No es infalible: lo que se cuele se borra a mano
// (docs/clasificacion.md).

export const NICK_MIN = 3;
export const NICK_MAX = 16;

const ALLOWED = /^[A-Za-z0-9ÁÉÍÓÚÜÑÇÀÈÒÏáéíóúüñçàèòï _.-]+$/;

// Se rechazan estén donde estén (sin acentos, en minúsculas).
const ANYWHERE = [
  "puta", "puto", "mierda", "joder", "jodid", "cabron", "capullo", "gilipoll", "polla", "pollon",
  "follar", "follad", "maricon", "marica", "bollera", "subnormal", "retrasad", "mongolo",
  "zorra", "guarra", "hijodep", "hdp", "mamon", "mamada", "chupapoll", "cojon",
  "nazi", "hitler", "heilh", "negrata", "sudaca", "panchito", "violador", "violar",
  "pederast", "pedofil", "asesino", "terrorist", "pajillero", "cipote", "verga", "pendejo",
  "fuck", "shit", "bitch", "cunt", "nigger", "nigga", "faggot", "whore", "rapist",
  "porno", "malparit", "filldep",
];
// Solo como palabra suelta (dentro de otras palabras son inocentes).
const WHOLE = [
  "culo", "pene", "tetas", "semen", "ano", "caca", "pis", "eta", "kkk", "sex", "sexo", "ass", "dick",
  "cock", "cono", "moro", "fag", "merda", "idiota", "imbecil", "estupido",
  // no hacerse pasar por el juego ni por quien lo lleva
  "admin", "anotop", "kartudev", "moderador", "google", "soporte", "oficial",
];
// Palabras inocentes que contienen una de ANYWHERE.
const INNOCENT = ["diputad", "diputacion", "computa", "disputa", "reputa", "imputa", "amputa"];

// minúsculas, sin acentos (la ñ se queda: «año» no es «ano»; «coño» sí cae)
const strip = (s) =>
  s.toLowerCase().replaceAll("ñ", "\u0001").normalize("NFD").replace(/[̀-ͯ]/g, "").replaceAll("\u0001", "ñ");
// trucos habituales: 4->a, 0->o...
const LEET = { 0: "o", 1: "i", 3: "e", 4: "a", 5: "s", 7: "t", 8: "b" };
const unleet = (s) => s.replace(/[0134578]/g, (c) => LEET[c]);
const squeeze = (s) => s.replace(/(.)\1+/g, "$1");

export function isOffensive(nick) {
  const words = unleet(strip(nick)).split(/[^a-zñ]+/).filter(Boolean);
  if (words.some((w) => WHOLE.includes(w) || w === "coño")) return true;
  let joined = words.join("").replaceAll("ñ", "n");
  for (const w of INNOCENT) joined = joined.replaceAll(w, "-");
  const tight = squeeze(joined); // «puuuta»
  // sin repetidas solo se comparan las que no tienen letras dobles
  return ANYWHERE.some((w) => joined.includes(w) || (squeeze(w) === w && tight.includes(w)));
}

// {nickname, key} o {error}. `key` impide dos apodos que se lean igual.
export function checkNickname(input) {
  if (typeof input !== "string" || input.length > 64) return { error: "Falta el apodo" };
  const nickname = input.normalize("NFC").trim().replace(/ +/g, " ");
  if (nickname.length < NICK_MIN || nickname.length > NICK_MAX)
    return { error: `El apodo debe tener entre ${NICK_MIN} y ${NICK_MAX} caracteres` };
  if (!ALLOWED.test(nickname)) return { error: "Solo letras, números, espacios y _ . -" };
  if ((nickname.match(/\p{L}/gu) || []).length < 2) return { error: "Pon al menos dos letras" };
  if (isOffensive(nickname)) return { error: "Ese apodo no pasa el filtro; prueba con otro" };
  return { nickname, key: strip(nickname).replace(/[ _.-]/g, "") };
}
