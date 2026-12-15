#!/bin/sh
# Kiểm thử tích hợp (No.20): chạy 2 luồng chính qua API của stack đang chạy.
#   NODE_ENV=development docker compose up -d   (development: cookie không Secure, curl gửi được qua http)
#   sh scripts/smoke.sh [http://127.0.0.1:8081]
# Mỗi lần chạy tạo 1 tài khoản mới (smoke-<giờ>@test.vn). Dòng FAIL = lỗi, ghi vào cột 問題点 kèm lệnh để tái hiện.
B=${1:-http://127.0.0.1:8081}
J=$(mktemp)
EMAIL="smoke-$(date +%s)@test.vn"
fails=0
c() { m=$1; p=$2; shift 2; curl -s -b "$J" -c "$J" -X "$m" -H 'content-type: application/json' "$B$p" "$@"; }
check() { # check <tên> <chuỗi phải có> <response>
  case "$3" in *"$2"*) echo "ok   $1" ;; *) echo "FAIL $1: cần '$2', nhận: $(echo "$3" | head -c 300)"; fails=$((fails + 1)) ;; esac
}

check "health" '"ok":true' "$(c GET /api/health)"
check "đăng ký" '"ok":true' "$(c POST /api/auth/register -d "{\"email\":\"$EMAIL\",\"password\":\"matkhau123\"}")"

echo "--- Luồng 1: ngân sách → khoản chi lớn → đánh giá nhanh → cộng đồng → điều chỉnh"
check "đặt ngân sách" '"ok":true' "$(c PUT /api/budgets -d '{"total":4000000,"categories":[{"category_id":1,"amount":1800000,"is_essential":true},{"category_id":5,"amount":500000,"is_essential":false},{"category_id":6,"amount":400000,"is_essential":false}]}')"
EV=$(mktemp)
curl -s -N -b "$J" "$B/api/events" > "$EV" & SSE=$!
sleep 1
check "ghi khoản chi lớn" '"category_id"' "$(c POST /api/transactions -d '{"amount":1200000,"note":"sua laptop"}')"
sleep 1; kill $SSE 2>/dev/null
check "SSE: giao dịch mới" 'transaction.created' "$(cat "$EV")"
check "SSE: gợi ý đánh giá nhanh" '"reason":"big_expense"' "$(cat "$EV")"
check "đánh giá nhanh" '"level"' "$(c GET /api/quick-check)"
check "cộng đồng: lọc vượt ngân sách" '"difficulty_type":"over_budget"' "$(c GET '/api/community/posts?difficulty_type=over_budget')"
check "cộng đồng: tìm mẹo theo từ khoá" '"tag"' "$(c GET '/api/community/tips?q=tr%E1%BB%A9ng&all=true')"
check "chuyển hạn mức" '"ok":true' "$(c POST /api/budgets/transfer -d '{"from":6,"to":1,"amount":100000}')"
check "ngân sách sau điều chỉnh" '"amount":1900000' "$(c GET /api/budgets)"

echo "--- Luồng 2: ngân hàng / demo / nhập nhanh → tự phân loại → dashboard → biểu đồ → lịch sử"
check "bật demo" '"demo_mode":true' "$(c PATCH /api/me -d '{"demo_mode":true}')"
check "demo: Grab tự vào Đi lại" '"category_id":3' "$(c POST /api/demo/transactions -d '{"direction":"out","amount":42000,"content":"GRAB*TRIP"}')"
check "nhập nhanh: tự đoán Ăn uống" '"category_id":1' "$(c POST /api/transactions -d '{"amount":35000,"note":"tra sua tocotoco"}')"
LINK=$(c POST /api/bank-links -d '{"provider":"sepay"}')
check "tạo liên kết SePay" '"api_key"' "$LINK"
KEY=$(echo "$LINK" | sed -n 's/.*"api_key":"\([0-9a-f]*\)".*/\1/p')
HOOK='{"id":1001,"gateway":"MBBank","transactionDate":"2026-12-16 12:00:00","accountNumber":"0123456789","content":"THANH TOAN QR HIGHLANDS","transferType":"out","transferAmount":45000,"accumulated":2000000}'
check "webhook SePay" '"success":true' "$(c POST /api/webhooks/sepay -H "authorization: Apikey $KEY" -d "$HOOK")"
c POST /api/webhooks/sepay -H "authorization: Apikey $KEY" -d "$HOOK" >/dev/null
check "webhook gửi lại không ghi trùng" '"count":2' "$(c GET '/api/transactions/sum?category_id=1')"   # trà sữa + Highlands 1 lần
check "webhook sai key bị chặn" '"success":false' "$(c POST /api/webhooks/sepay -H 'authorization: Apikey sai' -d "$HOOK")"
check "dashboard" '"logged_today":true' "$(c GET /api/summary)"
check "biểu đồ tuần" '"by_day"' "$(c GET '/api/stats?period=week')"
check "lịch sử nhóm Đi lại" '"category_id":3' "$(c GET '/api/transactions?category_id=3')"
check "tổng kết tuần" '"badges"' "$(c GET /api/review/weekly)"

echo "--- Nhắc ghi chép"
check "bật nhắc 21:30" '"reminder_time":"21:30"' "$(c PATCH /api/me -d '{"reminder_enabled":true,"reminder_time":"21:30"}')"

rm -f "$J" "$EV"
echo "--- $fails lỗi"
[ "$fails" -eq 0 ]
