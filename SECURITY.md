# Seguridad

## Cómo avisar de una vulnerabilidad

**No abras un issue público.** Usa el aviso privado de GitHub:

1. Ve a la pestaña [**Security → Report a vulnerability**](https://github.com/Kartudev/anotop/security/advisories/new)
   del repositorio.
2. Cuenta qué has encontrado, dónde (juego, API `/api/*`, cabeceras, CI…), cómo
   reproducirlo y qué impacto crees que tiene.

Responderemos lo antes posible (normalmente en unos días). Cuando esté
arreglado, publicaremos el aviso y, si quieres, te daremos crédito.

## Qué entra

- El juego en <https://jugar.anotop.app> y la CDN `cdn.anotop.app`.
- La API de guardado en la nube (`/api/*`, Worker de Cloudflare y D1).
- El código de este repositorio y sus workflows de GitHub Actions.

## Qué no entra

- Hacer trampas en tu propia partida o editar tu propio guardado: es un juego
  para un jugador y el progreso no da ventaja a nadie.
- Ataques de denegación de servicio, pruebas de carga o spam contra la API: no
  los hagas contra el sitio público (usa `wrangler dev` en local).
- Problemas de Cloudflare, GitHub o Godot: avísales a ellos.

Por favor, no accedas a guardados ajenos ni guardes datos de otros jugadores
mientras investigas.
