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
