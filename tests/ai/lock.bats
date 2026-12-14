#!/usr/bin/env bats
# scripts/ai/lock.sh: khoá nguyên tử bằng ref refs/locks/ai.

load helper

setup() { setup_fake_github; export NOW=1000; }

@test "acquire khi trống: tạo ref, metadata đủ trường" {
  run "$AI/lock.sh" acquire 111 7 plan 3000
  [ "$status" -eq 0 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
  [ "$(lock_field run_id)" = "111" ]
  [ "$(lock_field issue)" = "7" ]
  [ "$(lock_field mode)" = "plan" ]
  [ "$(lock_field started_at)" = "1000" ]
  [ "$(lock_field ttl)" = "3000" ]
}

@test "acquire khi đã có khoá: thoát 3, khoá cũ giữ nguyên" {
  seed_lock 999 3 500 3000
  run "$AI/lock.sh" acquire 111 7 plan 3000
  [ "$status" -eq 3 ]
  [ "$(lock_field run_id)" = "999" ]
}

@test "acquire gặp lỗi API: thoát 1, không tạo ref" {
  export FAKE_GH_FAIL="POST repos/o/r/git/commits=500"
  run "$AI/lock.sh" acquire 111 7 plan 3000
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "inspect khi không có khoá: thoát 4" {
  run "$AI/lock.sh" inspect
  [ "$status" -eq 4 ]
}

@test "inspect in JSON gồm sha và metadata" {
  seed_lock 999 3 500 3000
  run "$AI/lock.sh" inspect
  [ "$status" -eq 0 ]
  [ "$(jq -r .sha <<<"$output")" = "clock" ]
  [ "$(jq -r .run_id <<<"$output")" = "999" ]
  [ "$(jq -r .issue <<<"$output")" = "3" ]
}

@test "release bởi đúng run: xoá ref" {
  seed_lock 111 7 500 3000
  run "$AI/lock.sh" release 111
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "release bởi run khác: thoát 5, không xoá" {
  seed_lock 999 3 500 3000
  run "$AI/lock.sh" release 111
  [ "$status" -eq 5 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "release khi không có khoá: thoát 0" {
  run "$AI/lock.sh" release 111
  [ "$status" -eq 0 ]
}

@test "release-stale với sha khớp: xoá" {
  seed_lock 999 3 500 3000
  run "$AI/lock.sh" release-stale clock
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "release-stale với sha đã đổi: thoát 5, không xoá" {
  seed_lock 999 3 500 3000
  run "$AI/lock.sh" release-stale cOTHER
  [ "$status" -eq 5 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "lệnh không hợp lệ: thoát 2" {
  run "$AI/lock.sh" bogus
  [ "$status" -eq 2 ]
}
