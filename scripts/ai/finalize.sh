#!/usr/bin/env bash
# Bước cuối của agent.yml (chạy với if: always()): nhả khoá, gắn nhãn kết quả, ghi sổ cái.
# Nhả khoá trước tiên, để lỗi ở các bước sau không làm kẹt hàng đợi. Chỉ đổi nhãn khi
# khoá là của RUN_ID; nếu không thì thoát 1.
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
owned=""
locked_rc=0
info="$("$AI_DIR/lock.sh" inspect)" || locked_rc=$?
if (( locked_rc == 0 )); then
  if [[ "$(jq -r .run_id <<<"$info")" == "$RUN_ID" ]]; then
    owned=1
    duration=$(( $(now) - $(jq -r .started_at <<<"$info") ))
  fi
elif (( locked_rc != 4 )); then
  echo "::error::Không đọc được khoá (lock.sh inspect thoát $locked_rc)" >&2
  errors=$((errors + 1))
fi

# Không đọc được khoá không có nghĩa là không có khoá: vẫn thử nhả. release chỉ xoá
# khoá của RUN_ID và in "released" khi đã xoá.
if [[ -n "$owned" ]] || (( locked_rc != 0 && locked_rc != 4 )); then
  if released="$("$AI_DIR/lock.sh" release "$RUN_ID")"; then
    [[ "$released" != released ]] || owned=1
  else
    echo "::error::Không nhả được khoá; janitor sẽ dọn" >&2
    errors=$((errors + 1))
  fi
fi

# Chỉ đổi nhãn và comment khi khoá là của run này. Run khác (hoặc "Re-run failed jobs")
# không được ghi đè trạng thái của task đang chạy.
update_issue() {
  # Gắn kết quả trước rồi mới gỡ: gắn lỗi thì issue còn ai:running và janitor dọn được.
  if label_add "$ISSUE_NUMBER" "$final"; then
    rc=0
    label_remove "$ISSUE_NUMBER" ai:running || rc=$?
    if (( rc != 0 && rc != 4 )); then errors=$((errors + 1)); fi
    # Issue chỉ mang một nhãn trạng thái: gỡ kết quả còn lại.
    if [[ "$final" == ai:done ]]; then other=ai:failed; else other=ai:done; fi
    rc=0
    label_remove "$ISSUE_NUMBER" "$other" || rc=$?
    if (( rc != 0 && rc != 4 )); then
      echo "::error::Không gỡ được nhãn $other của issue #$ISSUE_NUMBER" >&2
      errors=$((errors + 1))
    fi
  else
    errors=$((errors + 1))
  fi

  if [[ "$final" == ai:failed ]]; then
    comment "$ISSUE_NUMBER" "$(printf 'AI task thất bại (%s).\n\nLý do: %s\n\nRun: %s' \
      "$MODE" "${REASON:-không rõ}" "$RUN_URL")" || errors=$((errors + 1))
  else
    comment "$ISSUE_NUMBER" "AI đã xong ($MODE). Run: $RUN_URL" || errors=$((errors + 1))
  fi
}

if [[ -n "$owned" ]]; then
  update_issue
else
  echo "::error::Run $RUN_ID không giữ khoá, không đổi nhãn issue #$ISSUE_NUMBER. Muốn chạy lại thì gắn lại nhãn." >&2
  errors=$((errors + 1))
fi

line="$(jq -nc \
  --argjson ts "$(now)" --argjson task "$ISSUE_NUMBER" --arg mode "$MODE" --arg run "$RUN_ID" \
  --arg result "$RESULT" --arg reason "${REASON:-}" --argjson dur "$duration" \
  '{ts:$ts, task:$task, mode:$mode, run_id:$run, result:$result, reason:$reason, duration_s:$dur,
    role:null, model:null, tokens:null, cost_usd:null, rounds:0, verify_result:null,
    merged:null, manual_edit:null, reverted:null}')"
"$AI_DIR/ledger.sh" "$line" || echo "::warning::Không ghi được sổ cái cho run $RUN_ID"

(( errors == 0 )) || exit 1
