#!/usr/bin/env bash
# Bước cuối của agent.yml (chạy với if: always()): nhả khoá, gắn nhãn kết quả, ghi sổ cái.
# Nhả khoá trước tiên, để lỗi ở các bước sau không làm kẹt hàng đợi. Chỉ đổi nhãn khi
# khoá là của RUN_ID; nếu không thì thoát 1.
# Thoát 0 nếu khoá và nhãn đều xử lý xong; 1 nếu có bước lỗi; 2 nếu RESULT không hợp lệ.
# Lỗi ghi sổ cái chỉ cảnh báo, không làm hỏng task.
#
# Env: REPO, RUN_ID, RUN_ATTEMPT, ISSUE_NUMBER, MODE, RESULT (success|failure|cancelled), REASON,
#      RUN_URL, NOW; tuỳ chọn:
#      AGENT_REASON  mã ở CONTRACTS §6 do run_result.sh chọn, thay cho REASON; giá trị khác bị bỏ qua.
#      USAGE_FILE    usage.jsonl từ artifact của agent, không tin cậy (CONTRACTS §5); mỗi vòng đã chạy
#                    một dòng đường dẫn. Từ hai vòng, thiếu hay hỏng một file thì tokens là null.
#      ROUNDS        số vòng đã gọi model (run_result.sh). 0 là chắc chắn chưa gọi: tokens là 0. Trống là
#                    không biết: thiếu usage thì tokens là null.
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

: "${RUN_ID:?}" "${RUN_ATTEMPT:?}" "${ISSUE_NUMBER:?}" "${MODE:?}" "${RUN_URL:?}"
[[ "$RUN_ATTEMPT" =~ ^[1-9][0-9]*$ ]] || { echo "RUN_ATTEMPT không hợp lệ" >&2; exit 2; }

case "${RESULT:-}" in
  success) final=ai:done ;;
  failure|cancelled) final=ai:failed ;;
  *) echo "RESULT không hợp lệ: '${RESULT:-}'" >&2; exit 2 ;;
esac

if [[ "$RESULT" != success ]]; then
  case "${AGENT_REASON:-}" in
    quota|infra|timeout|model_error|rounds_exhausted|patch_forbidden|spec_invalid|base_moved|pr_exists|ai_disabled)
      REASON="$AGENT_REASON" ;;
  esac
fi

errors=0
duration=null
owned=""
locked_rc=0
stuck=""    # khoá hỏng: lock.sh đã in cách Owner xoá tay, janitor không dọn được
lock_err="$(mktemp)"
trap 'rm -f "$API_STATUS_FILE" "$lock_err"' EXIT
# lock <tham số>: gọi lock.sh, vẫn in stderr của nó và giữ lại trong $lock_err.
lock() {
  local rc=0
  "$AI_DIR/lock.sh" "$@" 2>"$lock_err" || rc=$?
  cat "$lock_err" >&2
  return "$rc"
}
info="$(lock inspect)" || locked_rc=$?
if (( locked_rc == 0 )); then
  if [[ "$(jq -r .run_id <<<"$info")" == "$RUN_ID" ]]; then
    owned=1
    duration=$(( $(now) - $(jq -r .started_at <<<"$info") ))
  fi
elif (( locked_rc != 4 )); then
  if grep -q 'Owner xoá tay' "$lock_err"; then stuck=1; fi
  echo "::error::Không đọc được khoá (lock.sh inspect thoát $locked_rc)" >&2
  errors=$((errors + 1))
fi

# Không đọc được khoá không có nghĩa là không có khoá: vẫn thử nhả, trừ khi khoá hỏng. release chỉ xoá
# khoá của RUN_ID và in "released" khi đã xoá.
release_rc=0
if [[ -z "$stuck" ]] && { [[ -n "$owned" ]] || (( locked_rc != 0 && locked_rc != 4 )); }; then
  released="$(lock release "$RUN_ID")" || release_rc=$?
  if (( release_rc == 0 )); then
    [[ "$released" != released ]] || owned=1
  else
    errors=$((errors + 1))
    if (( release_rc == 5 )); then
      echo "::error::Khoá là của run khác, không nhả" >&2
    elif grep -q 'Owner xoá tay' "$lock_err"; then
      stuck=1
    else
      echo "::error::Không nhả được khoá; janitor sẽ dọn" >&2
    fi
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
    # GitHub báo cancelled cả khi có người huỷ lẫn khi job quá timeout-minutes.
    note=""
    if [[ "$RESULT" == cancelled ]]; then note=$'\n\nRun bị huỷ hoặc có job quá giờ; xem run để biết.'; fi
    comment "$ISSUE_NUMBER" "$(printf 'AI task thất bại (%s).\n\nLý do: %s%s\n\nRun: %s' \
      "$MODE" "${REASON:-không rõ}" "$note" "$RUN_URL")" || errors=$((errors + 1))
  else
    comment "$ISSUE_NUMBER" "AI đã xong ($MODE). Run: $RUN_URL" || errors=$((errors + 1))
  fi
}

