-- Đặt lại tài khoản demo đúng kịch bản thuyết trình (tab DEMO: Linh hỏng xe, sửa 500.000đ).
-- Chạy lại trước MỖI lần tập và trước buổi thuyết trình (ngày giờ tính theo lúc chạy, giờ Việt Nam):
--   docker compose exec -T db psql -U postgres -d antam -v ON_ERROR_STOP=1 -v email=<email tài khoản demo> < scripts/demo-reset.sql
-- Chuẩn bị trước cho ngày mai: thêm  -v sau_ngay=1  (mốc "10 ngày nữa nhận tiền" tính từ ngày thuyết trình; mặc định 0 = hôm nay).
-- Chỉ đụng tới tài khoản có email đó (cộng đồng: thêm/làm mới 1 bài mẫu của tài khoản seed). Một transaction: lỗi thì không đổi gì.
--
-- Trạng thái sau khi chạy:
--   tiền vào tháng này 3.500.000, đã chi 2.600.000 → còn 900.000đ; 10 ngày nữa nhận tiền; chưa có khoản sửa xe
--   nhóm "cần thiết" duy nhất còn dư: Nhà ở & điện nước 100.000 (tiền điện chưa đóng)
--   6 nhóm đều có hạn mức, không nhóm nào chạm 80% (không hiện cảnh báo); Ăn uống chi nhiều nhất tháng (ăn ngoài)
--   13 khoản chi, trung bình 200.000 → khoản 500.000 không bị coi là "bất thường" nên app không tự nhảy sang Đánh giá nhanh
-- Sau Bước 1 (Demo: Tiền ra 500000, nội dung "SUA XE MAY", rồi chọn Đi lại): Đánh giá nhanh = 400.000 / 100.000 / 300.000,
-- 30.000đ mỗi ngày. Bước 5: gõ "mua rau" → app chọn sẵn Ăn uống (quy tắc đã học "rau").
\set ON_ERROR_STOP on
\if :{?sau_ngay}
\else
  \set sau_ngay 0
\endif
begin;

create temp table demo_ctx on commit drop as
select u.id as uid,
       (now() at time zone 'Asia/Ho_Chi_Minh')::date as today,
       date_trunc('month', now() at time zone 'Asia/Ho_Chi_Minh')::date as month_start
from users u where u.email = lower(:'email');

do $$ begin
  if (select count(*) from demo_ctx) <> 1 then raise exception 'Không tìm thấy tài khoản demo với email đã cho'; end if;
end $$;

-- Xoá sạch dữ liệu cũ của tài khoản demo (giao dịch, quy tắc đã học, ngân sách tháng này, liên kết ngân hàng)
delete from transactions where user_id = (select uid from demo_ctx);
delete from merchant_rules where user_id = (select uid from demo_ctx);
delete from budgets where user_id = (select uid from demo_ctx) and month = (select month_start from demo_ctx);
update bank_accounts set status = 'unlinked' where user_id = (select uid from demo_ctx) and status = 'active';

-- Kỳ nhận tiền: đúng 10 ngày sau ngày thuyết trình. Bật Demo, tắt nhắc ghi chép.
update users set monthly_income_day = extract(day from (select today from demo_ctx) + :sau_ngay + 10)::int,
                 demo_mode = true, reminder_enabled = false, exclude_topup = false
where id = (select uid from demo_ctx);

-- Ngân sách tháng: chia đủ 3.500.000 cho 6 nhóm, nhóm nào cũng dưới 80% (kể cả Ăn uống sau khi thêm 30k tiền rau).
-- Chỉ "Nhà ở & điện nước" là cần thiết, nếu không "Khoản cần thiết còn lại" sẽ khác 100.000.
-- Sau khi chọn Đi lại cho khoản sửa xe, Đi lại sẽ hiện "hơi vượt dự kiến" (650k / 200k).
insert into budgets (user_id, month, category_id, amount, is_essential)
select d.uid, d.month_start, c.id, x.amount, x.essential
from demo_ctx d
cross join (values (null::text, 3500000, false), ('food', 1500000, false), ('rent', 400000, true), ('transport', 200000, false),
                    ('study', 350000, false), ('shopping', 700000, false), ('fun', 350000, false))
  as x(code, amount, essential)
left join categories c on c.code = x.code;

