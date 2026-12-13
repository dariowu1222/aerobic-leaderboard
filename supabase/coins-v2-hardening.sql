-- 有氧排行榜 v2 安全補強（可重複執行，不影響捷徑與現有金幣）
-- 背景：coins-v2 的函式預設 EXECUTE 給 PUBLIC。雖然各表已開 RLS 且無 anon policy，
-- 直接用 anon key 呼叫 RPC 寫入會被 RLS 擋下，但仍建議收回權限，只留 service_role
-- （Edge Functions shop / leaderboard 都是用 service_role 呼叫，不受影響）。
-- 在 Supabase Dashboard → SQL Editor 貼上執行一次即可。

revoke execute on function public.award_coins(uuid, int, text, text) from public, anon, authenticated;
revoke execute on function public.settle_coins() from public, anon, authenticated;
revoke execute on function public.buy_item(text, text) from public, anon, authenticated;
revoke execute on function public.equip_item(text, text, text) from public, anon, authenticated;

grant execute on function public.award_coins(uuid, int, text, text) to service_role;
grant execute on function public.settle_coins() to service_role;
grant execute on function public.buy_item(text, text) to service_role;
grant execute on function public.equip_item(text, text, text) to service_role;
