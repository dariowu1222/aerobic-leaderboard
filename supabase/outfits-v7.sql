insert into shop_items (item_key, kind, label, price, sort_order) values
('set_noble_head','accessory','貴族套裝-頭',600,201),('set_noble_body','outfit','貴族套裝-身體',900,202),('set_noble_acc','accessory','貴族套裝-配件',500,203),
('set_greek_head','accessory','希臘套裝-頭',500,204),('set_greek_body','outfit','希臘套裝-身體',800,205),('set_greek_acc','accessory','希臘套裝-配件',400,206),
('set_gentle_head','accessory','紳士套裝-頭',400,207),('set_gentle_body','outfit','紳士套裝-身體',700,208),('set_gentle_acc','accessory','紳士套裝-配件',300,209),
('set_lady_head','accessory','淑女套裝-頭',400,210),('set_lady_body','outfit','淑女套裝-身體',700,211),('set_lady_acc','accessory','淑女套裝-配件',300,212),
('set_napo_head','accessory','拿破崙套裝-頭',800,213),('set_napo_body','outfit','拿破崙套裝-身體',1200,214),('set_napo_acc','accessory','拿破崙套裝-配件',600,215),
('set_armor_head','accessory','盔甲套裝-頭',800,216),('set_armor_body','outfit','盔甲套裝-身體',1200,217),('set_armor_acc','accessory','盔甲套裝-配件',600,218)
on conflict (item_key) do update set kind=excluded.kind,label=excluded.label,price=excluded.price,sort_order=excluded.sort_order;
