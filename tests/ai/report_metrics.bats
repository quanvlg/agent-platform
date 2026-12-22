#!/usr/bin/env bats
# scripts/ai/report.sh: bảy chỉ số của DESIGN_v2 "Đối soát và đo lường".

setup() {
  AI="$BATS_TEST_DIRNAME/../../scripts/ai"
  export NOW=1798761600   # 2027-01-01T00:00:00Z
  L="$BATS_TEST_TMPDIR/2026-12.jsonl"
  C="$BATS_TEST_TMPDIR/owner.csv"
  : > "$L"
  echo 'issue,minutes_owner,minutes_self,manual_edit,merged,merged_at,reverted' > "$C"
}

# led <issue> <mode> <run_id> <attempt> <result> <tokens> [số vòng có usage, mặc định 1] [rounds, mặc định như trước]
led() {
  jq -nc --argjson t "$1" --arg m "$2" --arg r "$3" --argjson a "$4" --arg res "$5" \
    --argjson tok "$6" --argjson n "${7:-1}" --argjson rounds "${8:-${7:-1}}" \
    '{ts:(1796428800 + ($r | tonumber)), task:$t, mode:$m, run_id:$r, attempt:$a, result:$res, reason:"",
      duration_s:60, role:null, model:null, tokens:$tok, cost_usd:null, rounds:$rounds, verify_result:null,
      merged:null, manual_edit:null, reverted:null,
      usage:[range(1; $n + 1) | {role:"worker", round:., model:"m", input:1, output:1,
        cache_write:0, cache_read:0, result:"ok"}]}' >> "$L"
}

owner() { echo "$1" >> "$C"; }

report() { run "$AI/report.sh" "$L" "$C"; }

# row "<dòng Markdown>": có đúng dòng này trong output; sai thì in output.
row() { grep -qxF -- "$1" <<<"$output" || { echo "$output"; return 1; }; }
has() { grep -qF -- "$1" <<<"$output" || { echo "$output"; return 1; }; }
lacks() { if grep -qF -- "$1" <<<"$output"; then echo "$output"; return 1; fi; }

# Mười issue đủ số liệu: 8 merge, 6 xanh vòng đầu, 2 sửa tay trong 9 PR đã review.
full_batch() {
  local i
  for i in 1 2 3 4 5 6; do led "$i" build "$i" 1 success 1000; done
  for i in 7 8; do led "$i" build "$i" 1 success 1000 2; done
  for i in 9 10; do led "$i" build "$i" 1 failure 1000 2; done
  for i in 1 2 3 4 5 6; do owner "$i,10,40,false,true,2026-12-10,false"; done
  owner "7,20,40,true,true,2026-12-10,true"
  owner "8,20,40,false,true,2026-12-10,false"
  owner "9,25,40,true,false,,"
  owner "10,25,40,,false,,"
}

@test "đủ số liệu: in đúng bảy chỉ số, tính cả issue thất bại" {
  full_batch
  report
  [ "$status" -eq 0 ]
  row '| Chỉ số | Tử số | Mẫu số | Giá trị | Ngưỡng | Kết quả |'
  row '| Hoàn thành | 8 | 10 | 80% | ≥ 8/10 | Đạt |'
  row '| Xanh vòng đầu | 6 | 10 | 60% | ≥ 6/10 | Đạt |'
  row '| Sửa tay | 2 | 9 | 22.22% | ≤ 30% | Đạt |'
  row '| Thời gian Owner | 150 phút | 10 | 15 phút | ≤ 15 phút mỗi issue | Đạt |'
  row '| Tiết kiệm | 150 phút | 400 phút | 62.5% | ≥ 30% | Đạt |'
  row '| Token mỗi PR merge | 10000 | 8 | 1250 | Ghi làm mốc, đợt sau không tăng | Chưa đủ dữ liệu (chưa có mốc so sánh) |'
  row '| Revert 14 ngày | 1 | 8 | 12.5% | Báo cả tử số và mẫu số | Chưa đủ dữ liệu (DESIGN không đặt ngưỡng) |'
  [ "$(grep -c '^| ' <<<"$output")" -eq 8 ]
}