-- Giao dịch trong tháng (lùi so với hôm nay; đầu tháng thì dồn về ngày 1)
insert into transactions (user_id, source, external_id, direction, amount, occurred_at, raw_content, category_id, category_confirmed)
select d.uid, 'demo', gen_random_uuid()::text, x.dir, x.amount,
       greatest(d.month_start + interval '8 hours', d.today - x.days_ago + make_interval(hours => x.hour))
         at time zone 'Asia/Ho_Chi_Minh',
       x.content, c.id, true
from demo_ctx d
cross join (values
  ('in',  3500000, 20, 9,  'BO ME GUI TIEN',          'income'),
  ('out',  100000, 19, 20, 'TIEN NUOC',               'rent'),
  ('out',  200000, 18, 10, 'WIFI THANG NAY',          'rent'),
  ('out',  250000, 16, 10, 'SACH TIENG NHAT',         'study'),
  ('out',  350000, 15, 19, 'LAU NUONG SINH NHAT BAN', 'food'),
  ('out',   80000, 14, 8,  'XANG PETROLIMEX',         'transport'),
  ('out',  200000, 12, 20, 'CGV CINEMA',              'fun'),
  ('out',  280000, 10, 19, 'BUFFET NUONG CUOI TUAN',  'food'),
  ('out',  550000, 9,  21, 'SHOPEE AO KHOAC',         'shopping'),
  ('out',   70000, 7,  18, 'GRAB*TRIP',               'transport'),
  ('out',  180000, 6,  12, 'GRABFOOD ORDER',          'food'),
  ('out',  150000, 4,  19, 'PIZZA HUT',               'food'),
  ('out',  120000, 2,  15, 'HIGHLANDS COFFEE',        'food'),
  ('out',   70000, 1,  12, 'PHO BO',                  'food')
) as x(dir, amount, days_ago, hour, content, code)
join categories c on c.code = x.code;

-- Bước 5: đã từng xếp "rau" vào Ăn uống → gõ "mua rau" app chọn sẵn nhóm
insert into merchant_rules (user_id, pattern, category_id, hits)
select uid, 'rau', (select id from categories where code = 'food'), 2 from demo_ctx;

-- Bước 3: bài "hỏng xe" lên đầu Cộng đồng (lọc Khoản chi bất ngờ), cách ứng phó nấu ăn chung được nhiều "Hữu ích" nhất
insert into posts (id, author_id, difficulty_type, expense_type, amount_range, need, body, status, created_at)
values ('00000000-0000-4000-a000-000000000221', '00000000-0000-4000-a000-000000000105', 'unexpected_expense',
        'device_broken', '200k-500k', 'meal_ideas',
        'Xe máy hỏng giữa tháng, sửa hết 450k. Còn hơn 10 ngày nữa mới có tiền, giờ phải ăn uống thật tiết kiệm. Mọi người xoay thế nào ạ?',
        'visible', now() - interval '1 day')
on conflict (id) do update set created_at = excluded.created_at, status = 'visible';

insert into solutions (id, post_id, author_id, tag, body, status, created_at) values
  ('00000000-0000-4000-a000-000000000321', '00000000-0000-4000-a000-000000000221', '00000000-0000-4000-a000-000000000102',
   'cheap_meal',
   'Mình cũng từng hỏng xe đúng lúc cuối tháng. Mình rủ 2 bạn cùng phòng nấu ăn chung, mỗi người góp 35k/ngày, rẻ hơn ăn ngoài cả nửa mà vẫn đủ chất.',
   'visible', now() - interval '20 hours'),
  ('00000000-0000-4000-a000-000000000322', '00000000-0000-4000-a000-000000000221', '00000000-0000-4000-a000-000000000107',
   'adjust_plan',
   'Mình tạm để Giải trí về 0 trong 10 ngày, dồn phần đó sang tiền ăn. Qua kỳ nhận tiền thì tính lại.',
   'visible', now() - interval '18 hours')
on conflict (id) do update set created_at = excluded.created_at, status = 'visible';

insert into solution_feedback (solution_id, user_id, helpful, applied_result)
select '00000000-0000-4000-a000-000000000321', u, true, 'worked'
from unnest(array['00000000-0000-4000-a000-000000000101', '00000000-0000-4000-a000-000000000103',
                  '00000000-0000-4000-a000-000000000104', '00000000-0000-4000-a000-000000000106']::uuid[]) as u
on conflict do nothing;

commit;
