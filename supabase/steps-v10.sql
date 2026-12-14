-- 有氧排行榜 v10：取消計分，直接比步數（手動填的打七折）
-- 在 Supabase Dashboard → SQL Editor 貼上執行一次即可，可重複執行。
-- 前提：先部署新版 upload（points 改存有效步數）與 leaderboard-v3（依有效步數排名），
--       再跑這支把舊紀錄的積分換算成有效步數，排行榜才會正確。
-- settle_coins 本來就依 points 排名，points 變成有效步數後，
-- 每日/每週前五名金幣自動改依步數發，不用改結算函式。

update public.daily_records
set points = round(steps * case when source = 'manual' then 0.7 else 1 end)::int
where points is distinct from
      round(steps * case when source = 'manual' then 0.7 else 1 end)::int;

comment on column public.daily_records.points is
  '有效步數：捷徑自動上傳全額、手動填的打七折；排行榜與金幣結算依此排名';
