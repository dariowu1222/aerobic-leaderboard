-- 結算回補：沒人開排行榜那幾天也補結算（ledger 防重複發）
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
      perform public.award_coins(r.player_id, v_daily[r.rn], 'daily_top5', v_day::text);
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
        perform public.award_coins(r.player_id, v_weekly[r.rn], 'weekly_top5', v_week_start::text);
      end loop;
    end if;
  end loop;

  for r in select distinct player_id from public.daily_records where steps >= 10000 loop
    perform public.award_coins(r.player_id, 100, 'title_10000_steps', 'once');
  end loop;
  for r in select player_id from public.daily_records group by player_id having sum(steps) >= 100000 loop
    perform public.award_coins(r.player_id, 100, 'title_100k_total', 'once');
  end loop;
end $$;
