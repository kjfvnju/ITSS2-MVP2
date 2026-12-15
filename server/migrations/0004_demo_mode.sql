-- No.12: Chế độ Demo – bật trong Cài đặt thì hiện màn hình tạo giao dịch giả (spec 14)
alter table users add column demo_mode boolean not null default false;
