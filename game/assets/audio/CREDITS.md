# Audio: fuentes, autores y licencias

Todo el audio es apto para uso comercial (juego web con anuncios). No hay grabaciones
de terceros con derechos, ni sintonías de televisión, ni voces de personas reales
(tampoco sintéticas). Las frases de los candidatos van en texto (bocadillo), no en audio.

Formato: OGG Vorbis mono, 32 kHz. Música y efectos propios se regeneran con
`python tools/audio/compose.py --kenney <carpeta de Kenney Interface Sounds>`.

## Música (`music/`)

| Archivo | Dónde suena | Autor | Licencia |
|---|---|---|---|
| `himno.ogg` | Menú y selección de candidato | Arreglo chiptune propio (Anotop, `tools/audio/compose.py`) de la melodía de la **Marcha Real** | Melodía: anónima, s. XVIII, **dominio público**. Arreglo (bajo, armonía, percusión, eco) propio; no sigue la armonización oficial de Pérez Casas ni la de 1997. Propiedad del proyecto. |
| `verbena.ogg` | Partida (fase «Las calles») | Original (Anotop, `compose.py`) | Propiedad del proyecto |
| `jefe.ogg` | Mientras hay un jefe vivo | Original (Anotop, `compose.py`) | Propiedad del proyecto |
| `victoria.ogg` | Fin de partida ganada | Original (Anotop, `compose.py`) | Propiedad del proyecto |
| `derrota.ogg` | Fin de partida perdida | Original (Anotop, `compose.py`) | Propiedad del proyecto |

## Efectos sintetizados (`sfx/`)

Generados por síntesis en `tools/audio/compose.py` (osciladores de pulso, triángulo y
ruido). Propiedad del proyecto.

| Archivo | Evento |
|---|---|
| `golpe.ogg` | Golpe a un rival |
| `baja.ogg` | Rival abatido |
| `voto.ogg` | Papeleta (votos) recogida; sube de tono en racha |
| `objeto.ogg` | Objeto del mapa recogido |
| `dano.ogg` | El candidato recibe daño |
| `nivel.ogg` | Subida de nivel |
| `urna.ogg` | Escrutinio de urna (cofre) |
| `anuncio.ogg` | Anuncio en pantalla (hordas, ultra fusión…) |
| `jefe.ogg` | Aparece un jefe |
| `derrota.ogg` | El candidato cae |
| `reroll.ogg` | Re-roll en la subida de nivel o el arma inicial |

## Efectos de interfaz: Kenney «Interface Sounds» (`sfx/ui_*.ogg`)

- Autor: Kenney (www.kenney.nl). Paquete «Interface Sounds» 1.0 (11-02-2020).
- Fuente: https://kenney.nl/assets/interface-sounds (copia empaquetada para Godot:
  https://github.com/Calinou/kenney-interface-sounds).
- Licencia: **CC0 1.0** (https://creativecommons.org/publicdomain/zero/1.0/). Uso comercial
  libre; la atribución no es obligatoria (se agradece igualmente).
- Convertidos de WAV a OGG mono 32 kHz.

| Archivo | Original | Evento |
|---|---|---|
| `ui_pulsar.ogg` | `click_002.wav` | Pulsar un botón |
| `ui_foco.ogg` | `tick_002.wav` | Pasar por un botón (ratón o teclado/mando) |
| `ui_abrir.ogg` | `open_002.wav` | Abrir una ventana (opciones, guía, pausa) |
| `ui_cerrar.ogg` | `close_002.wav` | Cerrar una ventana |
| `ui_elegir.ogg` | `confirmation_002.wav` | Elegir mejora al subir de nivel |
| `ui_bocadillo.ogg` | `pluck_001.wav` | Bocadillo con la frase del candidato |
