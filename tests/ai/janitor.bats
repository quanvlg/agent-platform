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

# before_call <mẫu> <thân bash>: chạy một lần ngay trước lời gọi API đầu tiên khớp mẫu. after_call: ngay sau.
# Có sẵn hàm take_lock <issue>: run 222 lấy khoá với commit mới.
TAKE="take_lock() {
  jq -nc --argjson i \"\$1\" '{sha:\"moi\", tree:{sha:\"tree0\"}, message:({run_id:\"222\", issue:\$i, mode:\"plan\", started_at:9999, ttl:3000} | tojson)}' > \"\$FAKE_GH_STATE/commits/moi\"
  echo moi > \"\$FAKE_GH_STATE/refs/locks_ai\"
}"
before_call() {
  rm -f "$BATS_TEST_TMPDIR/hit"
  stub gh "$TAKE
if [[ \"\$*\" == *'$1'* && ! -f '$BATS_TEST_TMPDIR/hit' ]]; then touch '$BATS_TEST_TMPDIR/hit'; $2; fi
exec '$BATS_TEST_DIRNAME/fixtures/gh' \"\$@\""
}
after_call() {
  rm -f "$BATS_TEST_TMPDIR/hit"
  stub gh "$TAKE
'$BATS_TEST_DIRNAME/fixtures/gh' \"\$@\" || exit \$?
if [[ \"\$*\" == *'$1'* && ! -f '$BATS_TEST_TMPDIR/hit' ]]; then touch '$BATS_TEST_TMPDIR/hit'; $2; fi"
}
# Xoá khoá xong mà GitHub trả 502.
lost_delete() { after_call 'DELETE repos/o/r/git/refs/locks/ai' 'echo "gh: Bad Gateway (HTTP 502)" >&2; exit 1'; }
LOCK_DEL='DELETE repos/o/r/git/refs/locks/ai'
comments() { { cat "$FAKE_GH_STATE/comments/7" 2>/dev/null || true; } | grep -c '^janitor' || true; }

@test "khoá mồ côi: đổi nhãn xong mới nhả khoá, run mới vào sau đó không bị đụng" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  in_wait :
  echo 7 > "$FAKE_GH_STATE/open_issues"
  after_call "$LOCK_DEL" "cp '$FAKE_GH_STATE/labels/7' '$BATS_TEST_TMPDIR/at_release'; take_lock 7; echo ai:running > '$FAKE_GH_STATE/labels/7'"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/at_release")" = ai:failed ]
  [ ! -f "$BATS_TEST_TMPDIR/slept" ]
  [ "$(lock_field run_id)" = 222 ]
  [ "$(labels 7)" = ai:running ]
}

@test "khoá mồ côi, API lỗi trước hạn TTL: giữ khoá, thoát 1; lần sau dọn xong, đúng một comment" {
  local c
  for c in "GET repos/o/r/issues/7/labels" "POST repos/o/r/issues/7/labels" "DELETE repos/o/r/issues/7/labels/ai:done" "DELETE repos/o/r/issues/7/labels/ai:plan" \
    "GET repos/o/r/issues/7/comments?since=1970-01-01T02:30:00Z&per_page=100" "POST repos/o/r/issues/7/comments"; do
    orphan plan ai:plan ai:done
    rm -f "$FAKE_GH_STATE/comments/7"
    FAKE_GH_FAIL="$c=500" run "$AI/janitor.sh"
    [ "$status" -eq 1 ]
    [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
    [[ "$output" == *"::error::"*"giữ khoá"* ]] || return 1
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
    [ "$(sort -u "$FAKE_GH_STATE/labels/7")" = ai:failed ]
    [ "$(comments)" = 1 ]
  done
}

@test "khoá mồ côi, nhãn hoặc comment vẫn lỗi khi quá TTL: nhả khoá, thoát 1" {
  orphan plan ai:plan
  FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=500" NOW=12001 run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  [ "$(comments)" = 1 ]
  rm "$FAKE_GH_STATE/comments/7"
  orphan plan ai:plan
  FAKE_GH_FAIL="POST repos/o/r/issues/7/comments=500" NOW=12001 run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  [ "$(labels 7)" = ai:failed ]
}

@test "khoá mồ côi của issue không còn (404, 410): nhả khoá, không gắn nhãn" {
  local code
  for code in 404 410; do
    orphan plan
    FAKE_GH_FAIL="GET repos/o/r/issues/7/labels=$code" run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
    [ -z "$(labels 7)" ]
  done
}

@test "xoá khoá mồ côi bị lỗi, đã xoá thật hay chưa: nhãn đúng, thoát 1; lần sau không comment lại" {
  local c
  for c in real not; do
    orphan plan ai:plan
    rm -f "$FAKE_GH_STATE/comments/7"
    if [ "$c" = real ]; then
      lost_delete
      run "$AI/janitor.sh"
      rm "$BATS_TEST_TMPDIR/bin/gh"
      [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
    else
      FAKE_GH_FAIL="$LOCK_DEL=500" run "$AI/janitor.sh"
      [ -f "$FAKE_GH_STATE/refs/locks_ai" ]
    fi
    [ "$status" -eq 1 ]
    [ "$(labels 7)" = ai:failed ]
    for _ in 1 2; do
      run "$AI/janitor.sh"
      [ "$status" -eq 0 ]
      [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
      [ "$(labels 7),$(comments)" = ai:failed,1 ]
    done
  done
}

@test "khoá đã được nhả lúc janitor hỏi trạng thái run: không xoá, không đụng issue đã có kết quả" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  before_call actions/runs/111 "rm '$FAKE_GH_STATE/refs/locks_ai'; echo ai:done > '$FAKE_GH_STATE/labels/7'"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7),$(comments)" = ai:done,0 ]
  run grep -c "^$LOCK_DEL" "$FAKE_GH_STATE/calls"
  [ "$output" = 0 ]
}

@test "không đọc lại được khoá trước khi dọn: không đổi gì, thoát 1; lần sau dọn được" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  after_call actions/runs/111 "touch '$BATS_TEST_TMPDIR/asked'"
  sed -i.bak "2i\\
[[ ! -f '$BATS_TEST_TMPDIR/asked' || \"\$*\" != *git/ref/locks/ai* ]] || export FAKE_GH_FAIL=\"GET \$2=500\"
" "$BATS_TEST_TMPDIR/bin/gh"
  run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  kept
  rm "$BATS_TEST_TMPDIR/bin/gh"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7)" = ai:failed ]
}

@test "người dùng gắn lại nhãn khi khoá mồ côi còn đó: gate báo bận, issue kết thúc ở ai:failed, có comment" {
  local at gate
  gate="echo ai:plan >> '$FAKE_GH_STATE/labels/7'; AI_ENABLED=true LABEL=ai:plan SENDER=chu ISSUE_NUMBER=7 ISSUE_AUTHOR_ASSOCIATION=OWNER RUN_ID=222 RUN_ATTEMPT=1 LOCK_TTL_SECONDS=3000 GITHUB_OUTPUT='$BATS_TEST_TMPDIR/out' '$AI/gate.sh' >/dev/null 2>&1"
  echo admin > "$FAKE_GH_STATE/perms/chu"
  for at in "GET repos/o/r/issues/7/labels" "repos/o/r/issues/7/labels --jq" "DELETE repos/o/r/issues/7/labels/ai:running" "POST repos/o/r/issues/7/labels" "$LOCK_DEL"; do
    seed_running 9000
    rm -f "$FAKE_GH_STATE/comments/7"
    echo completed > "$FAKE_GH_STATE/runs/111"
    before_call "$at" "$gate"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
    [ "$(labels 7),$(comments)" = ai:failed,1 ]
    [ ! -f "$BATS_TEST_TMPDIR/hit" ] || grep -q 'AI đang bận' "$FAKE_GH_STATE/comments/7"
  done
}

@test "ai:running cùng một kết quả là finalize gỡ ai:running lỗi: giữ kết quả, không comment" {
  local r lock
  for r in ai:done ai:failed; do
    for lock in "" 1; do
      seed_running 9000
      echo completed > "$FAKE_GH_STATE/runs/111"
      [ -n "$lock" ] || rm "$FAKE_GH_STATE/refs/locks_ai"
      echo "$r" >> "$FAKE_GH_STATE/labels/7"
      run "$AI/janitor.sh"
      [ "$status" -eq 0 ]
      [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
      [ "$(labels 7),$(comments)" = "$r,0" ]
    done
  done
}

@test "ai:running cùng cả hai kết quả: không rõ cái nào đúng thì ai:failed" {
  local lock
  for lock in "" 1; do
    seed_running 9000
    echo completed > "$FAKE_GH_STATE/runs/111"
    [ -n "$lock" ] || rm "$FAKE_GH_STATE/refs/locks_ai"
    printf 'ai:done\nai:failed\n' >> "$FAKE_GH_STATE/labels/7"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ "$(sort -u "$FAKE_GH_STATE/labels/7")" = ai:failed ]
  done
}

@test "issue kẹt không có khoá, gỡ ai:done lỗi: báo lỗi, thoát 1" {
  released
  printf 'ai:done\nai:failed\n' >> "$FAKE_GH_STATE/labels/7"
  FAKE_GH_FAIL="DELETE repos/o/r/issues/7/labels/ai:done=500" run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  grep -qF "::error::Không gỡ được nhãn ai:done" <<<"$output"
}

@test "nhiều issue kẹt: run mới của issue sau lấy khoá giữa chừng thì không bị đụng" {
  printf '7\n8\n9\n' > "$FAKE_GH_STATE/open_issues"
  local n
  for n in 7 8 9; do echo ai:running > "$FAKE_GH_STATE/labels/$n"; done
  after_call 'POST repos/o/r/issues/7/comments' 'take_lock 9'
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7),$(labels 8),$(labels 9)" = ai:failed,ai:failed,ai:running ]
}

@test "không đọc được nhãn của một issue kẹt: bỏ qua issue đó, dọn issue sau, thoát 1" {
  printf '7\n8\n' > "$FAKE_GH_STATE/open_issues"
  echo ai:running | tee "$FAKE_GH_STATE/labels/7" > "$FAKE_GH_STATE/labels/8"
  FAKE_GH_FAIL="GET repos/o/r/issues/7/labels=500" run "$AI/janitor.sh"
  [ "$status" -eq 1 ]
  [ "$(labels 7),$(labels 8)" = ai:running,ai:failed ]
}

# Người dùng chạy lại riêng job finalize của run giữ khoá (RUNBOOK D4b), hoặc run mới của chính issue lấy
# được khoá sau đó, ngay sau khi janitor đọc nhãn.
@test "finalize chạy lại hoặc run mới vào giữa lúc đọc nhãn và đổi nhãn: không đụng nhãn, không comment" {
  local c want
  D="$FAKE_GH_STATE"
  for c in "echo 'queued 2' > '$D/runs/111'" \
    "echo 'in_progress 2' > '$D/runs/111'; rm '$D/refs/locks_ai'; echo ai:done > '$D/labels/7'" \
    "echo 'completed 2' > '$D/runs/111'; rm '$D/refs/locks_ai'; echo ai:done > '$D/labels/7'" \
    "echo 'completed 2' > '$D/runs/111'; take_lock 7" \
    "take_lock 7"; do
    seed_running 9000
    echo completed > "$D/runs/111"
    after_call 'issues/7/labels --jq' "$c"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ -f "$BATS_TEST_TMPDIR/hit" ]
    if [[ "$c" == *ai:done* ]]; then want=ai:done; else want=ai:running; fi
    [ "$(labels 7),$(comments)" = "$want,0" ] || { echo "$c: $(labels 7)"; return 1; }
    run grep -c "^$LOCK_DEL" "$D/calls"
    [ "$output" = 0 ]
  done
}

@test "run cùng khoá đã chạy lại xong (attempt khác) mà khoá còn: để lần sau" {
  seed_running 9000
  echo completed > "$FAKE_GH_STATE/runs/111"
  after_call 'issues/7/labels --jq' "echo 'completed 2' > '$FAKE_GH_STATE/runs/111'"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  kept
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7),$(comments)" = ai:failed,1 ]
}

