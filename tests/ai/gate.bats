#!/usr/bin/env bats
# scripts/ai/gate.sh: kiểm điều kiện, lấy khoá, đổi nhãn.

load helper

setup() {
  setup_fake_github
  export NOW=1000 RUN_ID=111 RUN_ATTEMPT=1 LOCK_TTL_SECONDS=3000
  export AI_ENABLED=true LABEL=ai:plan SENDER=owner ISSUE_NUMBER=7
  export ISSUE_AUTHOR_ASSOCIATION=OWNER ISSUE_BODY="hello"
  export GITHUB_OUTPUT="$BATS_TEST_TMPDIR/out"
  : > "$GITHUB_OUTPUT"
  echo admin > "$FAKE_GH_STATE/perms/owner"
  echo ai:plan > "$FAKE_GH_STATE/labels/7"
}

@test "đường chính ai:plan: lấy khoá, đổi nhãn, xuất output" {
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "true" ]
  [ "$(output_of locked)" = "true" ]
  [ "$(output_of mode)" = "plan" ]
  [ "$(output_of attempt)" = "1" ]
  # sha256 của chuỗi "hello"
  [ "$(output_of body_sha256)" = "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824" ]
  [ "$(lock_field run_id)" = "111" ]
  has_label 7 ai:running
  lacks_label 7 ai:plan
}

@test "ai:build cho mode=build" {
  export LABEL=ai:build
  echo ai:build > "$FAKE_GH_STATE/labels/7"
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of mode)" = "build" ]
}

@test "nhãn khác: bỏ qua, không gọi API" {
  export LABEL=bug
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "false" ]
  [ ! -s "$FAKE_GH_STATE/calls" ]
}

@test "AI_ENABLED khác true: bỏ qua, không lấy khoá" {
  export AI_ENABLED=false
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "false" ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
}

@test "người gắn nhãn chỉ có quyền read: bỏ qua, không comment, không khoá" {
  export SENDER=outsider
  echo read > "$FAKE_GH_STATE/perms/outsider"
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "false" ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  [ ! -f "$FAKE_GH_STATE/comments/7" ]
}

@test "người gắn nhãn có quyền write: được chạy" {
  export SENDER=dev
  echo write > "$FAKE_GH_STATE/perms/dev"
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "true" ]
}

@test "issue không do OWNER viết: từ chối, comment, gỡ nhãn, không khoá" {
  export ISSUE_AUTHOR_ASSOCIATION=CONTRIBUTOR
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "false" ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  grep -q "OWNER" "$FAKE_GH_STATE/comments/7"
  lacks_label 7 ai:plan
}

@test "đang bận: comment, gỡ nhãn kích hoạt, khoá cũ giữ nguyên" {
  seed_lock 999 3 500 3000
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "false" ]
  [ "$(output_of locked)" = "false" ]
  grep -q "đang bận" "$FAKE_GH_STATE/comments/7"
  lacks_label 7 ai:plan
  lacks_label 7 ai:running
  [ "$(lock_field run_id)" = "999" ]
}

@test "lỗi gắn nhãn sau khi đã khoá: thất bại nhưng vẫn báo locked=true để finalize nhả khoá" {
  export FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=500"
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  [ "$(output_of locked)" = "true" ]
}

@test "lỗi API khi lấy khoá: thất bại, locked=false" {
  export FAKE_GH_FAIL="POST repos/o/r/git/refs=500"
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  [ "$(output_of locked)" = "false" ]
}

@test "lấy được khoá: gỡ nhãn kết quả cũ" {
  for old in ai:failed ai:done; do
    rm -f "$FAKE_GH_STATE/refs/locks_ai"
    printf 'ai:plan\n%s\n' "$old" > "$FAKE_GH_STATE/labels/7"
    run "$AI/gate.sh"
    [ "$status" -eq 0 ]
    has_label 7 ai:running
    lacks_label 7 "$old"
  done
}

@test "Re-run all jobs khi khoá của chính run này chưa được nhả: nói rõ, không báo task khác" {
  seed_lock 111 7 500 3000
  RUN_ATTEMPT=2 run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  [ "$(output_of proceed)" = "false" ]
  [ "$(output_of locked)" = "false" ]
  grep -q "Khoá của lần chạy trước (run 111) chưa được nhả" "$FAKE_GH_STATE/comments/7"
  ! grep -q "task khác" "$FAKE_GH_STATE/comments/7" || return 1
  lacks_label 7 ai:plan
  [ "$(lock_field run_id)" = "111" ]
}

@test "đang bận: nhãn kết quả cũ giữ nguyên" {
  printf 'ai:plan\nai:failed\nai:done\n' > "$FAKE_GH_STATE/labels/7"
  seed_lock 999 3 500 3000
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
  has_label 7 ai:done
}

@test "bị từ chối: nhãn kết quả cũ giữ nguyên" {
  printf 'ai:plan\nai:failed\n' > "$FAKE_GH_STATE/labels/7"
  export ISSUE_AUTHOR_ASSOCIATION=CONTRIBUTOR
  run "$AI/gate.sh"
  [ "$status" -eq 0 ]
  has_label 7 ai:failed
}

