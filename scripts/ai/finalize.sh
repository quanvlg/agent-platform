#!/usr/bin/env bash
# Bước cuối của agent.yml (chạy với if: always()): nhả khoá, gắn nhãn kết quả, ghi sổ cái.
# Nhả khoá trước tiên, để lỗi ở các bước sau không làm kẹt hàng đợi.
# Thoát 0 nếu khoá và nhãn đều xử lý xong; 1 nếu có bước lỗi; 2 nếu RESULT không hợp lệ.
# Lỗi ghi sổ cái chỉ cảnh báo, không làm hỏng task.
#
# Env: REPO, RUN_ID, ISSUE_NUMBER, MODE, RESULT (success|failure|cancelled), REASON, RUN_URL, NOW.
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

: "${RUN_ID:?}" "${ISSUE_NUMBER:?}" "${MODE:?}" "${RUN_URL:?}"

case "${RESULT:-}" in
  success) final=ai:done ;;
  failure|cancelled) final=ai:failed ;;
  *) echo "RESULT không hợp lệ: '${RESULT:-}'" >&2; exit 2 ;;
esac

errors=0
duration=null
info="$("$AI_DIR/lock.sh" inspect)" || info=""
if [[ -n "$info" && "$(jq -r .run_id <<<"$info")" == "$RUN_ID" ]]; then
  duration=$(( $(now) - $(jq -r .started_at <<<"$info") ))
fi

if ! "$AI_DIR/lock.sh" release "$RUN_ID"; then
  echo "::error::Không nhả được khoá; janitor sẽ dọn khi quá hạn" >&2
  errors=$((errors + 1))
fi

rc=0
label_remove "$ISSUE_NUMBER" ai:running || rc=$?
if (( rc != 0 && rc != 4 )); then errors=$((errors + 1)); fi
label_add "$ISSUE_NUMBER" "$final" || errors=$((errors + 1))
# Issue chỉ mang một nhãn trạng thái: gỡ kết quả còn lại.
if [[ "$final" == ai:done ]]; then other=ai:failed; else other=ai:done; fi
rc=0
label_remove "$ISSUE_NUMBER" "$other" || rc=$?
if (( rc != 0 && rc != 4 )); then
  echo "::error::Không gỡ được nhãn $other của issue #$ISSUE_NUMBER" >&2
  errors=$((errors + 1))
fi

if [[ "$final" == ai:failed ]]; then
  comment "$ISSUE_NUMBER" "$(printf 'AI task thất bại (%s).\n\nLý do: %s\n\nRun: %s' \
    "$MODE" "${REASON:-không rõ}" "$RUN_URL")" || errors=$((errors + 1))
else
  comment "$ISSUE_NUMBER" "AI đã xong ($MODE). Run: $RUN_URL" || errors=$((errors + 1))
fi

line="$(jq -nc \
  --argjson ts "$(now)" --argjson task "$ISSUE_NUMBER" --arg mode "$MODE" --arg run "$RUN_ID" \
  --arg result "$RESULT" --arg reason "${REASON:-}" --argjson dur "$duration" \
  '{ts:$ts, task:$task, mode:$mode, run_id:$run, result:$result, reason:$reason, duration_s:$dur,
    role:null, model:null, tokens:null, cost_usd:null, rounds:0, verify_result:null,
    merged:null, manual_edit:null, reverted:null}')"
"$AI_DIR/ledger.sh" "$line" || echo "::warning::Không ghi được sổ cái cho run $RUN_ID"

(( errors == 0 )) || exit 1
