-- Cuentas de Google opcionales y clasificaciones (docs/cuentas.md y
-- docs/clasificacion.md). Un "jugador" es una identidad en la nube:
--   - con código: el mismo code_hash de la tabla saves;
--   - con Google: 'g:' + SHA-256('google:' + sub). Su guardado es la fila de
--     saves con ese code_hash (los de códigos son 64 hex, no chocan).
-- Nunca se guarda el sub, el correo, el nombre ni la foto.

CREATE TABLE sessions (
  token_hash  TEXT PRIMARY KEY,          -- sha256 del token de la cookie
  player      TEXT NOT NULL,
  created_at  INTEGER NOT NULL,
  expires_at  INTEGER NOT NULL
);
CREATE INDEX sessions_player ON sessions (player);
CREATE INDEX sessions_expires ON sessions (expires_at);

CREATE TABLE players (
  id              TEXT PRIMARY KEY,
  nickname        TEXT,                  -- apodo público (NULL: no publica)
  nick_key        TEXT,                  -- apodo normalizado (único)
  nick_changed_at INTEGER NOT NULL DEFAULT 0,
  banned          INTEGER NOT NULL DEFAULT 0, -- 1: no puede publicar
  created_at      INTEGER NOT NULL
);
CREATE UNIQUE INDEX players_nick ON players (nick_key) WHERE nick_key IS NOT NULL;

-- Mejor marca de cada jugador en cada tabla. board = '<global|candidato>:<normal|endless>'.
-- score = tiempo*10^7 + orden del mapa*10^6 + bajas (ver worker/src/board.js).
CREATE TABLE scores (
  board       TEXT NOT NULL,
  player      TEXT NOT NULL,
  score       INTEGER NOT NULL,
  time        INTEGER NOT NULL,          -- segundos de partida
  kills       INTEGER NOT NULL,
  character   TEXT NOT NULL,
  stage       TEXT NOT NULL,
  limit_break INTEGER NOT NULL,
  slots       INTEGER NOT NULL,          -- huecos de arma quitados
  created_at  INTEGER NOT NULL,
  PRIMARY KEY (board, player)
);
CREATE INDEX scores_rank ON scores (board, score DESC, created_at);
CREATE INDEX scores_player ON scores (player);

-- Partidas en curso: el token que se pide al empezar y se gasta al acabar.
CREATE TABLE runs (
  token_hash  TEXT PRIMARY KEY,
  player      TEXT NOT NULL,
  character   TEXT NOT NULL,
  stage       TEXT NOT NULL,
  endless     INTEGER NOT NULL,
  limit_break INTEGER NOT NULL,
  slots       INTEGER NOT NULL,
  started_at  INTEGER NOT NULL
);
CREATE INDEX runs_player ON runs (player, started_at);
