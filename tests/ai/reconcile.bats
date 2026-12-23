#!/usr/bin/env bats
# scripts/ai/reconcile.sh: tìm lần chạy đã lấy khoá mà thiếu dòng sổ cái.

load helper

setup() {
  setup_fake_github
  export NOW=1796428800   # 2026-12-05T00:00:00Z
  mkdir -p "$FAKE_GH_STATE"/{jobs,attempts,files/ledger/ledger}
  : > "$FAKE_GH_STATE/workflow_runs"
  L="$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl"
}

# add_run <id> <conclusion> [attempt] [status] [created_at] [updated_at]
add_run() {
  jq -nc --argjson id "$1" --arg c "$2" --argjson n "${3:-1}" --arg s "${4:-completed}" \
    --arg at "${5:-2026-12-02T10:00:00Z}" --arg up "${6:-2026-12-02T10:05:00Z}" \
    '{id:$id, conclusion:$c, run_attempt:$n, status:$s, created_at:$at, updated_at:$up}' \
    >> "$FAKE_GH_STATE/workflow_runs"
}

# jobs <run_id> <attempt> "tên|kết luận"...
jobs() {
  local f="$FAKE_GH_STATE/jobs/$1_$2"
  shift 2
  printf '%s\n' "$@" > "$f"
}

# ran <run_id> [attempt]: lần chạy đã lấy khoá.
ran() { jobs "$1" "${2:-1}" "agent / gate|success" "agent / agent|success" "agent / finalize|success"; }

ledger_line() { echo "$1" >> "$L"; }

missing() { grep '^{' <<<"$output"; }

reconcile() { run "$AI/reconcile.sh" 2026-12; }

@test "đủ dòng: thoát 0, không in gì; dòng cũ thiếu attempt coi là 1" {
  add_run 11 success; ran 11
  ledger_line '{"run_id":"11"}'
  reconcile
  [ "$status" -eq 0 ]
  run grep -c '^{' <<<"$output"
  [ "$output" = 0 ]
}

@test "thiếu một: in đúng một dòng, thoát 3, không ghi gì" {
  add_run 11 success; ran 11
  add_run 12 failure; ran 12
  ledger_line '{"run_id":"11","attempt":1}'
  reconcile
  [ "$status" -eq 3 ]
  [ "$(missing | wc -l | tr -d ' ')" = 1 ]
  [ "$(missing | jq -c '[.run_id,.attempt,.result,.reason,.tokens,.task,.usage]')" = '["12",1,"failure","reconciled",null,null,[]]' ]
  [ "$(missing | jq .ts)" = 1796205900 ]
  run grep -cE '^(PUT|POST|DELETE|PATCH)' "$FAKE_GH_STATE/calls"
  [ "$output" = 0 ]
}

@test "kết luận: cancelled giữ nguyên, timed_out thành failure" {
  add_run 11 cancelled; ran 11
  add_run 12 timed_out; ran 12
  reconcile
  [ "$status" -eq 3 ]
  [ "$(missing | jq -r .result | tr '\n' ' ')" = "cancelled failure " ]
}

@test "run bị gate bỏ qua hoặc bị lọc ở caller thì không tính" {
  add_run 11 success
  jobs 11 1 "agent / gate|success" "agent / agent|skipped" "agent / verify|skipped" "agent / finalize|skipped"
  add_run 12 skipped
  jobs 12 1 "agent|skipped"
  reconcile
  [ "$status" -eq 0 ]
}

@test "finalize bị huỷ hoặc lỗi vẫn tính là đã lấy khoá" {
  add_run 11 cancelled
  jobs 11 1 "agent / gate|success" "agent / agent|skipped" "agent / finalize|cancelled"
  reconcile
  [ "$status" -eq 3 ]
}

@test "tên job hai vòng: agent_1 hoặc agent_2 đã chạy mà finalize không chạy vẫn tính" {
  add_run 11 cancelled
  jobs 11 1 "agent / gate|success" "agent / agent_1|cancelled" "agent / verify_1|skipped" "agent / agent_2|skipped" "agent / finalize|skipped"
  add_run 12 failure
  jobs 12 1 "agent / gate|success" "agent / agent_2|failure" "agent / finalize|skipped"
  add_run 13 success
  jobs 13 1 "agent / gate|success" "agent / agent_1|skipped" "agent / agent_2|skipped" "agent / finalize|skipped"
  add_run 14 success
  jobs 14 1 "agent / gate|success" "agent / agent_1x|success" "agent / my_agent_1|success"
  # Run cũ, trước khi có hai vòng
  add_run 15 failure
  jobs 15 1 "agent / gate|success" "agent / agent|failure" "agent / finalize|skipped"
  reconcile
  [ "$status" -eq 3 ]
  [ "$(missing | jq -r .run_id | paste -sd , -)" = 11,12,15 ]
}

# gate_run <id> <kết luận gate> <kết luận bước Lấy khoá>: gate dừng, mọi job sau bị bỏ qua.
gate_run() {
  add_run "$1" "$2"
  jobs "$1" 1 "agent / gate|$2|Đối chiếu=success;Lấy khoá=$3" "agent / agent_1|skipped" "agent / verify_1|skipped" "agent / finalize|skipped"
}

@test "gate dừng khi bước Lấy khoá đã chạy: có thể đã lấy khoá nên báo" {
  gate_run 11 cancelled cancelled
  gate_run 12 failure failure
  gate_run 13 cancelled success
  gate_run 14 cancelled null
  reconcile
  [ "$status" -eq 3 ]
  [ "$(missing | jq -c '[.run_id,.result,.tokens]' | paste -sd ' ' -)" = '["11","cancelled",null] ["12","failure",null] ["13","cancelled",null] ["14","cancelled",null]' ]
}

