-- 信箱：結算/活動金幣先進信箱，一鍵領取入帳。含結算回補（沒人開那幾天也補）。
create table if not exists public.mailbox (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references public.players(id) on delete cascade,
  amount int not null,
  title text not null,
  reason text not null,
  period_key text not null,
  claimed_at timestamptz,
  created_at timestamptz not null default now(),
  unique (player_id, reason, period_key)
);
alter table public.mailbox enable row level security;

-- 發進信箱（冪等）：已直接入帳過（ledger 有紀錄）或已在信箱就不重複發
create or replace function public.award_mailbox(p_player uuid, p_amount int, p_title text, p_reason text, p_period text)
returns boolean language plpgsql as $$
begin
  if exists (select 1 from public.coin_ledger where player_id = p_player and reason = p_reason and period_key = p_period) then
    return false;
  end if;
  insert into public.mailbox(player_id, amount, title, reason, period_key)
  values (p_player, p_amount, p_title, p_reason, p_period)
  on conflict (player_id, reason, period_key) do nothing;
  return found;
end $$;

-- 結算改進信箱 + 回補最近 62 天每日 / 最近 9 週
create or replace function public.settle_coins()
returns void language plpgsql as $$
declare
  v_today date := (now() at time zone 'Asia/Taipei')::date;
  v_day date;
  v_week_start date;
  r record;
  v_daily int[] := array[50,40,30,20,10];
  v_weekly int[] := array[200,160,120,80,50];
begin
  for v_day in select generate_series(greatest(date '2026-12-13', v_today - 62), v_today - 1, interval '1 day')::date loop
    for r in
      select player_id, row_number() over (order by points desc, steps desc) as rn
      from public.daily_records
      where record_date = v_day and points > 0
      order by points desc, steps desc limit 5
    loop
      perform public.award_mailbox(r.player_id, v_daily[r.rn],
        to_char(v_day, 'MM/DD') || ' 每日第' || r.rn || '名獎勵', 'daily_top5', v_day::text);
    end loop;
  end loop;

  for v_week_start in
    select generate_series(
      greatest(date '2026-12-07', date_trunc('week', v_today)::date - 7 * 9),
      date_trunc('week', v_today)::date - 7,
      interval '7 days')::date
  loop
    if v_week_start + 6 >= date '2026-12-13' then
      for r in
        select player_id, row_number() over (order by sum(points) desc, sum(steps) desc) as rn
        from public.daily_records
        where record_date between v_week_start and v_week_start + 6
        group by player_id having sum(points) > 0
        order by sum(points) desc, sum(steps) desc limit 5
      loop
        perform public.award_mailbox(r.player_id, v_weekly[r.rn],
          to_char(v_week_start, 'MM/DD') || ' 那週第' || r.rn || '名獎勵', 'weekly_top5', v_week_start::text);
      end loop;
    end if;
  end loop;

  for r in select distinct player_id from public.daily_records where steps >= 10000 loop
    perform public.award_mailbox(r.player_id, 100, '萬步王成就獎勵', 'title_10000_steps', 'once');
  end loop;
  for r in select player_id from public.daily_records group by player_id having sum(steps) >= 100000 loop
    perform public.award_mailbox(r.player_id, 100, '累計十萬步成就獎勵', 'title_100k_total', 'once');
  end loop;
end $$;

-- 一鍵領取全部
create or replace function public.claim_mailbox(p_token_hash text)
returns jsonb language plpgsql as $$
declare
  v_player public.players%rowtype;
  v_total int;
  v_count int;
begin
  select * into v_player from public.players
   where token_hash = p_token_hash and is_active for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'invalid_token'); end if;
  select coalesce(sum(amount),0), count(*) into v_total, v_count
    from public.mailbox where player_id = v_player.id and claimed_at is null;
  if v_count = 0 then
    return jsonb_build_object('ok', true, 'claimed', 0, 'count', 0, 'coins', v_player.coins);
  end if;
  update public.mailbox set claimed_at = now()
   where player_id = v_player.id and claimed_at is null;
  update public.players set coins = coins + v_total where id = v_player.id
   returning coins into v_player.coins;
  insert into public.coin_ledger(player_id, amount, reason, period_key)
  values (v_player.id, v_total, 'mailbox_claim', gen_random_uuid()::text);
  return jsonb_build_object('ok', true, 'claimed', v_total, 'count', v_count, 'coins', v_player.coins);
end $$;

-- 活動發錢給所有人（Dario 在 SQL Editor 執行，period 同一個不會重複發）
-- 例：select public.grant_mailbox_all(100, '聖誕活動禮物', 'event_2026_xmas');
create or replace function public.grant_mailbox_all(p_amount int, p_title text, p_period text)
returns int language plpgsql as $$
declare v_n int;
begin
  insert into public.mailbox(player_id, amount, title, reason, period_key)
  select id, p_amount, p_title, 'event', p_period from public.players where is_active
  on conflict (player_id, reason, period_key) do nothing;
  get diagnostics v_n = row_count;
  return v_n;
end $$;

revoke execute on function public.award_mailbox(uuid,int,text,text,text) from public, anon, authenticated;
revoke execute on function public.claim_mailbox(text) from public, anon, authenticated;
revoke execute on function public.grant_mailbox_all(int,text,text) from public, anon, authenticated;
revoke execute on function public.settle_coins() from public, anon, authenticated;
