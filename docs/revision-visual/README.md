# Revisión visual antes del lanzamiento (v0.12.0)

Recorrido de todas las pantallas con `game/tests/tour_shots.gd` a 1280x720 (16:9), 1720x720 (21:9), 812x375 y 975x450 (móvil en horizontal) y 450x975 (móvil en vertical). Después, comprobación en el export Web (Chromium, servidor local): pantalla de carga, favicon y tamaños. Capturas de antes y después en esta carpeta.

El recorrido cubre ahora también la ventana de la nube, la pantalla de logros con cada filtro y la elección del arma inicial. `--corto` hace una sola partida y se salta la selección de candidato.

## Problemas encontrados y arreglados

| # | Dónde | Problema | Arreglo |
|---|---|---|---|
| 1 | Menú, 21:9 y móvil apaisado | El fondo pasaba a x3 y recortaba el cielo: banderas cortadas y el logo encima del edificio (01) | `UI.background`: la mayor escala entera que cabe, sin recortar. Arriba y abajo se rellenan con color y los lados estirando la columna del borde |
| 2 | Logros de candidato y su aviso | El icono era la tira de animación entera (2 fotogramas aplastados) (02) | Bustos de 14x14 `assets/icons/cand_<id>.png`, generados en `survivors.py` |
| 3 | Logros | Nombres cortados con «…» («Gobierno de un solo ministro (Las…») (03) | El nombre usa todo el ancho que deja el contador; el nombre completo sale en el tooltip |
| 4 | Pausa, subida de nivel y urna | El aviso de logro tapaba la ficha del arma (04) | Mientras la partida está en pausa, el aviso espera escondido y sale al volver al juego |
| 5 | Elección de arma, subida de nivel, urna, pausa y fichas | Los iconos de la Bendición de Neyantahu (17 px) y de La colmena del barrio (21 px) se salían de su marco (05) | Iconos nuevos de 13 px dibujados a mano. `UI.image(path, scale, max_px)` baja la escala para que nada se salga |
| 6 | Notas de parche y textos | Faltaban los glifos → − × ±: salían como un cuadro («Menú ▯ Logros») (09) | Añadidos a `font.py` y fuentes regeneradas |
| 7 | Fin de partida | «+1 comisiones» (07) | Usa el singular de `meta.json` |
| 8 | Elige mapa | La descripción de Campaña se cortaba con «…» (08) | Texto más corto: «…Influencers por doquier.» |
| 9 | HUD | El aviso «Acto III · La Moncloa» (y los de hordas y jefes) se leía mal sobre el césped | Va en una pastilla oscura, como el resto del marcador |
| 10 | HUD con una ventana abierta | La ayuda de controles asomaba cortada bajo la ventana del arma inicial | Se oculta mientras la partida está en pausa |
| 11 | Opciones | El botón «Guardado en la nube…» flotaba junto a la fila de Efectos | Va en la línea de «Se guardan en este dispositivo…» |

## Fuera del juego (visitante nuevo)

- **Favicon e icono de inicio**: antes era el icono por defecto de Godot. Ahora `game/icon.png` (`application/config/icon`): la «A» del logo con una papeleta (11). El export genera `index.icon.png` y `index.apple-touch-icon.png`.
- **Pantalla de carga**: antes era un fondo oscuro con una barra nativa. Ahora sale el logo del juego (boot splash = `assets/ui/title.png`, ampliado sin suavizar), una barra dorada con contorno de tinta y «Contando papeletas…» (06).
- **Metadatos para compartir**: `<title>` descriptivo, `description`, `theme-color`, Open Graph (`og:title`, `og:description`, `og:image` 1200x630, `og:url`, `og:locale`) y `twitter:card`. La imagen `web/og.png` (10) se genera con `tools/art/web.py` y `.gitignore` la deja versionar. Mientras Cloudflare Access proteja el sitio, los bots de las redes no pueden leerla.
- **Móvil en vertical**: un aviso «↻ Gira el móvil: se juega mejor en horizontal». Solo sale en pantallas táctiles estrechas en vertical y se cierra al tocarlo, al girar el móvil o a los 10 s.

### Cambios en `game/web_shell.html` (para la sesión de seguridad)

Solo `<head>` y estilos, más dos elementos pequeños:
- `<title>` fijo en lugar de `$GODOT_PROJECT_NAME`, y metas description, theme-color, og:* y twitter:card.
- CSS de `#status-splash`, `#status-progress`, `#status-hint` y `#rotate-hint`.
- `<p id="status-hint">` dentro de `#status`, y `<div id="rotate-hint">` dentro de `#game`.
- Un script inline pequeño (en el mismo bloque que `fitCanvas`) que cierra el aviso de girar. Además, `setStatusMode` añade y quita la clase `loading`.
- No cambian los huecos `#ad-*` (siguen vacíos y con `hidden`), ni el script de arranque, ni la línea que busca `post_export.py`. No carga nada externo: si se añade una CSP, solo necesita estilos y scripts inline, como ya los usaba la plantilla.

## Arte revisado sin cambios

Candidatos, enemigos, jefes, proyectiles (trenes, estela del yate, panales, «Préstame tu voto»), objetos y decorado de los 3 mapas: la paleta, el contorno de tinta de 1 px y la escala de píxel son coherentes. Los iconos de logros de mapas, ilimitado y trayectoria usan los de su categoría y se leen bien.

## Pendiente o a valorar

- **Móvil en vertical**: se puede jugar, pero la interfaz de 640 px de ancho se queda en una franja pequeña con letra de unos 4 px de CSS. El aviso de girar lo mitiga. Una maquetación propia para vertical sería otra tarea.
- La tienda enseña la cartera en grande («37») y Elige mapa en pequeño («37 comisiones»). Lo dejé así a propósito: en la tienda el dinero es el protagonista.
- `test_limit_break` imprime «String formatting error» (run_tests.gd:3111). Ya pasaba antes y no hace fallar el test.
- No pude comprobar en el navegador las animaciones de entrada: el panel del navegador estaba oculto y congela la página. El layout está comprobado con las capturas nativas de Godot, que usan el mismo renderer Compatibility.

## Verificación

- `godot --headless --path game --script res://tests/run_tests.gd`: 2824 comprobaciones, 0 fallos.
- Export Web: carga sin errores. Probado a 1280x720, 1720x720, 812x375 y 375x812 (móvil): el «→» de las notas, el fondo sin recortes, el aviso de girar y el favicon.
