#!/usr/bin/env bash
# Tính kết quả của một run từ context `needs` của job finalize trong agent.yml.
# In một object JSON:
#   result        success | failure | cancelled
#   reason        các job làm run không đạt, "<job>: <kết quả>", cách nhau bằng dấu phẩy
#   agent_reason  mã CONTRACTS §6: rounds_exhausted, hoặc output reason của job lỗi đầu tiên
#   rounds        số vòng cần có usage: chỉ bỏ vòng chắc chắn chưa gọi model, tức job agent bị skipped
#                 hoặc output model_called là "false". Không biết thì tính là đã gọi.
#                 Gate thuộc attempt khác ("Re-run failed jobs") thì mọi job agent của attempt này đều bị
#                 chặn, output là của attempt cũ: 0.
# Vòng hai chỉ bắt buộc khi build và verify_1 ra fail_code; ngoài ra vòng hai bị skipped là bình thường.
# Mọi job khác bị skipped đều là lỗi. success đòi có vòng đạt, không chỉ là mọi job đều xanh.
# Env: NEEDS (toJSON(needs)), MODE (plan|build), RUN_ATTEMPT (trống thì không so attempt).
# Thoát 0 đã in | 2 thiếu biến | khác: NEEDS hỏng.
set -euo pipefail

[[ -n "${NEEDS:-}" && ( "${MODE:-}" == plan || "${MODE:-}" == build ) ]] || {
  echo "run_result.sh: cần NEEDS và MODE (plan|build)" >&2
  exit 2
}

jq -ce --arg mode "$MODE" --arg attempt "${RUN_ATTEMPT:-}" '
  . as $needs
  | def state($job): $needs[$job].result // "thiếu";
    def verdict($job): if state($job) == "success" then $needs[$job].outputs.result else null end;
    ["gate", "agent_1", "verify_1", "agent_2", "verify_2", "publish"] as $jobs
  | ($mode == "build" and verdict("verify_1") == "fail_code") as $second
  | [$jobs[] | select(state(.) != "success")
      | select(((. == "agent_2" or . == "verify_2") and state(.) == "skipped" and ($second | not)) | not)] as $bad
  | (if $second then "verify_2" else "verify_1" end) as $last
  | {
      result: (if any($jobs[]; state(.) == "cancelled") then "cancelled"
        elif ($bad | length) == 0 and verdict($last) == "pass" then "success"
        else "failure" end),
      reason: (if ($bad | length) > 0 then $bad | map("\(.): \(state(.))") | join(",")
        elif verdict($last) == "pass" then ""
        else "không có vòng nào đạt" end),
      agent_reason: (if $second and verdict("verify_2") == "fail_code" then "rounds_exhausted"
        else first(($jobs[] | select(state(.) == "failure") | $needs[.].outputs.reason // ""), "") end),
      rounds: (if $attempt != "" and ($needs.gate.outputs.attempt // $attempt) != $attempt then 0 else [("agent_1", "agent_2") | select(state(.) != "skipped" and $needs[.].outputs.model_called != "false")] | length end)
    }' <<<"$NEEDS"
