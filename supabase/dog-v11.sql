insert into shop_items(item_key,kind,label,price,sort_order) values
('furn_dog_course_s','furniture','小障礙賽道',300,200),
('furn_dog_course_m','furniture','中障礙賽道',600,201),
('furn_dog_course_l','furniture','大障礙賽道',1000,202),
('furn_dog_course_lux','furniture','豪華障礙賽道',1800,203),
('furn_dog_launcher','furniture','自動丟球機',800,204)
on conflict (item_key) do update set label=excluded.label,price=excluded.price;