@test "lỗi API khi gỡ nhãn cũ: gate lỗi, locked=true, finalize vẫn nhả khoá" {
  printf 'ai:plan\nai:done\n' > "$FAKE_GH_STATE/labels/7"
  export FAKE_GH_FAIL="DELETE repos/o/r/issues/7/labels/ai:done=500"
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  [ "$(output_of locked)" = "true" ]
  lacks_label 7 ai:running
  unset FAKE_GH_FAIL
  MODE=plan RESULT=failure RUN_URL=u run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:failed
  lacks_label 7 ai:done
}

@test "lỗi gỡ nhãn kích hoạt: gate lỗi ở cả ba đường (bash 3.2 và 5 như nhau)" {
  export FAKE_GH_FAIL="DELETE repos/o/r/issues/7/labels/ai:plan=500"
  # đường chính: khoá đã lấy, phải báo locked=true
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  [ "$(output_of locked)" = "true" ]
  lacks_label 7 ai:running
  # đang bận: comment vẫn được gửi, khoá cũ giữ nguyên
  : > "$GITHUB_OUTPUT"
  seed_lock 999 3 500 3000
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  [ "$(output_of locked)" != "true" ]
  grep -q "đang bận" "$FAKE_GH_STATE/comments/7"
  [ "$(lock_field run_id)" = "999" ]
  # bị từ chối
  export ISSUE_AUTHOR_ASSOCIATION=CONTRIBUTOR
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  grep -q "OWNER" "$FAKE_GH_STATE/comments/7"
}

@test "lỗi API khi đọc quyền: gate lỗi, không khoá, không chạy" {
  export FAKE_GH_FAIL="GET repos/o/r/collaborators/owner/permission=500"
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  [ "$(output_of proceed)" != "true" ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  has_label 7 ai:plan
}

@test "SENDER sai định dạng: bỏ qua, không gọi API" {
  for sender in '' 'a/b' 'a b' '../x' 'x[bot]y' $'a\nb'; do
    : > "$GITHUB_OUTPUT"
    SENDER="$sender" run "$AI/gate.sh"
    [ "$status" -eq 0 ]
    [ "$(output_of proceed)" = "false" ]
    [ ! -s "$FAKE_GH_STATE/calls" ]
  done
}

@test "lỗi mạng (không có mã HTTP): vẫn in log" {
  # label_add ai:running gọi api trần, nên set -e còn hiệu lực bên trong api().
  export FAKE_GH_FAIL="POST repos/o/r/issues/7/labels=net"
  run "$AI/gate.sh"
  [ "$status" -ne 0 ]
  grep -qF "error connecting" <<<"$output"
}

# die_at <nhãn>: gate bị giết hẳn ngay trước khi gỡ nhãn đó.
die_at() {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/gh" <<SH
#!/usr/bin/env bash
if [[ "\$*" == *"DELETE repos/o/r/issues/7/labels/$1"* ]]; then kill -KILL "\$PPID"; exit 1; fi
exec "$BATS_TEST_DIRNAME/fixtures/gh" "\$@"
SH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$AI/gate.sh"
  [ "$status" -eq 137 ]
}

@test "gate bị giết ở bất kỳ bước gỡ nhãn nào mà finalize không chạy: janitor vẫn báo thất bại" {
  local at
  for at in ai:done ai:failed ai:plan; do
    rm -f "$FAKE_GH_STATE/refs/locks_ai" "$FAKE_GH_STATE/runs/111"
    printf 'ai:plan\nai:done\n' > "$FAKE_GH_STATE/labels/7"
    die_at "$at"
    echo completed > "$FAKE_GH_STATE/runs/111"
    run "$AI/janitor.sh"
    [ "$status" -eq 0 ]
    [ "$(cat "$FAKE_GH_STATE/labels/7")" = ai:failed ] || { echo "$at: $(cat "$FAKE_GH_STATE/labels/7")"; return 1; }
  done
}

@test "giới hạn: gate bị giết trước khi gỡ nhãn kích hoạt rồi finalize chạy: nhãn kích hoạt nằm lại" {
  printf 'ai:plan\nai:done\n' > "$FAKE_GH_STATE/labels/7"
  die_at ai:plan
  [ "$(output_of locked)" = true ]
  MODE=plan RESULT=failure RUN_URL=u run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ ! -f "$FAKE_GH_STATE/refs/locks_ai" ]
  [ "$(sort "$FAKE_GH_STATE/labels/7" | paste -sd , -)" = ai:failed,ai:plan ]
}

@test "lỗi API khi gỡ nhãn cũ: vẫn gỡ nhãn kích hoạt" {
  local old
  for old in ai:done ai:failed; do
    rm -f "$FAKE_GH_STATE/refs/locks_ai"
    printf 'ai:plan\n%s\n' "$old" > "$FAKE_GH_STATE/labels/7"
    FAKE_GH_FAIL="DELETE repos/o/r/issues/7/labels/$old=500" run "$AI/gate.sh"
    [ "$status" -eq 1 ]
    [ "$(output_of proceed)" != true ]
    [ "$(cat "$FAKE_GH_STATE/labels/7")" = "$old" ]
  done
}
