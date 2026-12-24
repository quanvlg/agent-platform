#!/usr/bin/env bats
# scripts/ai/ledger.sh: ghi một dòng JSON vào ledger/YYYY-MM.jsonl trên nhánh ledger.

load helper

setup() {
  setup_fake_github
  export NOW=1796083200   # 2026-12-01T00:00:00Z
  F="$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl"
}

@test "file chưa có: tạo file với một dòng" {
  run "$AI/ledger.sh" '{"task":7,"run_id":"r7","result":"success"}'
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$F" | tr -d ' ')" = "1" ]
  [ "$(jq -r .task "$F")" = "7" ]
}

@test "file đã có: giữ dòng cũ, thêm dòng mới ở cuối" {
  mkdir -p "$(dirname "$F")"
  echo '{"task":1}' > "$F"
  run "$AI/ledger.sh" '{"task":2,"run_id":"r2"}'
  [ "$status" -eq 0 ]
  [ "$(sed -n 1p "$F")" = '{"task":1}' ]
  [ "$(sed -n 2p "$F")" = '{"task":2,"run_id":"r2"}' ]
}

@test "dòng không phải JSON: thoát 2, không ghi" {
  run "$AI/ledger.sh" 'not json'
  [ "$status" -eq 2 ]
  [ ! -f "$F" ]
}

@test "xung đột 409 một lần: thử lại và thành công" {
  export FAKE_GH_FAIL_ONCE="PUT repos/o/r/contents/ledger/2026-12.jsonl=409"
  run "$AI/ledger.sh" '{"task":3,"run_id":"r3"}'
  [ "$status" -eq 0 ]
  [ "$(jq -r .task "$F")" = "3" ]
  [ "$(grep -c '^PUT' "$FAKE_GH_STATE/calls")" = "2" ]
}

@test "lỗi kéo dài: thoát 1 sau số lần thử giới hạn" {
  export FAKE_GH_FAIL="PUT repos/o/r/contents/ledger/2026-12.jsonl=500"
  run "$AI/ledger.sh" '{"task":3,"run_id":"r3"}'
  [ "$status" -eq 1 ]
  [ "$(grep -c '^PUT' "$FAKE_GH_STATE/calls")" = "3" ]
}

seed() { mkdir -p "$(dirname "$F")"; printf '%s\n' "$@" > "$F"; }
puts() { grep -c '^PUT' "$FAKE_GH_STATE/calls" || true; }

@test "cùng run_id và attempt: bỏ qua, không ghi" {
  seed '{"task":1,"run_id":"9001","attempt":2}'
  run "$AI/ledger.sh" '{"task":1,"run_id":"9001","attempt":2,"result":"success"}'
  [ "$status" -eq 0 ]
  case "$output" in *"đã có, bỏ qua"*) ;; *) return 1 ;; esac
  [ "$(wc -l < "$F" | tr -d ' ')" = "1" ]
  [ "$(puts)" = "0" ]
}

@test "cùng run_id khác attempt, hoặc run_id khác: ghi thêm" {
  seed '{"run_id":"9001","attempt":1}'
  run "$AI/ledger.sh" '{"run_id":"9001","attempt":2}'
  [ "$status" -eq 0 ]
  run "$AI/ledger.sh" '{"run_id":"900","attempt":1}'
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$F" | tr -d ' ')" = "3" ]
}

@test "dòng cũ thiếu attempt coi là 1; run_id số và chuỗi là một" {
  seed '{"run_id":"9001"}' '{"run_id":9002,"attempt":"1"}'
  run "$AI/ledger.sh" '{"run_id":"9001","attempt":1}'
  [ "$status" -eq 0 ]
  run "$AI/ledger.sh" '{"run_id":"9002"}'
  [ "$status" -eq 0 ]
  [ "$(puts)" = "0" ]
  run "$AI/ledger.sh" '{"run_id":"9001","attempt":2}'
  [ "$status" -eq 0 ]
  [ "$(puts)" = "1" ]
}

@test "dòng cũ hỏng trong sổ cái không chặn kiểm trùng và được giữ nguyên" {
  seed 'hỏng {' '[1]' '{"run_id":"9001"}'
  run "$AI/ledger.sh" '{"run_id":"9001"}'
  [ "$status" -eq 0 ]
  [ "$(puts)" = "0" ]
  run "$AI/ledger.sh" '{"run_id":"9002"}'
  [ "$status" -eq 0 ]
  [ "$(sed -n 1p "$F")" = 'hỏng {' ]
  [ "$(wc -l < "$F" | tr -d ' ')" = "4" ]
}

@test "dòng mới không có run_id hoặc không phải object: thoát 2, không gọi API" {
  for line in '{"task":1}' '{"run_id":""}' '{"run_id":null}' '[1]' '5' '{"run_id":"a"} {"run_id":"b"}'; do
    run "$AI/ledger.sh" "$line"
    [ "$status" -eq 2 ]
  done
  [ ! -f "$FAKE_GH_STATE/calls" ]
}