if [[ -n "$owned" ]]; then
  update_issue
elif [[ -n "$stuck" ]]; then
  echo "::error::Không đổi nhãn issue #$ISSUE_NUMBER vì khoá hỏng. Xoá khoá xong mới gắn lại nhãn." >&2
  errors=$((errors + 1))
else
  echo "::error::Run $RUN_ID không giữ khoá, không đổi nhãn issue #$ISSUE_NUMBER. Muốn chạy lại thì gắn lại nhãn." >&2
  errors=$((errors + 1))
fi

# Luật tên model giống valid_model trong run_model.sh.
# read_usage <file>: in mảng usage. Sổ cái công khai và file đến từ job không tin cậy, nên chỉ
# giữ các trường của CONTRACTS §5 đã kiểm kiểu; một dòng sai thì bỏ cả file (thoát 1),
# vì tổng token thiếu dòng sẽ sai mà không ai biết.
read_usage() {
  local file="$1"
  if [[ -z "$file" || ( ! -e "$file" && ! -L "$file" ) ]]; then echo '[]'; return; fi
  [[ -f "$file" && ! -L "$file" ]] || return 1
  (( $(wc -c < "$file") <= 65536 )) || return 1
  jq -Rsce '
    def count: . == null or (type == "number" and . >= 0 and . <= 1e12 and . == floor);
    split("\n") | map(select(. != "") | fromjson)
    | if length <= 50 and all(.[];
        type == "object" and (.role == "boss" or .role == "worker")
        and (.round | type == "number" and . >= 1 and . <= 100 and . == floor)
        and (.model | . == null or (type == "string" and length <= 100
          and test("\\A[A-Za-z0-9][A-Za-z0-9._/\\[\\]-]*(:[A-Za-z0-9._\\[\\]-]+)*\\z")))
        and ([.input, .output, .cache_write, .cache_read] | all(.[]; count))
        and (.result == "ok" or .result == "error"))
      then map({role, round, model, input, output, cache_write, cache_read, result})
      else error("usage") end
  ' "$file" 2>/dev/null
}
usage_files=()
while IFS= read -r file; do usage_files+=("$file"); done <<<"${USAGE_FILE:-}"
usage='[]' complete=true
for file in "${usage_files[@]}"; do
  if ! part="$(read_usage "$file")"; then
    echo "::warning::usage của agent sai định dạng, ghi tokens: null"
    part='[]' complete=false
  elif (( ${#usage_files[@]} > 1 )) && [[ "$part" == '[]' ]]; then
    # Tổng của các vòng còn lại sẽ trông như đủ.
    echo "::warning::Thiếu usage của một vòng đã chạy, ghi tokens: null"
    complete=false
  fi
  usage="$(jq -c --argjson part "$part" '. + $part' <<<"$usage")"
done
rounds="${ROUNDS:-}"
[[ "$rounds" =~ ^[0-9]$ ]] || rounds=null

line="$(jq -nc \
  --argjson ts "$(now)" --argjson task "$ISSUE_NUMBER" --arg mode "$MODE" --arg run "$RUN_ID" \
  --arg result "$RESULT" --arg reason "${REASON:-}" --argjson dur "$duration" \
  --argjson attempt "$RUN_ATTEMPT" --argjson usage "$usage" \
  --argjson complete "$complete" --argjson rounds "$rounds" \
  '($usage | map(.input, .output, .cache_write, .cache_read)) as $n
  | {ts:$ts, task:$task, mode:$mode, run_id:$run, attempt:$attempt, result:$result, reason:$reason, duration_s:$dur,
    role:null, model:null,
    tokens:(if $rounds == 0 and $complete and ($n | length) == 0 then 0 elif ($complete | not) or ($n | length) == 0 or any($n[]; . == null) then null else ($n | add) end), cost_usd:null, rounds:$rounds, verify_result:null,
    merged:null, manual_edit:null, reverted:null, usage:$usage}')"
"$AI_DIR/ledger.sh" "$line" || echo "::warning::Không ghi được sổ cái cho run $RUN_ID"

(( errors == 0 )) || exit 1
