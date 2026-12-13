-- 有氧排行榜 v2：金幣 + 頭像框 + 稱號牌（給長輩的簡單版）
-- 在 Supabase Dashboard → SQL Editor 貼上執行一次即可，可重複執行不重複發幣。
-- 不影響捷徑：upload 函式與 daily_records 完全不動。
-- 回朔：前端推回 backup-v1-basic 即可；後端新表留著不影響基本版，
--       真要清掉再執行檔尾註解的 drop（會刪掉金幣與已買物品，慎用）。

alter table public.players add column if not exists coins int not null default 0 check (coins >= 0);
alter table public.players add column if not exists equipped_frame text;
alter table public.players add column if not exists equipped_title text;

create table if not exists public.shop_items (
  item_key text primary key,
  kind text not null check (kind in ('frame','title')),
  label text not null,
  price int not null check (price > 0),
  sort_order int not null default 0
);

create table if not exists public.player_items (
  player_id uuid not null references public.players(id) on delete cascade,
  item_key text not null references public.shop_items(item_key),
  acquired_at timestamptz not null default now(),
  primary key (player_id, item_key)
);

-- 金幣帳本：unique(player, reason, period) 保證同一獎勵只發一次，結算跑幾次都安全
create table if not exists public.coin_ledger (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references public.players(id) on delete cascade,
  amount int not null,
  reason text not null,
  period_key text not null,
  created_at timestamptz not null default now(),
  unique (player_id, reason, period_key)
);

alter table public.shop_items enable row level security;
alter table public.player_items enable row level security;
alter table public.coin_ledger enable row level security;
-- 同基本版：不建 anon policy，只能走 Edge Functions（service role）

insert into public.shop_items (item_key, kind, label, price, sort_order) values
  ('frame_silver','frame','銀框',100,1),
  ('frame_gold','frame','金框',300,2),
  ('frame_crown','frame','皇冠框',800,3),
  ('title_walker','title','健走達人',150,4),
  ('title_vitality','title','活力滿滿',300,5),
  ('title_champion','title','冠軍',800,6)
on conflict (item_key) do update set label=excluded.label, price=excluded.price, sort_order=excluded.sort_order;

-- 發幣（冪等）：已發過就回 false，不重複加
create or replace function public.award_coins(p_player uuid, p_amount int, p_reason text, p_period text)
returns boolean language plpgsql as $$
begin
  insert into public.coin_ledger(player_id, amount, reason, period_key)
  values (p_player, p_amount, p_reason, p_period)
  on conflict (player_id, reason, period_key) do nothing;
  if not found then return false; end if;
  update public.players set coins = coins + p_amount where id = p_player;
  return true;
end $$;

-- 結算：昨日每日前五 + 上一個完整週（週一~週日）前五 + 成就稱號
-- 只結算 2026-12-13（含）之後的期間，避免補發測試期資料。
-- 由 shop / leaderboard 函式在有人開頁時呼叫，長輩不用按領取、自動入帳。
create or replace function public.settle_coins()
returns void language plpgsql as $$
declare
  v_today date := (now() at time zone 'Asia/Taipei')::date;
  v_yesterday date := v_today - 1;
  v_week_start date := date_trunc('week', v_today)::date - 7;  -- 上週一
  v_week_end date := v_week_start + 6;                          -- 上週日
  r record;
  v_daily int[] := array[50,40,30,20,10];
  v_weekly int[] := array[200,160,120,80,50];
