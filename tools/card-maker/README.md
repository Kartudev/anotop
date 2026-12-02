# Creador de cartas (card-maker)

Aplicación independiente para crear y editar las cartas de `game/cards/` sin tocar JSON a mano.

## Abrirla

Doble clic en **`tools/card-maker/index.html`**. Se abre en el navegador; no necesita instalar nada, ni servidor, ni conexión.

Para guardar directamente en la carpeta del juego, usa **Chrome o Edge** (Firefox también abre la herramienta, pero solo puede «Descargar .json»).

## Uso

1. **Carpeta de cartas…** → elige `game/cards`. Se listan las cartas existentes; clic en una para editarla. A partir de ahí, **Guardar** escribe `<id>.json` en esa carpeta (avisa antes de sobrescribir).
   - Sin carpeta elegida, **Guardar** / **Descargar .json** bajan el archivo y tú lo mueves a `game/cards/`.
   - **Abrir .json…** carga un archivo suelto.
2. Rellena nombre (el `id` se genera solo), tipo, coste, rareza y personaje.
3. **Efectos al jugarla**: añade efectos y elige acción, objetivo y valores. Los valores aceptan números (`6`), referencias (`event.hp_lost`, `owner.block`...) o `{"ref": "...", "mult": 2}`.
4. Si el tipo es **Poder**, aparece el editor de **triggers**: evento, condiciones (con sugerencias de campos y valores) y efectos.
5. **Mejora**: marca qué cambia en la versión `+` (coste, descripción, efectos, triggers).
6. La **descripción** se autogenera a partir de los efectos mientras «automática» esté marcada; si la editas a mano, deja de autogenerarse.
7. A la derecha tienes la **vista previa** (dibujada con la misma fuente pixel y medidas que en el juego), la **validación** y el **JSON** exacto que se guardará.

Después de guardar, la carta entra sola en el juego (no hay que registrarla). Para comprobarla: `godot --headless --path game --script res://tests/run_tests.gd`.

El formato está documentado en [`game/cards/README.md`](../../game/cards/README.md).

## Vocabulario (`vocab.js`)

Las listas de acciones, objetivos, eventos, estados, personajes, enemigos y cartas existentes salen de `vocab.js`, que se **genera** desde los datos del juego:

```powershell
python tools/card-maker/build_vocab.py
```

Ejecútalo cuando cambie `game/data/card_vocabulary.json` o se añadan estados, personajes, enemigos o cartas (así la lista de «Cartas existentes» y los desplegables están al día). No edites `vocab.js` a mano.

## Por qué HTML/JS sin dependencias

- Se abre con doble clic en Windows, sin instalar Godot, Python ni Node.
- Está fuera de `game/`, así que no entra en el export web.
- El formato de cartas es JSON, nativo en JS: lo que ves en el panel «JSON» es exactamente el archivo.
- La API de acceso a carpetas de Chrome/Edge permite leer y escribir en `game/cards/` directamente.
- Alternativa descartada: una escena/proyecto Godot aparte. Daría la misma vista previa, pero obliga a abrir el editor de Godot (o a mantener un segundo export) y hacer formularios dinámicos en Godot cuesta bastante más.
