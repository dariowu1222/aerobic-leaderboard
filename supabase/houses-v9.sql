insert into shop_items (item_key, kind, label, price, sort_order) values
('house_cozy','furniture','溫馨高級木屋',3000,301),('house_stone','furniture','石頭屋',4000,302),('house_castle','furniture','城堡',8000,303),('house_modern','furniture','現代豪宅',10000,304)
on conflict (item_key) do update set kind=excluded.kind,label=excluded.label,price=excluded.price,sort_order=excluded.sort_order;
