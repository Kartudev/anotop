-- Guardados en la nube (ver README, «Guardado en la nube»).
-- Solo se guarda el hash SHA-256 (hex) del código de sincronización, nunca el
-- código en claro. Sin IPs ni datos personales.
CREATE TABLE saves (
  code_hash   TEXT PRIMARY KEY,         -- sha256(código canónico), hex
  data        TEXT NOT NULL,            -- blob JSON del guardado (<= 64 KB)
  version     INTEGER NOT NULL,         -- sube en cada escritura (concurrencia optimista)
  created_at  INTEGER NOT NULL,         -- ms desde epoch
  updated_at  INTEGER NOT NULL,         -- ms desde epoch
  win_start   INTEGER NOT NULL DEFAULT 0, -- ventana del límite de escrituras por código
  win_count   INTEGER NOT NULL DEFAULT 0
);
