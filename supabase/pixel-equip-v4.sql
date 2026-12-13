-- 像素換裝支援：equipped_pixel jsonb 存各 kind 目前裝備
alter table public.players add column if not exists equipped_pixel jsonb not null default '{}'::jsonb;

create or replace function public.equip_item(p_token_hash text, p_kind text, p_item_key text)
returns jsonb language plpgsql as $$
declare v_player public.players%rowtype;
begin
  select * into v_player from public.players where token_hash = p_token_hash and is_active;
  if not found then return jsonb_build_object('ok', false, 'error', 'invalid_token'); end if;
  if p_kind not in ('frame','title','hair_color','face','outfit','hat','glasses','pet','pet_accessory') then
    return jsonb_build_object('ok', false, 'error', 'bad_kind');
  end if;
  if p_item_key is not null and not exists (
    select 1 from public.player_items pi join public.shop_items si using (item_key)
     where pi.player_id = v_player.id and pi.item_key = p_item_key and si.kind = p_kind) then
    return jsonb_build_object('ok', false, 'error', 'not_owned');
  end if;
  update public.players set
    equipped_frame = case when p_kind = 'frame' then p_item_key else equipped_frame end,
    equipped_title = case when p_kind = 'title' then p_item_key else equipped_title end,
    equipped_pixel = case
      when p_kind in ('frame','title') then equipped_pixel
      when p_item_key is null then equipped_pixel - p_kind
      else jsonb_set(coalesce(equipped_pixel,'{}'::jsonb), array[p_kind], to_jsonb(p_item_key))
    end
   where id = v_player.id;
  return jsonb_build_object('ok', true);
end $$;

revoke execute on function public.equip_item(text,text,text) from public, anon, authenticated;
grant execute on function public.equip_item(text,text,text) to service_role;