@test "gate dừng trước bước Lấy khoá (vd platform_ref sai), hoặc đạt mà bỏ qua: không báo" {
  gate_run 11 failure skipped
  gate_run 12 cancelled chờ
  gate_run 13 success success
  # Job và bước khác tên thì không tính.
  add_run 14 failure
  jobs 14 1 "agent / my_gate|failure|Lấy khoá=failure" "agent / verify_1|failure|Lấy khoá=failure" "agent / gate|failure|Đối chiếu=failure"
  reconcile
  [ "$status" -eq 0 ]
}

@test "gate dừng sau khi lấy khoá mà finalize đã ghi dòng: không báo" {
  gate_run 11 failure failure
  ledger_line '{"run_id":"11","attempt":1}'
  reconcile
  [ "$status" -eq 0 ]
}

@test "tên job gate và tên bước lấy khoá khớp agent.yml" {
  wf="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"
  step="$(sed -n 's/^lock_step="\(.*\)"$/\1/p' "$AI/reconcile.sh")"
  [ -n "$step" ]
  gate="$(awk '/^  [a-z_0-9]+:$/ { on = ($0 == "  gate:") } on' "$wf")"
  ! grep -qE '^    name:' <<<"$gate" || return 1
  body="$(awk -v s="      - name: $step" '/^      - / { on = ($0 == s) } on' <<<"$gate")"
  grep -qxF '        run: platform/scripts/ai/gate.sh' <<<"$body"
}

@test "mỗi attempt một dòng, result lấy theo attempt" {
  add_run 11 success 2; ran 11 1; ran 11 2
  echo failure > "$FAKE_GH_STATE/attempts/11_1"
  ledger_line '{"run_id":"11","attempt":2}'
  reconcile
  [ "$status" -eq 3 ]
  [ "$(missing | jq -c '[.attempt,.result]')" = '[1,"failure"]' ]
}

@test "attempt đang chạy thì chưa tính" {
  add_run 11 "" 1 in_progress
  reconcile
  [ "$status" -eq 0 ]
}

@test "nhiều trang: không bỏ sót" {
  export FAKE_GH_PAGE_SIZE=1
  for id in 11 12 13; do add_run "$id" success; ran "$id"; done
  reconcile
  [ "$status" -eq 3 ]
  [ "$(missing | wc -l | tr -d ' ')" = 3 ]
}

@test "chỉ lấy run trong tháng được hỏi" {
  add_run 11 success 1 completed 2026-11-30T23:59:59Z; ran 11
  add_run 12 success 1 completed 2026-12-31T23:59:59Z; ran 12
  reconcile
  [ "$(missing | jq -r .run_id)" = 12 ]
}

@test "bổ sung bằng ledger.sh: ghi vào tháng theo ts, chạy lại thì hết thiếu" {
  add_run 11 success; ran 11
  export NOW=1798848000   # 2027-01-02
  reconcile
  [ "$status" -eq 3 ]
  "$AI/ledger.sh" "$(missing)"
  [ -f "$L" ]
  [ ! -f "$FAKE_GH_STATE/files/ledger/ledger/2027-01.jsonl" ]
  reconcile
  [ "$status" -eq 0 ]
}

@test "run tạo tháng 12, xong tháng 1: dòng ở file tháng 1 vẫn được thấy" {
  add_run 11 success 1 completed 2026-12-31T23:50:00Z 2027-01-01T00:10:00Z; ran 11
  export NOW=1798848000
  reconcile
  "$AI/ledger.sh" "$(missing)"
  [ -f "$FAKE_GH_STATE/files/ledger/ledger/2027-01.jsonl" ]
  reconcile
  [ "$status" -eq 0 ]
}

@test "sổ cái không đọc được (trên 1 MB, encoding none): thoát 1, không in dòng thiếu" {
  add_run 11 success; ran 11
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/gh" <<'GH'
#!/usr/bin/env bash
if [[ "$*" == "api repos/o/r/contents/"* ]]; then
  echo '{"sha":"s","size":2000000,"encoding":"none","content":""}'
  exit 0
fi
exec "$REAL_FAKE_GH" "$@"
GH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  export REAL_FAKE_GH="$BATS_TEST_DIRNAME/fixtures/gh"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  reconcile
  [ "$status" -eq 1 ]
  run grep -c '^{' <<<"$output"
  [ "$output" = 0 ]
}

@test "API báo nhiều run hơn số lấy được: thoát 1" {
  add_run 11 success; ran 11
  export FAKE_GH_TOTAL=1500
  reconcile
  [ "$status" -eq 1 ]
  grep -q '1500' <<<"$output"
}

@test "API lỗi: thoát 1, không in dòng thiếu" {
  add_run 11 success; ran 11
  for call in "contents/ledger/2026-12.jsonl?ref=ledger" "actions/runs/11/attempts/1/jobs?per_page=100"; do
    export FAKE_GH_FAIL="GET repos/o/r/$call=500"
    reconcile
    [ "$status" -eq 1 ]
    run grep -c '^{' <<<"$output"
    [ "$output" = 0 ]
  done
}

@test "tham số sai: thoát 2" {
  for a in "" 2026-13 2026-1 "2026-12; ls"; do
    run "$AI/reconcile.sh" "$a"
    [ "$status" -eq 2 ]
  done
}
