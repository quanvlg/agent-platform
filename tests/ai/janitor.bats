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
  [[ "$output" == *"::error::"*"run 111"*"Owner huỷ run"* ]] || return 1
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

# Khoá còn nguyên, issue vẫn ai:running, không có comment.
kept() {
  [ -f "$FAKE_GH_STATE/refs/locks_ai" ] && has_label 7 ai:running \
    && lacks_label 7 ai:failed && [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

# seed_running <started_at>: khoá của issue 7 (run 111), issue đang ai:running.
seed_running() {
  seed_lock 111 7 "$1" 3000
  echo 7 > "$FAKE_GH_STATE/open_issues"
  echo ai:running > "$FAKE_GH_STATE/labels/7"
}

@test "quá TTL, mọi trạng thái khác completed: giữ khoá" {
  seed_running 1000
  for s in queued in_progress waiting pending requested; do
    echo "$s" > "$FAKE_GH_STATE/runs/111"
    run "$AI/janitor.sh"
    [ "$status" -eq 1 ]
    kept
  done
}

@test "quá TTL, API lỗi 500: giữ khoá, báo ::error::" {
  seed_running 1000
  export FAKE_GH_FAIL="GET repos/o/r/actions/runs/111=500"
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  kept
  [[ "$output" == *"::error::"*"run 111"*"Owner huỷ run"* ]] || return 1
}

@test "chưa quá TTL, API lỗi 500: giữ khoá, thoát 1" {
  seed_running 9000
  export FAKE_GH_FAIL="GET repos/o/r/actions/runs/111=500"
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  kept
}

@test "phản hồi không có status: không coi là đã xong" {
  : > "$FAKE_GH_STATE/runs/111"
  seed_running 9000
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  kept
  seed_running 1000
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  kept
}

@test "quá TTL, run đã kết thúc hoặc 404: nhả khoá" {
  for s in completed gone; do
    seed_running 1000
    rm -f "$FAKE_GH_STATE/runs/111"
    [ "$s" = gone ] || echo "$s" > "$FAKE_GH_STATE/runs/111"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
    has_label 7 ai:failed
  done
}

@test "khoá đổi chủ sau khi janitor đọc: không xoá" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  # gh bọc ngoài: lúc janitor hỏi trạng thái run thì run khác đã lấy khoá.
  mkdir "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/gh" <<SH
#!/usr/bin/env bash
if [[ "\$*" == *actions/runs/111* ]]; then
  cp "$FAKE_GH_STATE/commits/clock" "$FAKE_GH_STATE/commits/other"
  echo other > "$FAKE_GH_STATE/refs/locks_ai"
fi
exec "$BATS_TEST_DIRNAME/fixtures/gh" "\$@"
SH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$FAKE_GH_STATE/refs/locks_ai")" = other ]
  kept
}

@test "chuyển sang ai:failed thì gỡ ai:done" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  printf 'ai:running\nai:done\n' > "$FAKE_GH_STATE/labels/7"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  lacks_label 7 ai:done
}

@test "lỗi khi gỡ ai:done: khoá đã nhả, báo lỗi, thoát 1" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  printf 'ai:running\nai:done\n' > "$FAKE_GH_STATE/labels/7"
  export FAKE_GH_FAIL="DELETE repos/o/r/issues/7/labels/ai:done=500"
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:failed
  grep -qF "::error::Không gỡ được nhãn ai:done" <<<"$output"
}

# orphan <mode> <nhãn...>: khoá của run đã kết thúc, issue 7 không có ai:running.
orphan() {
  seed_lock 111 7 9000 3000
  if [ "$1" = build ]; then
    jq '.message |= (fromjson | .mode="build" | tojson)' "$FAKE_GH_STATE/commits/clock" > "$BATS_TEST_TMPDIR/c"
    cp "$BATS_TEST_TMPDIR/c" "$FAKE_GH_STATE/commits/clock"
  fi
  echo completed > "$FAKE_GH_STATE/runs/111"
  shift
  : > "$FAKE_GH_STATE/labels/7"
  [ $# -eq 0 ] || printf '%s\n' "$@" > "$FAKE_GH_STATE/labels/7"
}

@test "khoá mồ côi, issue chưa có ai:running: gỡ nhãn kích hoạt theo mode, ai:failed, comment" {
  for c in plan build; do
    rm -f "$FAKE_GH_STATE/comments/7"
    orphan "$c" "ai:$c"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
    has_label 7 ai:failed
    lacks_label 7 "ai:$c"
    grep -q janitor "$FAKE_GH_STATE/comments/7"
  done
}

@test "khoá mồ côi, issue mất hết nhãn hoặc còn kết quả cũ kèm nhãn kích hoạt: vẫn ai:failed" {
  orphan plan
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  orphan plan ai:plan ai:done
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  lacks_label 7 ai:done
  lacks_label 7 ai:plan
}

@test "finalize đã xử lý xong (ai:done hoặc ai:failed, không còn nhãn kích hoạt): không đụng" {
  for done_label in ai:done ai:failed; do
    orphan plan "$done_label"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ "$(cat "$FAKE_GH_STATE/labels/7")" = "$done_label" ]
    [ ! -f "$FAKE_GH_STATE/comments/7" ]
  done
}

@test "khoá mồ côi mà không đọc được nhãn: thoát 1, không đổi nhãn" {
  orphan plan ai:plan
  export FAKE_GH_FAIL="GET repos/o/r/issues/7/labels=500"
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ "$(cat "$FAKE_GH_STATE/labels/7")" = ai:plan ]
}
