#!/usr/bin/env bats
# .github/workflows/agent.yml: điều kiện job và bước chặn chạy lại lẻ job.

setup() { WF="$BATS_TEST_DIRNAME/../../.github/workflows/agent.yml"; }

job() { awk -v j="  $1:" '$0==j {on=1; next} /^  [a-z_0-9]+:$/ {on=0} on' "$WF"; }
first_step() { job "$1" | awk '/^    steps:$/ {s=1; next} s && /^      - / {print; exit}'; }
# Thân `run: |` của bước đầu tiên.
first_run() {
  job "$1" | awk '/^    steps:$/ {s=1; next} s && /^      - / {n++} n==2 {exit}
    n==1 && /^        run: \|$/ {r=1; next} r && /^          / {print substr($0, 11); next} {r=0}'
}

@test "agent, verify, publish: bước đầu chặn khi attempt khác attempt của gate" {
  for j in agent verify publish; do
    [ "$(first_step "$j")" = "      - name: Chặn chạy lại lẻ job" ]
    job "$j" | grep -qF 'GATE_ATTEMPT: ${{ needs.gate.outputs.attempt }}'
    job "$j" | grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}'
    script="$(first_run "$j")"
    GATE_ATTEMPT=1 RUN_ATTEMPT=1 run bash -c "$script"
    [ "$status" -eq 0 ]
    GATE_ATTEMPT=1 RUN_ATTEMPT=2 run bash -c "$script"
    [ "$status" -eq 1 ]
    case "$output" in *"::error::"*"gắn lại nhãn"*) ;; *) return 1 ;; esac
    GATE_ATTEMPT='' RUN_ATTEMPT=1 run bash -c "$script"
    [ "$status" -eq 1 ]
  done
}

@test "bước chặn không bị bỏ qua được, và gate xuất attempt" {
  for j in agent verify publish; do
    ! job "$j" | grep -qE 'continue-on-error' || return 1
  done
  job gate | grep -qF 'attempt: ${{ steps.gate.outputs.attempt }}'
  job gate | grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}'
  job verify | grep -qF 'needs: [gate, agent]'
  job publish | grep -qF 'needs: [gate, verify]'
}

@test "điều kiện job: agent theo proceed; finalize always() khi đã khoá" {
  job agent | grep -qxF "    if: needs.gate.outputs.proceed == 'true'"
  job finalize | grep -qxF "    if: always() && needs.gate.outputs.locked == 'true'"
  job finalize | grep -qxF "    needs: [gate, agent, verify, publish]"
}

# step <job> <tên>: nội dung một bước; body: thân `run: |` của nội dung đó.
step() { job "$1" | awk -v n="      - name: $2" '/^      - / {on=($0==n)} on'; }
body() { awk '/^        run: \|$/ {r=1; next} r && /^          / {print substr($0, 11); next} {r=0}'; }

@test "finalize: tải usage theo ID của attempt này, lỗi hay treo cũng không chặn nhả khoá" {
  s="$(step finalize 'Tải usage của agent')"
  grep -qxF "        if: needs.agent.outputs.artifact_id != '' && needs.gate.outputs.attempt == github.run_attempt" <<<"$s"
  grep -qxF "        continue-on-error: true" <<<"$s"
  grep -qE '^        timeout-minutes: [12]$' <<<"$s"
  grep -qF 'artifact-ids: ${{ needs.agent.outputs.artifact_id }}' <<<"$s"
  grep -qxF '          path: agent-output' <<<"$s"
  s="$(step finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái')"
  grep -qF 'RUN_ATTEMPT: ${{ github.run_attempt }}' <<<"$s"
  grep -qxF '          USAGE_FILE: agent-output/usage.jsonl' <<<"$s"
}

@test "agent: xuất reason và ID artifact; agent lỗi vẫn upload usage" {
  job agent | grep -qxF '      reason: ${{ steps.agent.outputs.reason }}'
  job agent | grep -qxF '      artifact_id: ${{ steps.upload.outputs.artifact-id }}'
  job agent | grep -qxF "        if: always() && steps.agent.outcome != 'skipped'"
}

@test "agent giả: usage.jsonl mẫu được finalize nhận" {
  cd "$BATS_TEST_TMPDIR"
  bash -c "$(step agent 'Agent giả (GĐ2 chưa gọi model)' | body)"
  [ -s out/usage.jsonl ]
  load helper
  setup_fake_github
  seed_lock 111 7 1 3000
  RUN_ID=111 RUN_ATTEMPT=1 ISSUE_NUMBER=7 MODE=plan RESULT=success RUN_URL=u NOW=1796083200 \
    USAGE_FILE=out/usage.jsonl run "$AI/finalize.sh"
  [ "$status" -eq 0 ]
  [ "$(jq '.tokens > 0' "$FAKE_GH_STATE/files/ledger/ledger/2026-12.jsonl")" = true ]
}

@test "finalize: tính RESULT, REASON và AGENT_REASON từ needs" {
  cd "$BATS_TEST_TMPDIR"
  mkdir -p platform/scripts/ai
  printf '#!/usr/bin/env bash\necho "$RESULT|$REASON|$AGENT_REASON"\n' > platform/scripts/ai/finalize.sh
  chmod +x platform/scripts/ai/finalize.sh
  script="$(step finalize 'Nhả khoá, gắn nhãn kết quả, ghi sổ cái' | body)"
  # needs <agent> <verify> <outputs của agent>
  needs() { jq -nc --arg a "$1" --arg v "$2" --argjson o "$3" '{gate:{result:"success"},agent:{result:$a,outputs:$o},verify:{result:$v}}'; }
  NEEDS="$(needs failure skipped '{"reason":"quota"}')" run bash -c "$script"
  [ "$output" = 'failure|agent: failure,verify: skipped|quota' ]
  NEEDS="$(needs failure skipped '{}')" run bash -c "$script"
  [ "$output" = 'failure|agent: failure,verify: skipped|' ]
  # agent đạt mà verify lỗi: reason của agent không giải thích được lỗi này
  NEEDS="$(needs success failure '{"reason":"quota"}')" run bash -c "$script"
  [ "$output" = 'failure|verify: failure|' ]
  NEEDS="$(needs skipped skipped '{}')" run bash -c "$script"
  [ "$output" = 'failure|agent: skipped,verify: skipped|' ]
  NEEDS="$(needs success success '{}')" run bash -c "$script"
  [ "$output" = 'success||' ]
}
