// 商店+信箱：GET 看金幣/已擁有/裝備/信箱未領；POST {action:"buy"|"equip"|"mailbox_claim", item_key?, kind?}
// Authorization: Bearer <upload_token>（跟捷徑同一組 token，朋友不用多記東西）
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function sha256(text: string) {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const token = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!token) return json({ error: "missing_token" }, 401);
  const tokenHash = await sha256(token);
  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

  // 開商店前先結算，昨日/上週獎勵自動入帳（冪等，重複呼叫安全）
  await supabase.rpc("settle_coins");

  if (req.method === "POST") {
    const body = await req.json().catch(() => ({}));
    if (body.action === "buy") {
      const { data, error } = await supabase.rpc("buy_item", { p_token_hash: tokenHash, p_item_key: String(body.item_key ?? "") });
      if (error) return json({ error: "buy_failed" }, 500);
      return json(data);
    }
    if (body.action === "equip") {
      const { data, error } = await supabase.rpc("equip_item", {
        p_token_hash: tokenHash, p_kind: String(body.kind ?? ""), p_item_key: body.item_key ?? null,
      });
      if (error) return json({ error: "equip_failed" }, 500);
      return json(data);
    }
    if (body.action === "mailbox_claim") {
      const { data, error } = await supabase.rpc("claim_mailbox", { p_token_hash: tokenHash });
      if (error) return json({ error: "claim_failed" }, 500);
      return json(data);
    }
    return json({ error: "bad_action" }, 400);
  }

  const { data: player } = await supabase.from("players")
    .select("id, nickname, coins, equipped_frame, equipped_title, equipped_pixel, is_active")
    .eq("token_hash", tokenHash).maybeSingle();
  if (!player || !player.is_active) return json({ error: "invalid_token" }, 403);
  const [{ data: items }, { data: owned }, { data: ledger }, { data: mail }] = await Promise.all([
    supabase.from("shop_items").select("item_key, kind, label, price").order("sort_order"),
    supabase.from("player_items").select("item_key").eq("player_id", player.id),
    supabase.from("coin_ledger").select("amount, reason, period_key, created_at")
      .eq("player_id", player.id).order("created_at", { ascending: false }).limit(10),
    supabase.from("mailbox").select("id, amount, title, created_at")
      .eq("player_id", player.id).is("claimed_at", null).order("created_at", { ascending: false }),
  ]);
  return json({
    nickname: player.nickname, coins: player.coins,
    equipped_frame: player.equipped_frame, equipped_title: player.equipped_title, equipped_pixel: player.equipped_pixel ?? {},
    items: items ?? [], owned: (owned ?? []).map((o: any) => o.item_key), recent: ledger ?? [],
    mailbox: mail ?? [],
  });
});