begin
  if v_yesterday >= date '2026-12-13' then
    for r in
      select player_id, row_number() over (order by points desc, steps desc) as rn
      from public.daily_records
      where record_date = v_yesterday and points > 0
      order by points desc, steps desc limit 5
    loop
      perform public.award_coins(r.player_id, v_daily[r.rn], 'daily_top5', v_yesterday::text);
    end loop;
  end if;

  if v_week_end >= date '2026-12-13' then
    for r in
      select player_id, row_number() over (order by sum(points) desc, sum(steps) desc) as rn
      from public.daily_records
      where record_date between v_week_start and v_week_end
      group by player_id having sum(points) > 0
      order by sum(points) desc, sum(steps) desc limit 5
    loop
      perform public.award_coins(r.player_id, v_weekly[r.rn], 'weekly_top5', v_week_start::text);
    end loop;
  end if;

  -- 成就（各 +100，一次）：萬步王 / 累計十萬步
  for r in select distinct player_id from public.daily_records where steps >= 10000 loop
    perform public.award_coins(r.player_id, 100, 'title_10000_steps', 'once');
  end loop;
  for r in select player_id from public.daily_records group by player_id having sum(steps) >= 100000 loop
    perform public.award_coins(r.player_id, 100, 'title_100k_total', 'once');
  end loop;
end $$;

-- 買東西（原子操作）：驗 token、扣幣、入袋、自動裝上，一次完成
create or replace function public.buy_item(p_token_hash text, p_item_key text)
returns jsonb language plpgsql as $$
declare
  v_player public.players%rowtype;
  v_item public.shop_items%rowtype;
begin
  select * into v_player from public.players
   where token_hash = p_token_hash and is_active for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'invalid_token'); end if;
  select * into v_item from public.shop_items where item_key = p_item_key;
  if not found then return jsonb_build_object('ok', false, 'error', 'no_item'); end if;
  if exists (select 1 from public.player_items where player_id = v_player.id and item_key = p_item_key) then
    return jsonb_build_object('ok', false, 'error', 'already_owned', 'coins', v_player.coins);
  end if;
  if v_player.coins < v_item.price then
    return jsonb_build_object('ok', false, 'error', 'not_enough', 'coins', v_player.coins, 'price', v_item.price);
  end if;
  insert into public.coin_ledger(player_id, amount, reason, period_key)
  values (v_player.id, -v_item.price, 'buy:' || p_item_key, 'once');
  insert into public.player_items(player_id, item_key) values (v_player.id, p_item_key);
  update public.players set coins = coins - v_item.price,
    equipped_frame = case when v_item.kind = 'frame' then p_item_key else equipped_frame end,
    equipped_title = case when v_item.kind = 'title' then p_item_key else equipped_title end
   where id = v_player.id returning coins into v_player.coins;
  return jsonb_build_object('ok', true, 'coins', v_player.coins, 'item_key', p_item_key);
end $$;

-- 換裝：只能裝自己有的；p_item_key 為 null = 卸下該類
create or replace function public.equip_item(p_token_hash text, p_kind text, p_item_key text)
returns jsonb language plpgsql as $$
declare v_player public.players%rowtype;
begin
  select * into v_player from public.players where token_hash = p_token_hash and is_active;
  if not found then return jsonb_build_object('ok', false, 'error', 'invalid_token'); end if;
  if p_kind not in ('frame','title') then return jsonb_build_object('ok', false, 'error', 'bad_kind'); end if;
  if p_item_key is not null and not exists (
    select 1 from public.player_items pi join public.shop_items si using (item_key)
     where pi.player_id = v_player.id and pi.item_key = p_item_key and si.kind = p_kind) then
    return jsonb_build_object('ok', false, 'error', 'not_owned');
  end if;
  update public.players set
    equipped_frame = case when p_kind = 'frame' then p_item_key else equipped_frame end,
    equipped_title = case when p_kind = 'title' then p_item_key else equipped_title end
   where id = v_player.id;
  return jsonb_build_object('ok', true);
end $$;

-- 回朔（慎用，會刪金幣與物品）：
-- drop function if exists public.settle_coins(), public.award_coins(uuid,int,text,text),
--   public.buy_item(text,text), public.equip_item(text,text,text);
-- drop table if exists public.coin_ledger, public.player_items, public.shop_items;
-- alter table public.players drop column if exists coins,
--   drop column if exists equipped_frame, drop column if exists equipped_title;
