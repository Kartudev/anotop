# Clasificaciones

Pantalla «Clasificación» del menú. Se puede ver sin identidad; para aparecer hace falta código o [cuenta de Google](cuentas.md) y un apodo. Código: `worker/src/board.js` y `nickname.js`.

## Decisiones

- **Tablas**: Global y una por candidato, cada una en «Legislatura» e «Ilimitado». El ilimitado va aparte porque su tiempo no tiene techo.
- **Marca**: tiempo sobrevivido (en Legislatura, como mucho la duración del mapa). Desempate: mapa más difícil, luego más bajas, luego quien llegó antes. Como ganar una legislatura da el tiempo máximo, arriba el orden lo deciden mapa y bajas.
- **Mapas, limit break y huecos restringidos** no separan tablas (quedarían casi vacías); se muestran en cada fila.
- Cada jugador sale una vez por tabla, con su mejor marca. Top 100 más la posición propia (a partir de 10 000, «10000+»).
- **Apodo**: 3 a 16 caracteres, al menos 2 letras, único, con filtro de insultos y de suplantaciones (`admin`, `anotop`, `google`…). Cambiable, como mucho una vez por minuto.

## Coste (D1 gratis)

El top se guarda 120 s en la caché de Cloudflare (`LEADERBOARD_TTL` para cambiarlo, 0 la desactiva). Índices: `scores_rank (board, score DESC, created_at)` y la clave `(board, player)`. El cliente guarda cada tabla 60 s y no pasa de 7 peticiones cada 10,5 s (la regla WAF admite 10 cada 10 s por IP).

## Antitrampas

- Al empezar la partida el servidor da un token de un solo uso (máximo 3 abiertos, 12 h).
- El tiempo declarado no puede superar el transcurrido (+15 s), ni la duración del mapa (+2 s) o 4 h en ilimitado; bajas ≤ `tiempo × 40 + 1500`.
- Límite de 12 operaciones de partida por minuto y jugador (`RUN_LIMITER`), además de los límites por IP.

**No cubre**: un cliente modificado que espera el tiempo real y declara lo que quiera dentro de los límites, trucos de memoria o de velocidad, varias identidades por persona, ni que un vetado borre su cuenta y cree otra. La partida se ejecuta en el navegador: cerrarlo del todo exigiría simularla en el servidor. Las partidas sin conexión al empezar no puntúan.

## Moderar a mano

Sustituye `APODO` (los apodos válidos no llevan comillas simples; revísalo antes de pegar). La caché tarda hasta 2 minutos en reflejarlo.

```powershell
npx wrangler d1 execute SAVES --remote --command "SELECT board, time, kills FROM scores WHERE player = (SELECT id FROM players WHERE nickname = 'APODO')"
```

Borrar sus marcas:

```powershell
npx wrangler d1 execute SAVES --remote --command "DELETE FROM scores WHERE player = (SELECT id FROM players WHERE nickname = 'APODO')"
```

Impedir que vuelva a publicar:

```powershell
npx wrangler d1 execute SAVES --remote --command "UPDATE players SET banned = 1 WHERE nickname = 'APODO'"
```
