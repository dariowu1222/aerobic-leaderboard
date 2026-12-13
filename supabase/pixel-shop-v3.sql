-- 像素商店商品（Dario 2026-12-13 核准定價）
-- 擴充 shop_items kind，新增人類/寵物商品；基本款免費不進商店表
alter table public.shop_items drop constraint if exists shop_items_kind_check;
alter table public.shop_items add constraint shop_items_kind_check
  check (kind in ('frame','title','hair_color','face','outfit','hat','glasses','pet','pet_accessory'));

insert into public.shop_items (item_key, kind, label, price, sort_order) values
  ('hair_pink','hair_color','粉髮色',100,101),
  ('hair_blue','hair_color','藍髮色',100,102),
  ('hair_purple','hair_color','紫髮色',100,103),
  ('hair_blond','hair_color','金髮色',100,104),
  ('hair_silver','hair_color','銀白髮色',100,105),
  ('face_cat','face','貓嘴臉',80,111),
  ('face_wink','face','眨眼臉',80,112),
  ('face_star','face','星星眼',80,113),
  ('face_sleepy','face','想睡臉',80,114),
  ('outfit_dress','outfit','洋裝',300,121),
  ('outfit_suit','outfit','西裝',300,122),
  ('outfit_pajama','outfit','睡衣',200,123),
  ('outfit_cat_hoodie','outfit','貓咪連帽衣',400,124),
  ('outfit_christmas','outfit','聖誕裝',500,125),
  ('hat_beanie','hat','毛帽',150,131),
  ('hat_cat_ears','hat','貓耳髮箍',200,132),
  ('hat_crown','hat','皇冠',800,133),
  ('glasses_sunglasses','glasses','墨鏡',200,141),
  ('glasses_heart','glasses','愛心眼鏡',250,142),
  ('pet_black_cat','pet','黑貓',300,151),
  ('pet_tuxedo','pet','賓士貓',300,152),
  ('pet_calico','pet','三花貓',400,153),
  ('pet_siamese','pet','暹羅貓',500,154),
  ('pet_corgi','pet','柯基',500,155),
  ('pet_rabbit','pet','兔子',600,156),
  ('pet_hamster','pet','倉鼠',600,157),
  ('pet_panda','pet','熊貓',1000,158),
  ('petacc_bow','pet_accessory','蝴蝶結',100,161),
  ('petacc_scarf','pet_accessory','圍巾',150,162),
  ('petacc_cape','pet_accessory','小披風',250,163),
  ('petacc_sweater','pet_accessory','毛衣',300,164),
  ('petacc_sunglasses','pet_accessory','寵物墨鏡',200,165),
  ('petacc_crown','pet_accessory','小皇冠',600,166)
on conflict (item_key) do update set kind=excluded.kind, label=excluded.label, price=excluded.price, sort_order=excluded.sort_order;
