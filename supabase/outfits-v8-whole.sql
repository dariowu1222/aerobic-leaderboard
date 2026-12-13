insert into shop_items (item_key, kind, label, price, sort_order) values
('set_noble','outfit','古歐洲貴族套裝',2000,201),('set_greek','outfit','希臘套裝',1700,202),('set_gentle','outfit','紳士套裝',1400,203),('set_lady','outfit','淑女套裝',1400,204),('set_napo','outfit','拿破崙套裝',2600,205),('set_armor','outfit','盔甲套裝',2600,206)
on conflict (item_key) do update set kind=excluded.kind,label=excluded.label,price=excluded.price,sort_order=excluded.sort_order;
delete from shop_items where item_key like 'set_%_head' or item_key like 'set_%_body' or item_key like 'set_%_acc';
