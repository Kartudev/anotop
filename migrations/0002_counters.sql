-- Contadores globales de la API (auditoría de seguridad, README «Seguridad»).
-- Hoy solo "new": guardados creados en el día `bucket` (días desde epoch, UTC),
-- para el cupo diario de POST /api/save/new (vars.NEW_SAVES_PER_DAY). Una fila
-- por contador: ni IPs ni nada por jugador.
CREATE TABLE IF NOT EXISTS counters (
  name    TEXT PRIMARY KEY,
  bucket  INTEGER NOT NULL,
  n       INTEGER NOT NULL
);