@test "không đọc lại được trạng thái run trước khi đổi nhãn: không đụng gì, thoát 1" {
  local code
  for code in 500 404; do
    seed_running 9000
    echo completed > "$FAKE_GH_STATE/runs/111"
    after_call 'issues/7/labels --jq' "touch '$BATS_TEST_TMPDIR/bad'"
    rm -f "$BATS_TEST_TMPDIR/bad"
    sed -i.bak "2i\\
[[ ! -f '$BATS_TEST_TMPDIR/bad' || \"\$*\" != *actions/runs/111* ]] || export FAKE_GH_FAIL=\"GET \$2=$code\"
" "$BATS_TEST_TMPDIR/bin/gh"
    run "$AI/janitor.sh"
    kept
    [ "$status" -eq "$([ $code = 500 ] && echo 1 || echo 0)" ]
  done
}

@test "khoá mồ côi, ai:running cùng ai:done, finalize chạy lại giữa chừng: không gỡ ai:running của run mới" {
  seed_running 9000
  echo ai:done >> "$FAKE_GH_STATE/labels/7"
  echo completed > "$FAKE_GH_STATE/runs/111"
  after_call 'issues/7/labels --jq' "take_lock 7; echo ai:running > '$FAKE_GH_STATE/labels/7'"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7)" = ai:running ]
}

@test "finalize chạy lại hoặc run mới vào đúng lúc janitor comment: không đụng nhãn, không nhả khoá" {
  local c want
  D="$FAKE_GH_STATE"
  for c in "echo 'queued 2' > '$D/runs/111'" \
    "echo 'completed 2' > '$D/runs/111'; rm '$D/refs/locks_ai'; echo ai:done > '$D/labels/7'" \
    "take_lock 7"; do
    seed_running 9000
    rm -f "$D/comments/7" "$D/calls"
    echo completed > "$D/runs/111"
    after_call 'POST repos/o/r/issues/7/comments' "$c"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ -f "$BATS_TEST_TMPDIR/hit" ]
    if [[ "$c" == *ai:done* ]]; then want=ai:done; else want=ai:running; fi
    [ "$(labels 7)" = "$want" ] || { echo "$c: $(labels 7)"; return 1; }
    run grep -c "^$LOCK_DEL" "$D/calls"
    [ "$output" = 0 ]
  done
}

@test "người ngoài đăng sẵn marker của khoá: janitor vẫn comment lý do" {
  orphan plan ai:plan
  printf '%s\n---\n' '<!-- ai-janitor:clock -->' > "$FAKE_GH_STATE/comments/7.user"
  run "$AI/janitor.sh"
  [ "$status" -eq 0 ]
  [ "$(labels 7),$(comments)" = ai:failed,1 ]
}