@test "409 rồi thấy run khác đã ghi đúng dòng đó: bỏ qua, không ghi lần hai" {
  # gh bọc ngoài: ở lần PUT đầu, "run khác" ghi dòng trùng rồi trả 409.
  seed '{"run_id":"1"}'
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/gh" <<'GH'
#!/usr/bin/env bash
if [[ " $* " == *" -X PUT "* && ! -f "$FAKE_GH_STATE/raced" ]]; then
  touch "$FAKE_GH_STATE/raced"
  echo "PUT raced" >> "$FAKE_GH_STATE/calls"
  echo '{"run_id":"9001","attempt":1,"by":"other"}' >> "$RACE_FILE"
  echo "gh: Conflict (HTTP 409)" >&2
  exit 1
fi
exec "$REAL_FAKE_GH" "$@"
GH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  export RACE_FILE="$F" REAL_FAKE_GH="$BATS_TEST_DIRNAME/fixtures/gh"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  run "$AI/ledger.sh" '{"run_id":"9001","attempt":1}'
  [ "$status" -eq 0 ]
  case "$output" in *"đã có, bỏ qua"*) ;; *) return 1 ;; esac
  [ "$(grep -c '"9001"' "$F")" = "1" ]
  [ "$(puts)" = "1" ]
}

# gh bọc ngoài: GET nội dung trả đúng $FAKE_GET, các lời gọi khác về gh giả.
fake_get() {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/gh" <<'GH'
#!/usr/bin/env bash
if [[ "$*" == "api repos/o/r/contents/"* ]]; then
  echo "GET contents" >> "$FAKE_GH_STATE/calls"
  printf '%s\n' "$FAKE_GET"
  exit 0
fi
exec "$REAL_FAKE_GH" "$@"
GH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  export FAKE_GET="$1" REAL_FAKE_GH="$BATS_TEST_DIRNAME/fixtures/gh"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

@test "nội dung đọc về không dùng được: thoát 1 ngay, không PUT, không thử lại" {
  for body in \
    '{"sha":"s","size":2000000,"encoding":"none","content":""}' \
    '{"sha":"s","size":10,"encoding":"base64","content":""}' \
    '{"sha":"s","size":10,"encoding":"base64","content":null}' \
    '{"sha":"s","size":10,"encoding":"base64","content":"\n"}' \
    '{"sha":"s","size":10,"content":"e30K"}' \
    '{"sha":"s","size":10,"encoding":"base64","content":"!!!!"}' \
    '{"sha":"s","size":10,"encoding":"base64","content":"e30"}' \
    '{"sha":"s","encoding":"base64","content":""}' \
    '[{"name":"x"}]'; do
    rm -f "$FAKE_GH_STATE/calls"
    fake_get "$body"
    run "$AI/ledger.sh" '{"run_id":"9001"}'
    [ "$status" -eq 1 ]
    case "$output" in *"Không đọc được nội dung sổ cái"*) ;; *) echo "$body: $output"; return 1 ;; esac
    [ "$(cat "$FAKE_GH_STATE/calls")" = "GET contents" ]
    [ ! -f "$F" ]
  done
}

@test "file rỗng thật (size 0): vẫn ghi được" {
  mkdir -p "$(dirname "$F")"
  : > "$F"
  sha="$(shasum "$F" | cut -c1-40)"
  fake_get "{\"sha\":\"$sha\",\"size\":0,\"encoding\":\"base64\",\"content\":\"\"}"
  run "$AI/ledger.sh" '{"run_id":"9001"}'
  [ "$status" -eq 0 ]
  [ "$(cat "$F")" = '{"run_id":"9001"}' ]
}

@test "file theo .ts của dòng, thiếu .ts thì theo now" {
  run "$AI/ledger.sh" '{"run_id":"a","ts":1793491200}'   # 2026-11-01
  [ "$status" -eq 0 ]
  [ -f "$FAKE_GH_STATE/files/ledger/ledger/2026-11.jsonl" ]
  [ ! -f "$F" ]
  run "$AI/ledger.sh" '{"run_id":"b"}'
  [ "$status" -eq 0 ]
  [ -f "$F" ]
}

@test ".ts không phải số nguyên: thoát 2, không gọi API" {
  for ts in '"1796083200"' 1.5 null -1 1e20 '{}'; do
    run "$AI/ledger.sh" "{\"run_id\":\"a\",\"ts\":$ts}"
    [ "$status" -eq 2 ]
  done
  [ ! -f "$FAKE_GH_STATE/calls" ]
}

@test "sổ cũ khoảng 300 KB: ghi thêm được, giữ nguyên dòng cũ" {
  mkdir -p "$(dirname "$F")"
  awk 'BEGIN { p = sprintf("%280s", ""); gsub(/ /, "x", p); for (i = 1; i <= 1000; i++) printf "{\"run_id\":\"old%d\",\"p\":\"%s\"}\n", i, p }' > "$F"
  [ "$(wc -c < "$F")" -gt 290000 ]
  cp "$F" "$BATS_TEST_TMPDIR/before"
  run "$AI/ledger.sh" '{"run_id":"new"}'
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$F" | tr -d ' ')" = 1001 ]
  head -n 1000 "$F" | cmp - "$BATS_TEST_TMPDIR/before"
  [ "$(tail -n 1 "$F")" = '{"run_id":"new"}' ]
}

@test "sổ cũ khoảng 800 KB: đọc không chậm theo bình phương" {
  mkdir -p "$(dirname "$F")"
  awk 'BEGIN { p = sprintf("%780s", ""); gsub(/ /, "x", p); for (i = 1; i <= 1000; i++) printf "{\"run_id\":\"old%d\",\"p\":\"%s\"}\n", i, p }' > "$F"
  [ "$(wc -c < "$F")" -gt 790000 ]
  SECONDS=0
  run "$AI/ledger.sh" '{"run_id":"new"}'
  [ "$status" -eq 0 ]
  # Ngưỡng rộng: đúng thì vài giây; bỏ xuống dòng bằng gsub của jq thì trên một phút.
  [ "$SECONDS" -lt 40 ]
  [ "$(wc -l < "$F" | tr -d ' ')" = 1001 ]
}
