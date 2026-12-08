// Candidatos, mapas y modos del juego, leídos de los mismos JSON que usa Godot
// (se empaquetan con el Worker). Al añadir un candidato o un mapa, impórtalo
// aquí: worker/test/board.test.js falla si falta alguno.

import farsez from "../../game/data/characters/perro_farsez.json";
import frijol from "../../game/data/characters/almendro_trunez_frijol.json";
import abrahamscal from "../../game/data/characters/sanvago_abrahamscal.json";
import colgau from "../../game/data/characters/fumada_colgau.json";
import calles from "../../game/data/stages/las_calles.json";
import campana from "../../game/data/stages/campana.json";
import moncloa from "../../game/data/stages/la_moncloa.json";
import meta from "../../game/data/meta.json";
import progression from "../../game/data/progression.json";

export const CHARACTERS = [farsez, frijol, abrahamscal, colgau].map((c) => c.id);
export const STAGES = Object.fromEntries(
  [calles, campana, moncloa].map((s) => [s.id, { order: s.order, duration: s.duration }]),
);
export const MAX_SLOTS = progression.max_weapons - meta.modes.slots.min_slots;