@test "dưới ngưỡng thì Không đạt" {
  led 1 build 1 1 failure 10 2
  owner "1,15.01,20,true,false,,"
  report
  [ "$status" -eq 0 ]
  row '| Hoàn thành | 0 | 1 | 0% | ≥ 8/10 | Không đạt |'
  row '| Xanh vòng đầu | 0 | 1 | 0% | ≥ 6/10 | Không đạt |'
  row '| Sửa tay | 1 | 1 | 100% | ≤ 30% | Không đạt |'
  row '| Thời gian Owner | 15.01 phút | 1 | 15.01 phút | ≤ 15 phút mỗi issue | Không đạt |'
  row '| Tiết kiệm | 15.01 phút | 20 phút | 24.95% | ≥ 30% | Không đạt |'
}

@test "mẫu số 0: ghi không có dữ liệu, không ghi 0%" {
  report
  [ "$status" -eq 0 ]
  [ "$(grep -c '| không có dữ liệu |' <<<"$output")" -eq 7 ]
  [ "$(grep -c '| Chưa đủ dữ liệu' <<<"$output")" -eq 7 ]
  lacks '| 0% |'
}

@test "không PR nào merge: token và revert không có mẫu số" {
  led 1 build 1 1 failure 500
  owner "1,5,10,,false,,"
  report
  [ "$status" -eq 0 ]
  has '| Sửa tay | 0 | 0 | không có dữ liệu |'
  has '| Token mỗi PR merge | 500 | 0 | không có dữ liệu |'
  has '| Revert 14 ngày | 0 | 0 | không có dữ liệu |'
}

@test "issue chạy nhiều lần: đếm một issue, token cộng mọi lần kể cả thất bại" {
  led 1 plan 1 1 success 100 0
  led 1 build 2 1 failure 200 1
  led 1 build 2 2 success 300 1
  led 1 build 3 1 success 400 1
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  has '| Hoàn thành | 1 | 1 |'
  has '| Token mỗi PR merge | 1000 | 1 | 1000 |'
  # Lần build đầu thất bại thì không phải xanh vòng đầu, dù chạy lại đã xanh.
  has '| Xanh vòng đầu | 0 | 1 | 0% |'
  has 'Số issue: 1'
  has 'Số lần chạy: 4 (1 không thành công)'
}

@test "thứ tự lần chạy theo ts, không theo thứ tự dòng" {
  led 1 build 5 1 success 10 1
  led 1 build 4 1 failure 10 1
  owner "1,5,10,false,true,2026-12-10,false"
  report
  has '| Xanh vòng đầu | 0 | 1 | 0% |'
}

@test "xanh vòng đầu tính theo rounds: chạy hai vòng mà thiếu usage vòng hai thì không xanh" {
  led 1 build 1 1 success null 1 2
  led 2 build 2 1 success null 0 1
  owner "1,5,10,false,true,2026-12-10,false"
  owner "2,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  has '| Xanh vòng đầu | 1 | 2 | 50% |'
}

@test "xanh vòng đầu: rounds 0, null, thiếu hoặc sai kiểu thì ghi thiếu, dù usage có vòng 1" {
  local v
  for v in 0 null '"1"' 1.5; do
    : > "$L"
    led 1 build 1 1 success 100 1 "$v"
    report
    [ "$status" -eq 0 ]
    has '| Xanh vòng đầu | 0 (thiếu 1 issue) | 1 | chưa tính được |'
  done
  # Lần build đầu thất bại thì chắc chắn không xanh, không cần rounds.
  : > "$L"
  led 1 build 1 1 failure 100 1 0
  report
  has '| Xanh vòng đầu | 0 | 1 | 0% |'
}

@test "token null: ghi thiếu N dòng, không tính như 0" {
  led 1 build 1 1 success 700
  led 1 plan 2 1 failure null 0
  led 1 plan 3 1 cancelled null 0
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  has '| Token mỗi PR merge | 700 (thiếu 2 dòng) | 1 | chưa tính được |'
}

