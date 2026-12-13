-- 家具玩具商店 v6
alter table shop_items drop constraint if exists shop_items_kind_check;
alter table shop_items add constraint shop_items_kind_check check (kind in ('frame','title','hair_color','face','outfit','hat','glasses','pet','pet_accessory','hair_style','accessory','furniture'));
insert into shop_items (item_key, kind, label, price, sort_order) values
('furn_cat_tree_s','furniture','小貓跳台',300,101),
('furn_cat_tree_m','furniture','中貓跳台',600,102),
('furn_cat_tree_l','furniture','大貓跳台',1000,103),
('furn_cat_tree_lux','furniture','豪華貓跳台',1500,104),
('furn_dog_ball','furniture','彈力球',200,105),
('furn_dog_rope','furniture','甩繩玩具',300,106),
('furn_dog_bone','furniture','大骨頭',200,107),
('furn_cat_yarn','furniture','毛線球',150,108),
('furn_cat_tunnel','furniture','貓隧道',400,109),
('furn_water_fountain','furniture','飲水機',500,110)
on conflict (item_key) do update set kind=excluded.kind,label=excluded.label,price=excluded.price,sort_order=excluded.sort_order;
