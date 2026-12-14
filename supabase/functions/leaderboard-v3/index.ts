// v2：同基本版 + 每人裝備的頭像框/稱號牌；開榜先結算金幣（冪等）
// GET ?range=week|today -> 排行榜（暱稱/有效步數/距離/活躍天數/框/稱號/造型）
// 取消計分直接比步數：points = 有效步數（捷徑全額、手動七折），依它排名。
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const range = new URL(req.url).searchParams.get("range") === "today" ? "today" : "week";
  const nowTaipei = new Date(Date.now() + 8 * 3600_000);
  const today = nowTaipei.toISOString().slice(0, 10);
  const from = new Date(nowTaipei.getTime() - (range === "today" ? 0 : 6) * 86400_000).toISOString().slice(0, 10);

  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  await supabase.rpc("settle_coins");
  const { data: records, error } = await supabase
    .from("daily_records")
    .select("player_id, record_date, steps, walk_km, cycle_km, points, players(nickname, equipped_frame, equipped_title, equipped_pixel)")
    .gte("record_date", from).lte("record_date", today);
  if (error) return json({ error: "query_failed" }, 500);

  const byPlayer = new Map<string, any>();
  for (const r of records ?? []) {
    const cur = byPlayer.get(r.player_id) ?? {
      nickname: (r as any).players?.nickname ?? "玩家",
      frame: (r as any).players?.equipped_frame ?? null,
      title: (r as any).players?.equipped_title ?? null,
      pixel: (r as any).players?.equipped_pixel ?? null,
      points: 0, steps: 0, walk_km: 0, cycle_km: 0, dates: new Set<string>(),
    };
    cur.points += r.points; cur.steps += r.steps;
    cur.walk_km += Number(r.walk_km); cur.cycle_km += Number(r.cycle_km);
    if (r.points > 0) cur.dates.add(r.record_date);
    byPlayer.set(r.player_id, cur);
  }
  const rows = [...byPlayer.values()]
    .map((r) => ({ nickname: r.nickname, frame: r.frame, title: r.title, pixel: r.pixel, points: r.points, steps: r.steps,
      walk_km: Math.round(r.walk_km * 10) / 10, cycle_km: Math.round(r.cycle_km * 10) / 10, active_days: r.dates.size }))
    .sort((a, b) => b.points - a.points || b.steps - a.steps);
  return json({ range, from, to: today, rows });
});