@test "chỉ chạy lại finalize: thành công với 0 token mà thiếu dòng attempt trước thì ghi thiếu" {
  owner "1,5,10,false,true,2026-12-10,false"
  led 1 build 1 2 success 0 0 0
  report
  [ "$status" -eq 0 ]
  has '| Token mỗi PR merge | không có số liệu (thiếu 1 dòng) | 1 | chưa tính được |'
  # Có dòng attempt 1 thì 0 là đúng: attempt 2 không gọi model.
  led 1 build 1 1 success 900 1
  report
  has '| Token mỗi PR merge | 900 | 1 | 900 |'
  # Thất bại trước khi gọi model: 0 là số thật.
  led 1 build 2 1 failure 0 0 0
  report
  has '| Token mỗi PR merge | 900 | 1 | 900 |'
}

@test "mọi token đều null: tử số không in 0" {
  led 1 build 1 1 success null
  owner "1,5,10,false,true,2026-12-10,false"
  report
  has '| Token mỗi PR merge | không có số liệu (thiếu 1 dòng) | 1 | chưa tính được |'
}

@test "dòng cũ thiếu attempt, usage, tokens vẫn đọc được" {
  echo '{"ts":1796428800,"task":1,"mode":"build","run_id":"1","result":"success"}' >> "$L"
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  has '| Hoàn thành | 1 | 1 | 100% |'
  has '| Xanh vòng đầu | 0 (thiếu 1 issue) | 1 | chưa tính được |'
  has 'thiếu 1 dòng'
}

@test "trùng (run_id, attempt) chỉ tính một lần; thiếu attempt coi là 1" {
  led 1 build 1 1 success 100
  led 1 build 1 1 success 100
  echo '{"ts":1796428900,"task":1,"mode":"build","run_id":1,"result":"success","tokens":100}' >> "$L"
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  has '| Token mỗi PR merge | 100 | 1 | 100 |'
  has 'bỏ 2 dòng trùng'
}

@test "dòng reconciled không có issue: vẫn tính thiếu token, không thành issue mới" {
  led 1 build 1 1 success 100
  echo '{"ts":1796428900,"task":null,"mode":null,"run_id":"9","attempt":1,"result":"failure","reason":"reconciled","tokens":null,"rounds":null,"usage":[]}' >> "$L"
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  has '| Hoàn thành | 1 | 1 |'
  has '| Token mỗi PR merge | 100 (thiếu 1 dòng) |'
  has '| Xanh vòng đầu | 1 (thiếu 1 dòng không có issue) | 1 | chưa tính được |'
}

@test "issue chỉ có trong sổ cái vẫn nằm trong mẫu số và bị ghi thiếu" {
  led 1 build 1 1 success 100
  led 2 build 2 1 failure 100
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  row '| Hoàn thành | 1 (thiếu 1 issue) | 2 | chưa tính được | ≥ 8/10 | Chưa đủ dữ liệu |'
  has '| Thời gian Owner | 5 phút (thiếu 1 issue) | 2 | chưa tính được |'
  has '| Sửa tay | 0 | 1 (thiếu 1 issue) | chưa tính được |'
  has '| Token mỗi PR merge | 200 | 1 (thiếu 1 issue) | chưa tính được |'
}

@test "issue chỉ có trong CSV: xanh vòng đầu và token đều ghi thiếu" {
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 0 ]
  has '| Hoàn thành | 1 | 1 | 100% |'
  has '| Xanh vòng đầu | 0 (thiếu 1 issue) | 1 | chưa tính được |'
  has '| Token mỗi PR merge | không có số liệu (thiếu 1 issue) | 1 | chưa tính được |'
}

@test "ô CSV trống là thiếu, không phải 0 hay false" {
  led 1 build 1 1 success 100
  owner "1,,,,true,,"
  report
  [ "$status" -eq 0 ]
  has '| Sửa tay | 0 | 0 (thiếu 1 issue) | không có dữ liệu |'
  has '| Thời gian Owner | không có số liệu (thiếu 1 issue) | 1 | chưa tính được |'
  has '| Tiết kiệm | không có số liệu (thiếu 1 issue) | không có số liệu (thiếu 1 issue) | không có dữ liệu |'
  has '| Revert 14 ngày | 0 | 0 (thiếu 1 issue) | không có dữ liệu |'
}

