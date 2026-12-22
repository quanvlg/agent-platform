#!/usr/bin/env bats
# scripts/ai/finalize.sh: nhả khoá, gắn nhãn kết quả, ghi sổ cái.

load helper

setup() {
  setup_fake_github
  export NOW=1796083200 RUN_ID=111 ISSUE_NUMBER=7 MODE=plan
  export RUN_URL="https://github.com/o/r/actions/runs/111" REASON=""
  seed_lock 111 7 1796083000 3000
  echo ai:running > "$FAKE_GH_STATE/labels/7"
  L="$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl"
}

@test "success: nhả khoá, ai:done, comment ghi chế độ, ghi sổ cái" {
  export RESULT=success
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  lacks_label 7 ai:running
  grep -qF "AI đã xong (plan). Run: $RUN_URL" "$FAKE_GH_STATE/comments/7"
  [ "$(grep -c '^---$' "$FAKE_GH_STATE/comments/7")" = "1" ]
  [ "$(jq -r .result "$L")" = "success" ]
  [ "$(jq -r .task "$L")" = "7" ]
  [ "$(jq -r .mode "$L")" = "plan" ]
  [ "$(jq -r .duration_s "$L")" = "200" ]
}

@test "failure: ai:failed và comment có lý do + link run" {
  export RESULT=failure REASON="verify: failure"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  lacks_label 7 ai:running
  grep -q "verify: failure" "$FAKE_GH_STATE/comments/7"
  grep -q "$RUN_URL" "$FAKE_GH_STATE/comments/7"
  [ "$(jq -r .result "$L")" = "failure" ]
}

@test "cancelled được tính là failed" {
  export RESULT=cancelled REASON="agent: cancelled"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

# Không giữ khoá thì không đổi nhãn, không comment.
untouched() {
  has_label 7 ai:running && lacks_label 7 ai:done && lacks_label 7 ai:failed \
    && [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

@test "khoá thuộc run khác: không xoá, không đụng nhãn, thoát 1" {
  seed_lock 999 3 500 3000
  export RESULT=success
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ "$(lock_field run_id)" = 999 ]
  untouched
  grep -qF "không giữ khoá" <<<"$output"
}

@test "gắn nhãn lỗi: khoá vẫn được nhả trước, thoát 1" {
  export RESULT=success FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "sổ cái lỗi: chỉ cảnh báo, thoát 0" {
  export RESULT=success FAKE_GH_FAIL="PUT repos/o/r/contents/ledger/2026-12.jsonl=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  [[ "$output" == *"sổ cái"* ]]
}

@test "RESULT không hợp lệ: thoát 2, không đụng gì" {
  export RESULT=maybe
  run "$AI/finalize.sh"
  [ "$status" -eq 2 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "comment khi thành công lỗi: khoá đã nhả, nhãn đúng, vẫn ghi sổ cái, thoát 1" {
  export RESULT=success FAKE_GH_FAIL="POST repos/o/r/issues/7/comments=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  lacks_label 7 ai:running
  [ "$(jq -r .result "$L")" = "success" ]
}

@test "gắn kết quả mới thì gỡ kết quả còn lại" {
  for c in success:ai:done:ai:failed failure:ai:failed:ai:done; do
    export RESULT="${c%%:*}"
    new="$(cut -d: -f2,3 <<<"$c")" old="$(cut -d: -f4,5 <<<"$c")"
    printf 'ai:running\n%s\n' "$old" > "$FAKE_GH_STATE/labels/7"
    seed_lock 111 7 1796083000 3000
    run "$AI/finalize.sh"
    [ "$status" -eq 0 ]
    has_label 7 "$new"
    lacks_label 7 "$old"
  done
}

@test "lỗi khi gỡ kết quả còn lại: khoá đã nhả, báo lỗi, thoát 1" {
  printf 'ai:running\nai:failed\n' > "$FAKE_GH_STATE/labels/7"
  export RESULT=success FAKE_GH_FAIL="DELETE repos/o/r/issues/7/labels/ai:failed=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  grep -qF "::error::Không gỡ được nhãn ai:failed" <<<"$output"
}

@test "không có khoá (chạy lại lẻ job): không đụng nhãn, thoát 1, vẫn ghi sổ cái" {
  rm "$FAKE_GH_STATE/refs/locks_ai"
  export RESULT=failure REASON="agent: failure"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  untouched
  [ "$(jq -r .run_id "$L")" = 111 ]
}

@test "inspect lỗi một lần: vẫn nhả được khoá của mình, gắn nhãn, báo lỗi" {
  export RESULT=success FAKE_GH_FAIL_ONCE="GET repos/o/r/git/ref/locks/ai=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:done
  lacks_label 7 ai:running
  grep -qF "Không đọc được khoá" <<<"$output"
}

@test "inspect lỗi kéo dài: không coi là không có khoá, không đụng nhãn, thoát 1" {
  export RESULT=success FAKE_GH_FAIL="GET repos/o/r/git/ref/locks/ai=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
  untouched
  grep -qF "Không nhả được khoá" <<<"$output"
}

@test "gắn nhãn kết quả lỗi: giữ ai:running và nhãn cũ để janitor dọn" {
  printf 'ai:running\nai:failed\n' > "$FAKE_GH_STATE/labels/7"
  export RESULT=success FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=500"
  run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:running
  has_label 7 ai:failed
}

@test "nhả khoá trước khi đụng nhãn" {
  export RESULT=success
  run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  release="$(grep -n '^DELETE repos/o/r/git/refs/locks/ai$' "$FAKE_GH_STATE/calls" | cut -d: -f1)"
  label="$(grep -nE '^(POST|DELETE) repos/o/r/issues/7/labels' "$FAKE_GH_STATE/calls" | head -n 1 | cut -d: -f1)"
  [ "$release" -lt "$label" ]
}
