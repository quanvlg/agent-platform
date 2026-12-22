#!/usr/bin/env bats
# scripts/ai/run_model.sh: gọi model cách ly (CONTRACTS §8). Chỉ dùng claude giả.

setup() {
  RUN="$BATS_TEST_DIRNAME/../../scripts/ai/run_model.sh"
  export PATH="$BATS_TEST_DIRNAME/fixtures/claude-bin:$PATH"
  export ANTHROPIC_BASE_URL=http://gateway.invalid ANTHROPIC_AUTH_TOKEN=key-do-not-print
  W="$BATS_TEST_TMPDIR/work"
  O="$BATS_TEST_TMPDIR/out"
  F="$W/.fake"
  mkdir -p "$F"
  PROMPT="$BATS_TEST_TMPDIR/prompt.md"
  printf 'dòng 1\n$(echo x) & "q"\n' > "$PROMPT"
}

scenario() { echo "$1" > "$F/scenario"; }
model() { run "$RUN" "${1:-boss}" 1 "$PROMPT" "$W" "$O"; echo "status=$status"; echo "$output"; }
quiet() { ! grep -qE 'key-do-not-print|SECRET-TEXT' <<<"$output"; }
# arg_after <cờ>: tham số đứng ngay sau cờ.
arg_after() { awk -v f="$1" 'p {print; exit} $0==f {p=1}' "$F/args"; }

@test "thành công: đủ cờ an toàn, prompt qua stdin, ghi usage" {
  model
  [ "$status" -eq 0 ]
  for flag in -p --restricted --strict-mcp-config --no-session-persistence; do
    grep -qxF -- "$flag" "$F/args"
  done
  [ "$(arg_after --tools)" = "Read,Edit,Write,Glob,Grep" ]
  [ "$(arg_after --permission-mode)" = "acceptEdits" ]
  [ "$(arg_after --output-format)" = "json" ]
  [ "$(arg_after --model)" = "claude-opus-5-6" ]
  ! grep -q 'Bash' "$F/args" || return 1
  cmp "$PROMPT" "$F/stdin"
  [ "$(jq -r .role "$O/usage.jsonl")" = "boss" ]
  [ "$(jq -r .result "$O/usage.jsonl")" = "ok" ]
  [ "$(ls "$O")" = "usage.jsonl" ]
  quiet
}

@test "vai worker dùng model worker; lần gọi sau ghi nối vào usage" {
  model
  model worker
  [ "$status" -eq 0 ]
  [ "$(arg_after --model)" = "claude-sonnet-5-6" ]
  [ "$(wc -l < "$O/usage.jsonl" | tr -d ' ')" = "2" ]
}

@test "biến lạ không lọt vào; HOME là thư mục tạm và được xoá" {
  GH_TOKEN=x OMNIROUTE_CI_KEY=y AWS_SECRET_ACCESS_KEY=z model
  [ "$status" -eq 0 ]
  extra="$(cut -d= -f1 "$F/env" | grep -vxE 'PATH|HOME|ANTHROPIC_BASE_URL|ANTHROPIC_AUTH_TOKEN|PWD|SHLVL|_|OLDPWD|__CF_USER_TEXT_ENCODING' || true)"
  echo "lạ: $extra"
  [ -z "$extra" ]
  [ "$(cat "$F/home")" != "$HOME" ]
  [ ! -e "$(cat "$F/home")" ]
}

@test "429: thoát 10, vẫn ghi usage, không gọi lại" {
  scenario 429
  model
  [ "$status" -eq 10 ]
  [ "$(jq -r .result "$O/usage.jsonl")" = "error" ]
  [ "$(wc -l < "$F/calls" | tr -d ' ')" = "1" ]
  quiet
}

@test "is_error khác, claude thoát lỗi, thiếu is_error: thoát 12" {
  for s in apierr exit3 noflag; do
    scenario "$s"
    model
    [ "$status" -eq 12 ]
    quiet
  done
}

@test "JSON hỏng: thoát 12, không có dòng usage" {
  scenario badjson
  model
  [ "$status" -eq 12 ]
  [ ! -s "$O/usage.jsonl" ]
}

@test "lỗi có in key: run_model không in lại" {
  scenario leak
  model
  [ "$status" -eq 12 ]
  quiet
}

@test "bash -x từ bên ngoài không làm lộ key" {
  run bash -x "$RUN" boss 1 "$PROMPT" "$W" "$O"
  [ "$status" -eq 0 ]
  quiet
}

@test "hết giờ: thoát 11, dùng JSON đã có để ghi usage" {
  scenario hang
  MODEL_TIMEOUT=1 model
  [ "$status" -eq 11 ]
  [ -s "$O/usage.jsonl" ]
}

@test "hết giờ: dừng cả tiến trình con lờ TERM" {
  scenario hangchild
  MODEL_TIMEOUT=1 model
  [ "$status" -eq 11 ]
  sleep 5
  [ ! -e "$F/survivor" ]
}

@test "claude thoát bình thường nhưng để lại tiến trình con: bị dừng" {
  scenario orphan
  model
  [ "$status" -eq 0 ]
  sleep 5
  [ ! -e "$F/survivor" ]
}

@test "không có timeout hay gtimeout: báo lỗi rõ, không gọi model" {
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir "$bin"
  for t in bash env jq cat mktemp rm mkdir dirname; do ln -s "$(command -v "$t")" "$bin/$t"; done
  PATH="$BATS_TEST_DIRNAME/fixtures/claude-bin:$bin" model
  [ "$status" -eq 1 ]
  grep -q 'timeout' <<<"$output"
  [ ! -e "$F/calls" ]
}

@test "thiếu key: thoát 2, chỉ nêu tên biến" {
  unset ANTHROPIC_AUTH_TOKEN
  model
  [ "$status" -eq 2 ]
  grep -q 'ANTHROPIC_AUTH_TOKEN' <<<"$output"
  [ ! -e "$F/calls" ]
}

@test "tham số sai: thoát 2" {
  run "$RUN" boss 1 "$PROMPT" "$W"
  [ "$status" -eq 2 ]
  model reviewer
  [ "$status" -eq 2 ]
  run "$RUN" boss 0 "$PROMPT" "$W" "$O"
  [ "$status" -eq 2 ]
  run "$RUN" boss 1 "$PROMPT.missing" "$W" "$O"
  [ "$status" -eq 2 ]
  MODEL_TIMEOUT=abc model
  [ "$status" -eq 2 ]
}

@test "script bị TERM giữa chừng (job bị huỷ): dừng luôn model và tiến trình con" {
  scenario hangchild
  "$RUN" boss 1 "$PROMPT" "$W" "$O" >/dev/null 2>&1 &
  runner=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$F/calls" ] && break; sleep 0.2; done
  kill -TERM "$runner"
  rc=0
  wait "$runner" || rc=$?
  [ "$rc" -eq 1 ]
  sleep 5
  [ ! -e "$F/survivor" ]
}
