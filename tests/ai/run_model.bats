#!/usr/bin/env bats
# scripts/ai/run_model.sh: gọi model cách ly (CONTRACTS §8). Chỉ dùng claude giả.

load helper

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
  GH_TOKEN=x OMNIROUTE_CI_KEY=y AWS_SECRET_ACCESS_KEY=z CLAUDE_CODE_RETRY_WATCHDOG=1 model
  [ "$status" -eq 0 ]
  extra="$(cut -d= -f1 "$F/env" | grep -vxE 'PATH|HOME|ANTHROPIC_BASE_URL|ANTHROPIC_AUTH_TOKEN|CLAUDE_CODE_MAX_RETRIES|PWD|SHLVL|_|OLDPWD|__CF_USER_TEXT_ENCODING' || true)"
  echo "lạ: $extra"
  [ -z "$extra" ]
  [ "$(cat "$F/home")" != "$HOME" ]
  [ ! -e "$(cat "$F/home")" ]
}

@test "claude không tự gọi lại API, kể cả khi bên ngoài đặt số khác" {
  CLAUDE_CODE_MAX_RETRIES=5 model
  [ "$status" -eq 0 ]
  [ "$(grep '^CLAUDE_CODE_MAX_RETRIES=' "$F/env")" = "CLAUDE_CODE_MAX_RETRIES=0" ]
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

# Đã gọi claude mà không có số liệu: một dòng null, để tổng ở sổ cái là null chứ không thiếu.
null_line() {
  [ "$(cat "$O/usage.jsonl")" = '{"role":"boss","round":1,"model":null,"input":null,"output":null,"cache_write":null,"cache_read":null,"result":"error"}' ]
}

@test "JSON hỏng, output rỗng hoặc không phải object: thoát 12, một dòng usage null" {
  for s in badjson empty notobject; do
    scenario "$s"
    O="$BATS_TEST_TMPDIR/out-$s"
    model
    [ "$status" -eq 12 ]
    null_line
  done
}

@test "hết giờ mà chưa có JSON: thoát 11, một dòng usage null" {
  scenario hangchild
  MODEL_TIMEOUT=1 model
  [ "$status" -eq 11 ]
  null_line
}

@test "không có claude: thoát 1 trước khi gọi, không có dòng usage" {
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir "$bin"
  for t in bash env jq cat mktemp rm mkdir dirname timeout gtimeout; do
    p="$(command -v "$t" || true)"
    [ -z "$p" ] || ln -s "$p" "$bin/$t"
  done
  PATH="$bin" model
  [ "$status" -eq 1 ]
  grep -q 'claude' <<<"$output"
  [ ! -e "$O/usage.jsonl" ]
}

# finalize_usage <file>: chạy finalize.sh thật với gh giả, in [tokens, số dòng usage] của sổ cái.
finalize_usage() {
  setup_fake_github
  seed_lock 111 7 1796083000 3000
  env NOW=1796083200 RUN_ID=111 RUN_ATTEMPT=1 ISSUE_NUMBER=7 MODE=build RUN_URL=u RESULT=failure \
    REASON=x USAGE_FILE="$1" "$AI/finalize.sh" >/dev/null 2>&1
  jq -c '[.tokens, (.usage | length)]' "$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl"
}

@test "vòng một đạt, vòng hai hết giờ: tổng token ở sổ cái là null, giữ cả hai dòng" {
  model
  [ "$status" -eq 0 ]
  [ "$(finalize_usage "$O/usage.jsonl")" = '[10,1]' ]
  scenario hangchild
  MODEL_TIMEOUT=1 run "$RUN" worker 2 "$PROMPT" "$W" "$O"
  [ "$status" -eq 11 ]
  FAKE_GH_STATE="$BATS_TEST_TMPDIR/gh2"
  rm "$BATS_TEST_TMPDIR/gh/files/ledger/ledger/2026-12.jsonl"
  [ "$(finalize_usage "$O/usage.jsonl")" = '[null,2]' ]
}

@test "tên model: run_model và finalize nhận và từ chối giống nhau" {
  T="$BATS_TEST_TMPDIR/platform"
  mkdir -p "$T/scripts" "$T/ai"
  cp -R "$BATS_TEST_DIRNAME/../../scripts/ai" "$T/scripts/ai"
  RUN="$T/scripts/ai/run_model.sh"
  a100="$(printf 'a%.0s' {1..100})"
  while IFS=' ' read -r want name; do
    jq -n --arg m "$name" '{boss: $m, worker: $m}' > "$T/ai/models.json"
    model
    if [ "$status" -eq 0 ]; then got=ok; else got=no; fi
    [ "$got" = "$want" ] || { echo "run_model: $name -> $got"; return 1; }
    jq -nc --arg m "$name" '{role:"boss",round:1,model:$m,input:1,output:1,cache_write:1,cache_read:1,result:"ok"}' > "$BATS_TEST_TMPDIR/u"
    rm -f "$BATS_TEST_TMPDIR/gh/files/ledger/ledger/2026-12.jsonl"
    if [ "$(finalize_usage "$BATS_TEST_TMPDIR/u")" = '[4,1]' ]; then got=ok; else got=no; fi
    [ "$got" = "$want" ] || { echo "finalize: $name -> $got"; return 1; }
  done <<EOF
ok claude-opus-5-6
ok claude-opus-5-6[1m]
ok combo/Coding
ok nhacungcap/model-x:free
ok us.vendor.model-v1:0
ok $a100
no ${a100}a
no http://noi-bo/v1
no https://noi-bo:8443/v1
no noi-bo:8080/v1
no //noi-bo/v1
no -model
no model:
no mô-hình
no a b
no a;b
EOF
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
  null_line
  sleep 5
  [ ! -e "$F/survivor" ]
}
