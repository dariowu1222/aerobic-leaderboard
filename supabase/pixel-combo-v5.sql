-- 商品結構調整：頭髮造型（髮型+髮色+帽子）/臉/配件/衣服
alter table public.shop_items drop constraint if exists shop_items_kind_check;
alter table public.shop_items add constraint shop_items_kind_check
  check (kind in ('frame','title','hair_color','face','outfit','hat','glasses','pet','pet_accessory','hair_style','accessory'));
insert into public.shop_items (item_key, kind, label, price, sort_order) values
  ('hairstyle_pink_twintail_cat','hair_style','粉雙馬尾貓耳',300,201),
  ('hairstyle_blue_long_beanie','hair_style','藍長髮毛帽',300,202),
  ('hairstyle_gold_bun_crown','hair_style','金丸子頭皇冠',800,203),
  ('hairstyle_purple_curly','hair_style','紫捲髮',250,204),
  ('hairstyle_silver_spiky','hair_style','銀白刺蝟頭',250,205),
  ('accessory_sunglasses','accessory','墨鏡',200,211),
  ('accessory_heart_glasses','accessory','愛心眼鏡',250,212)
on conflict (item_key) do update set kind=excluded.kind,label=excluded.label,price=excluded.price,sort_order=excluded.sort_order;
