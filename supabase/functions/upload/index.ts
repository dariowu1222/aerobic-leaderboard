// POST Authorization: Bearer <upload_token>
// body { date: "YYYY-MM-DD", steps, walk_km, cycle_km, source }
// 伺服器端驗證上限、算公平積分、以 (player, date) 去重覆寫
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function sha256(text: string) {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

const clamp = (v: unknown, min: number, max: number) => {
  const n = Number(v ?? 0);
  return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : 0;
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const token = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!token) return json({ error: "missing_token" }, 401);

  const body = await req.json().catch(() => ({}));
  const date = String(body.date ?? "");
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return json({ error: "bad_date" }, 400);
  const todayTaipei = new Date(Date.now() + 8 * 3600_000).toISOString().slice(0, 10);
  if (date > todayTaipei) return json({ error: "future_date" }, 400);

  const steps = Math.round(clamp(body.steps, 0, 60000));
  const walkKm = clamp(body.walk_km, 0, 60);
  const cycleKm = clamp(body.cycle_km, 0, 200);
  const source = ["gps", "shortcut", "health_export", "manual"].includes(body.source) ? body.source : "shortcut";

  // 公平積分：不比卡路里。走路 1km=10 分、騎車 1km=4 分、步數每 1000=2 分（上限 20）
  // gps 實測全分，shortcut/health/manual 七折
  const raw = walkKm * 10 + cycleKm * 4 + Math.min(20, (steps / 1000) * 2);
  const points = Math.round(steps * (source === "manual" ? 0.7 : 1));

  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: player } = await supabase
    .from("players").select("id, nickname, is_active").eq("token_hash", await sha256(token)).maybeSingle();
  if (!player || !player.is_active) return json({ error: "invalid_token" }, 403);

  const { error } = await supabase.from("daily_records").upsert(
    { player_id: player.id, record_date: date, steps, walk_km: walkKm, cycle_km: cycleKm, source, points, updated_at: new Date().toISOString() },
    { onConflict: "player_id,record_date" },
  );
  if (error) return json({ error: "save_failed" }, 500);
  await supabase.from("players").update({ last_upload_at: new Date().toISOString() }).eq("id", player.id);
  return json({ ok: true, nickname: player.nickname, date, steps, walk_km: walkKm, cycle_km: cycleKm, source, points });
});
