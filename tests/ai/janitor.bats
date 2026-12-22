#!/usr/bin/env bats
# scripts/ai/janitor.sh: dọn khoá quá hạn và issue kẹt ở ai:running.

load helper

setup() {
  setup_fake_github
  export NOW=10000
}

@test "không có khoá, không issue kẹt: không làm gì" {
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  run grep -c '^DELETE\|^POST' "$FAKE_GH_STATE/calls"
  [ "$output" = "0" ]
}

@test "run giữ khoá đã kết thúc: nhả khoá, issue -> ai:failed kèm comment" {
  seed_lock 111 7 9000 3000
  echo completed > "$FAKE_GH_STATE/runs/111"
  echo 7 > "$FAKE_GH_STATE/open_issues"
  echo ai:running > "$FAKE_GH_STATE/labels/7"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:failed
  lacks_label 7 ai:running
  grep -q "janitor" "$FAKE_GH_STATE/comments/7"
}

@test "run không còn (404): coi như đã kết thúc" {
  seed_lock 111 7 9000 3000
  echo ai:running > "$FAKE_GH_STATE/labels/7"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:failed
}

@test "run đang chạy, chưa quá TTL: giữ nguyên" {
  seed_lock 111 7 9000 3000
  echo in_progress > "$FAKE_GH_STATE/runs/111"
  echo 7 > "$FAKE_GH_STATE/open_issues"
  echo ai:running > "$FAKE_GH_STATE/labels/7"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:running
  lacks_label 7 ai:failed
}

@test "quá TTL mà run còn chạy: giữ khoá, thoát 1, issue vẫn ai:running" {
  seed_lock 111 7 1000 3000
  echo in_progress > "$FAKE_GH_STATE/runs/111"
  echo 7 > "$FAKE_GH_STATE/open_issues"
  echo ai:running > "$FAKE_GH_STATE/labels/7"
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:running
  lacks_label 7 ai:failed
  [ ! -f "$FAKE_GH_STATE/comments/7" ]
  [[ "$output" == *"::error::"*"run 111"*"Owner huỷ run"* ]]
}

@test "issue kẹt ở ai:running mà không giữ khoá: -> ai:failed" {
  echo 9 > "$FAKE_GH_STATE/open_issues"
  echo ai:running > "$FAKE_GH_STATE/labels/9"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  has_label 9 ai:failed
  lacks_label 9 ai:running
}

@test "issue đã được finalize gỡ ai:running trong lúc janitor chạy: không gắn ai:failed" {
  seed_lock 111 7 9000 3000
  echo completed > "$FAKE_GH_STATE/runs/111"
  echo ai:done > "$FAKE_GH_STATE/labels/7"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  lacks_label 7 ai:failed
}
