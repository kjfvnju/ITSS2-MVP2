-- No.19: nhắc ghi chép nhẹ nhàng, mặc định tắt. Giờ theo giờ Việt Nam.
alter table users add column reminder_enabled boolean not null default false;
alter table users add column reminder_time time not null default '20:00';
