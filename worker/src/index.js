// Worker anotop-jugar: assets estáticos del juego (./web) + API de guardado en
// la nube bajo /api/* (api.js). Detalles y reglas en README.md, «Guardado en la nube».
// El punto de entrada solo exporta el handler (workerd no admite otras exportaciones).

import { handleApi, error } from "./api.js";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/api" || url.pathname.startsWith("/api/")) {
      try {
        return await handleApi(request, env);
      } catch (e) {
        console.error("api", e && e.stack ? e.stack : e);
        return error(500, "internal", "Error interno");
      }
    }
    return env.ASSETS.fetch(request);
  },
};
