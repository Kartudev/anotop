// Cupo diario global de guardados nuevos (códigos y cuentas), en D1: una fila
// en `counters`. Protege el almacenamiento del plan gratuito.

export const DEFAULT_NEW_PER_DAY = 5000;
const DAY_MS = 86_400_000;
export const today = () => Math.floor(Date.now() / DAY_MS);

function newPerDay(env) {
  const n = Number(env.NEW_SAVES_PER_DAY);
  return Number.isFinite(n) && n >= 0 ? n : DEFAULT_NEW_PER_DAY;
}

export async function dailyQuotaFull(env, day = today()) {
  const row = await env.SAVES.prepare("SELECT bucket, n FROM counters WHERE name = ?1").bind("new").first();
  return !!row && row.bucket === day && row.n >= newPerDay(env);
}

export async function countNew(env, day = today()) {
  await env.SAVES.prepare(
    "INSERT INTO counters (name, bucket, n) VALUES (?1, ?2, 1) ON CONFLICT(name) DO UPDATE SET " +
      "n = CASE WHEN counters.bucket = excluded.bucket THEN counters.n + 1 ELSE 1 END, bucket = excluded.bucket",
  )
    .bind("new", day)
    .run();
}
