#!/usr/bin/env bats
# scripts/ai/run_result.sh: tính kết quả run từ context needs.

RR="$BATS_TEST_DIRNAME/../../scripts/ai/run_result.sh"

# n <job>=<result>[:<output result>][:<output reason>]...: needs, mặc định là build đạt ở vòng một.
n() {
  local out job rest
  out='{"gate":{"result":"success"},"agent_1":{"result":"success"},"verify_1":{"result":"success","outputs":{"result":"pass"}},
    "agent_2":{"result":"skipped"},"verify_2":{"result":"skipped"},"publish":{"result":"success"}}'
  for a in "$@"; do
    job="${a%%=*}" rest="${a#*=}::"
    out="$(jq -c --arg j "$job" --arg s "$rest" '($s | split(":")) as $p
      | .[$j] = {result: $p[0], outputs: {result: $p[1], reason: $p[2]}}' <<<"$out")"
  done
  export NEEDS="$out"
}
# is <mode> <result|reason|agent_reason|rounds>
is() {
  MODE="$1" run "$RR"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$(jq -r '"\(.result)|\(.reason)|\(.agent_reason)|\(.rounds)"' <<<"$output")" = "$2" ] || { echo "$NEEDS"; echo "$output"; return 1; }
}
FIRST_RED=verify_1=success:fail_code

@test "đạt vòng một: vòng hai skipped không phải lỗi" {
  n
  is build 'success|||1'
  is plan 'success|||1'
}

@test "build đạt vòng hai" {
  n $FIRST_RED agent_2=success verify_2=success:pass
  is build 'success|||2'
}

@test "đỏ cả hai vòng: rounds_exhausted" {
  n $FIRST_RED agent_2=success verify_2=success:fail_code publish=skipped
  is build 'failure|publish: skipped|rounds_exhausted|2'
}

@test "job lỗi đầu tiên cho lý do" {
  n agent_1=failure::quota verify_1=skipped publish=skipped
  is build 'failure|agent_1: failure,verify_1: skipped,publish: skipped|quota|1'
  n verify_1=failure:fail_infra:infra publish=skipped
  is build 'failure|verify_1: failure,publish: skipped|infra|1'
  n verify_1=failure:fail_code:spec_invalid publish=skipped
  is plan 'failure|verify_1: failure,publish: skipped|spec_invalid|1'
  n $FIRST_RED agent_2=failure::timeout publish=skipped
  is build 'failure|agent_2: failure,verify_2: skipped,publish: skipped|timeout|2'
  n $FIRST_RED agent_2=success verify_2=failure::patch_forbidden publish=skipped
  is build 'failure|verify_2: failure,publish: skipped|patch_forbidden|2'
  n publish=failure::base_moved
  is build 'failure|publish: failure|base_moved|1'
}

@test "job lỗi mà không có lý do thì không mượn lý do của job khác" {
  n agent_1=success::quota verify_1=failure publish=skipped
  is build 'failure|verify_1: failure,publish: skipped||1'
}

@test "job bắt buộc bị skipped là lỗi" {
  n agent_1=skipped verify_1=skipped publish=skipped
  is build 'failure|agent_1: skipped,verify_1: skipped,publish: skipped||0'
  n publish=skipped
  is build 'failure|publish: skipped||1'
  # cần vòng hai mà vòng hai không chạy
  n $FIRST_RED publish=skipped
  is build 'failure|agent_2: skipped,verify_2: skipped,publish: skipped||1'
  n $FIRST_RED agent_2=success publish=skipped
  is build 'failure|verify_2: skipped,publish: skipped||2'
}

@test "cancelled thắng, kể cả khi job khác lỗi" {
  n $FIRST_RED agent_2=cancelled publish=skipped
  is build 'cancelled|agent_2: cancelled,verify_2: skipped,publish: skipped||2'
  n agent_1=failure::quota verify_1=cancelled publish=skipped
  is build 'cancelled|agent_1: failure,verify_1: cancelled,publish: skipped|quota|1'
}

@test "publish xanh mà không vòng nào đạt vẫn là lỗi" {
  for r in '' fail_code fail_infra passed; do
    n "verify_1=success:$r"
    is plan 'failure|không có vòng nào đạt||1'
  done
  n $FIRST_RED agent_2=success verify_2=success
  is build 'failure|không có vòng nào đạt||2'
}

@test "plan không có vòng hai: fail_code không thành rounds_exhausted, vòng hai chạy lỗi vẫn bị tính" {
  n $FIRST_RED publish=skipped
  is plan 'failure|publish: skipped||1'
  n agent_2=failure
  is plan 'failure|agent_2: failure||2'
}

@test "thiếu job trong needs, NEEDS hỏng hoặc MODE lạ: không bao giờ ra success" {
  n
  NEEDS="$(jq -c 'del(.verify_1)' <<<"$NEEDS")"
  is build 'failure|verify_1: thiếu||1'
  n agent_1=skipped
  NEEDS="$(jq -c 'del(.agent_2)' <<<"$NEEDS")"
  is build 'failure|agent_1: skipped,agent_2: thiếu||1'
  NEEDS='{' MODE=build run "$RR"
  [ "$status" -ne 0 ]
  n
  MODE=khac run "$RR"
  [ "$status" -eq 2 ]
  unset NEEDS
  MODE=build run "$RR"
  [ "$status" -eq 2 ]
}

@test "rounds: chỉ bỏ vòng chắc chắn chưa gọi model" {
  # called <vòng 1> [vòng 2]: đặt output model_called.
  called() { NEEDS="$(jq -c --arg a "$1" --arg b "${2:-}" '.agent_1.outputs.model_called = $a | .agent_2.outputs.model_called = $b' <<<"$NEEDS")"; }
  n agent_1=failure::infra verify_1=skipped publish=skipped
  called false
  is build 'failure|agent_1: failure,verify_1: skipped,publish: skipped|infra|0'
  # đã gọi, output trống hoặc giá trị lạ: coi như đã gọi
  for v in true '' FALSE; do
    called "$v"
    is build 'failure|agent_1: failure,verify_1: skipped,publish: skipped|infra|1'
  done
  n agent_1=cancelled verify_1=skipped publish=skipped
  is build 'cancelled|agent_1: cancelled,verify_1: skipped,publish: skipped||1'
  # vòng hai hỏng trước khi gọi: chỉ cần usage của vòng một
  n $FIRST_RED agent_2=failure::infra publish=skipped
  called true false
  is build 'failure|agent_2: failure,verify_2: skipped,publish: skipped|infra|1'
}

@test "gate thuộc attempt khác: chưa gọi model nên rounds 0; cùng attempt thì đếm như thường" {
  n $FIRST_RED agent_2=success verify_2=failure publish=skipped
  NEEDS="$(jq -c '.gate.outputs = {attempt: "1"}' <<<"$NEEDS")"
  RUN_ATTEMPT=2 is build 'failure|verify_2: failure,publish: skipped||0'
  RUN_ATTEMPT=1 is build 'failure|verify_2: failure,publish: skipped||2'
}
