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
