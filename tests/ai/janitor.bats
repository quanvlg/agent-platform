#!/usr/bin/env bats
# scripts/ai/janitor.sh: dọn khoá quá hạn và issue kẹt ở ai:running.

load helper

setup() {
  setup_fake_github
  export NOW=10000 JANITOR_RECHECK_SECONDS=0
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

# stub <tên lệnh> <thân bash>: đặt lệnh giả trước PATH.
stub() {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/usr/bin/env bash\n%s\n' "$2" > "$BATS_TEST_TMPDIR/bin/$1"
  chmod +x "$BATS_TEST_TMPDIR/bin/$1"
  [[ ":$PATH:" == *":$BATS_TEST_TMPDIR/bin:"* ]] || export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}
# in_wait <thân bash>: chạy trong lúc janitor chờ trước khi đọc lại.
in_wait() { stub sleep "echo \"\$1\" >> \"$BATS_TEST_TMPDIR/slept\"; $1"; }
labels() { sort "$FAKE_GH_STATE/labels/$1" 2>/dev/null | paste -sd , -; }

# Issue 7 còn ai:running nhưng khoá đã được nhả: finalize đang chạy dở, hoặc đã chết.
released() {
  echo 7 > "$FAKE_GH_STATE/open_issues"
  echo ai:running > "$FAKE_GH_STATE/labels/7"
}

@test "finalize vừa nhả khoá, gắn xong nhãn trong lúc janitor chờ: giữ ai:done, không comment" {
  released
  in_wait "echo ai:done > '$FAKE_GH_STATE/labels/7'"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7)" = ai:done ]
  [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

@test "finalize chết thật sau khi nhả khoá: chờ xong vẫn ai:running thì chuyển sang ai:failed" {
  seed_running 9000
  export FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=500"
  RUN_ID=111 RUN_ATTEMPT=1 ISSUE_NUMBER=7 MODE=plan RESULT=success RUN_URL=u run "$AI/finalize.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  rm -f "$FAKE_GH_STATE/comments/7"
  unset FAKE_GH_FAIL
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7)" = ai:failed ]
  grep -q janitor "$FAKE_GH_STATE/comments/7"
}

@test "chờ 30 giây đúng một lần dù nhiều issue kẹt; không có issue nghi kẹt thì không chờ" {
  unset JANITOR_RECHECK_SECONDS
  in_wait :
  seed_running 9000
  echo in_progress > "$FAKE_GH_STATE/runs/111"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$BATS_TEST_TMPDIR/slept" ]
  printf '7\n8\n9\n' > "$FAKE_GH_STATE/open_issues"
  echo ai:running | tee "$FAKE_GH_STATE/labels/8" > "$FAKE_GH_STATE/labels/9"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/slept")" = 30 ]
  [ "$(labels 7),$(labels 8),$(labels 9)" = ai:running,ai:failed,ai:failed ]
}

@test "trong lúc chờ, run mới của chính issue đó lấy khoá: không đụng" {
  released
  in_wait "source '$BATS_TEST_DIRNAME/helper.bash'; seed_lock 222 7 9999 3000"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7)" = ai:running ]
  [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

@test "trong lúc chờ, issue khác lấy khoá: issue kẹt vẫn được dọn, issue kia giữ nguyên" {
  released
  in_wait "source '$BATS_TEST_DIRNAME/helper.bash'; seed_lock 222 8 9999 3000
printf '7\n8\n' > '$FAKE_GH_STATE/open_issues'; echo ai:running > '$FAKE_GH_STATE/labels/8'"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7),$(labels 8)" = ai:failed,ai:running ]
}

@test "chờ xong mà không đọc lại được khoá: không đổi nhãn nào, thoát 1" {
  released
  in_wait :
  stub gh "[[ ! -f '$BATS_TEST_TMPDIR/slept' || \"\$*\" != *git/ref/locks/ai* ]] || export FAKE_GH_FAIL=\"GET \$2=500\"
exec '$BATS_TEST_DIRNAME/fixtures/gh' \"\$@\""
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ -f "$BATS_TEST_TMPDIR/slept" ]
  [ "$(labels 7)" = ai:running ]
  [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

# after_release <thân bash>: chạy ngay sau khi janitor xoá xong khoá mồ côi. Có sẵn hàm
# take_lock <issue>: run 222 lấy khoá với commit mới.
after_release() {
  stub gh "take_lock() {
  jq -nc --argjson i \"\$1\" '{sha:\"moi\", tree:{sha:\"tree0\"}, message:({run_id:\"222\", issue:\$i, mode:\"plan\", started_at:9999, ttl:3000} | tojson)}' > '$FAKE_GH_STATE/commits/moi'
  echo moi > '$FAKE_GH_STATE/refs/locks_ai'
}
'$BATS_TEST_DIRNAME/fixtures/gh' \"\$@\" || exit \$?
[[ \"\$*\" != *'DELETE repos/o/r/git/refs/locks/ai'* ]] || { $1; }"
}

@test "vừa nhả khoá mồ côi thì run mới của chính issue đó lấy khoá: không đụng" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  in_wait :
  after_release "take_lock 7"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$BATS_TEST_TMPDIR/slept" ]
  [ "$(lock_field run_id)" = 222 ]
  [ "$(labels 7)" = ai:running ]
  [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

@test "vừa nhả khoá mồ côi thì issue khác lấy khoá, hoặc API còn trả khoá vừa xoá: vẫn dọn" {
  local c
  for c in "take_lock 8" "echo clock > '$FAKE_GH_STATE/refs/locks_ai'"; do
    seed_running 9000
    rm -f "$FAKE_GH_STATE/comments/7"
    echo completed > "$FAKE_GH_STATE/runs/111"
    after_release "$c"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ "$(labels 7)" = ai:failed ]
    grep -q janitor "$FAKE_GH_STATE/comments/7"
  done
}

@test "vừa nhả khoá mồ côi mà không đọc lại được khoá: không đổi nhãn, thoát 1" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  stub gh "[[ -f '$FAKE_GH_STATE/refs/locks_ai' || \"\$*\" != *git/ref/locks/ai* ]] || export FAKE_GH_FAIL=\"GET \$2=500\"
exec '$BATS_TEST_DIRNAME/fixtures/gh' \"\$@\""
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ "$(labels 7)" = ai:running ]
  [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

@test "xoá khoá mồ côi bị lỗi: không đổi nhãn issue nào, thoát 1; lần sau dọn được" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  printf '7\n9\n' > "$FAKE_GH_STATE/open_issues"
  echo ai:running > "$FAKE_GH_STATE/labels/9"
  FAKE_GH_FAIL="DELETE repos/o/r/git/refs/locks/ai=500" run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  kept
  [ "$(labels 9)" = ai:running ]
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7),$(labels 9)" = ai:failed,ai:failed ]
}