@test "PR chưa đủ 14 ngày: không vào mẫu số, kể cả khi đã revert" {
  led 1 build 1 1 success 100
  led 2 build 2 1 success 100
  led 3 build 3 1 success 100
  owner "1,5,10,false,true,2026-12-18T00:00:00Z,false"
  owner "2,5,10,false,true,2026-12-18T00:00:01Z,true"
  owner "3,5,10,false,true,2026-12-18,false"   # chỉ có ngày: tính từ cuối ngày
  report
  [ "$status" -eq 0 ]
  has '| Revert 14 ngày | 0 | 1 (còn 2 PR chưa đủ 14 ngày) | 0% |'
}

@test "PR đủ 14 ngày mà chưa ghi reverted: thiếu" {
  led 1 build 1 1 success 100
  owner "1,5,10,false,true,2026-12-01,"
  report
  has '| Revert 14 ngày | 0 (thiếu 1 issue) | 1 | chưa tính được |'
}

@test "nhận nhiều file sổ cái, CSV có BOM, CRLF và TRUE/FALSE" {
  led 1 build 1 1 success 100
  L2="$BATS_TEST_TMPDIR/2027-01.jsonl"
  echo '{"ts":1798761600,"task":1,"mode":"build","run_id":"8","attempt":1,"result":"success","tokens":50}' > "$L2"
  printf '\357\273\277issue,minutes_owner,minutes_self,manual_edit,merged,merged_at,reverted\r\n1,5,10,FALSE,TRUE,2026-12-10,FALSE\r\n\r\n' > "$C"
  run "$AI/report.sh" "$L" "$L2" "$C"
  [ "$status" -eq 0 ]
  has '| Token mỗi PR merge | 150 | 1 | 150 |'
}

@test "CSV sai: thoát 1, chỉ rõ dòng, không in bảng và không chép nội dung" {
  local bad
  for bad in 'x,1,1,false,true,2026-12-10,false' '1,-5,1,false,true,2026-12-10,false' \
    '1,1,1,mat-khau,true,2026-12-10,false' '1,1,1,false,true,2026-02-30,false' \
    '1,1,1,false,true,2027-02-01,false' '1,1,1,false,true,2026-12-10' \
    '1,1,1,false,false,2026-12-10,false' '1,1,1,false,false,,true'; do
    echo 'issue,minutes_owner,minutes_self,manual_edit,merged,merged_at,reverted' > "$C"
    owner "$bad"
    report
    [ "$status" -eq 1 ] || { echo "nhận: $bad"; return 1; }
    has 'CSV dòng 2'
    lacks '| Hoàn thành'
    lacks 'mat-khau'
  done
}

@test "CSV trùng issue hoặc sai tiêu đề: thoát 1" {
  owner "1,5,10,false,true,2026-12-10,false"
  owner "1,5,10,false,true,2026-12-10,false"
  report
  [ "$status" -eq 1 ]
  has 'CSV dòng 3'
  echo 'issue,merged' > "$C"
  report
  [ "$status" -eq 1 ]
  has 'CSV dòng 1'
}

@test "sổ cái có dòng hỏng: thoát 1, chỉ rõ dòng" {
  led 1 build 1 1 success 100
  echo '{"ts":1,' >> "$L"
  report
  [ "$status" -eq 1 ]
  has 'sổ cái dòng 2'
  lacks '| Hoàn thành'
}

@test "sai tham số hoặc không có file: thoát 2" {
  run "$AI/report.sh"
  [ "$status" -eq 2 ]
  run "$AI/report.sh" "$L"
  [ "$status" -eq 2 ]
  run "$AI/report.sh" "$BATS_TEST_TMPDIR/khong-co" "$C"
  [ "$status" -eq 2 ]
}
