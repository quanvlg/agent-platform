#!/usr/bin/env bash
# Ghi một dòng JSON vào ledger/YYYY-MM.jsonl trên nhánh sổ cái (mặc định `ledger`).
# File của tháng lấy theo .ts của dòng (giây epoch), thiếu .ts thì theo giờ hiện tại.
# Khoá chống trùng: run_id và attempt (thiếu attempt coi là 1). Đã có thì bỏ qua.
# Dùng: ledger.sh '<json>'   0 đã ghi hoặc đã có | 2 không phải một object có run_id, hoặc .ts không phải số nguyên | 1 lỗi sau 3 lần thử,
#                       hoặc đọc được file nhưng nội dung không dùng được (không ghi)
# Nhánh sổ cái phải có sẵn (tạo một lần lúc cài đặt). Thử lại khi xung đột vì có thể
# nhiều run cùng ghi.
# Env: REPO, LEDGER_BRANCH (mặc định ledger), LEDGER_RETRY_SLEEP (giây, mặc định 2), NOW.
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"
# shellcheck source=scripts/ai/ledger_lib.sh
source "$AI_DIR/ledger_lib.sh"

(( $# == 1 )) || { echo "Dùng: ledger.sh '<json>'" >&2; exit 2; }
line="$(jq -ces 'if length == 1 and (.[0] | type) == "object" then .[0] else error("x") end' <<<"$1" 2>/dev/null)" \
  || { echo "Dòng sổ cái không phải một object JSON hợp lệ" >&2; exit 2; }
run_id="$(jq -r '.run_id // "" | tostring' <<<"$line")"
[[ -n "$run_id" ]] || { echo "Dòng sổ cái thiếu run_id" >&2; exit 2; }
run_attempt="$(jq -r '.attempt // 1 | tostring' <<<"$line")"

jq -e 'if has("ts") then .ts | type == "number" and . == floor and . >= 0 and . < 1e11 else true end' \
  <<<"$line" >/dev/null || { echo ".ts của dòng sổ cái phải là số nguyên giây epoch" >&2; exit 2; }
t="$(jq -r 'if has("ts") then .ts | floor else "" end' <<<"$line")"
month="$(month_of "${t:-$(now)}")"
path="ledger/$month.jsonl"
branch="${LEDGER_BRANCH:-ledger}"

# Nội dung sổ đi qua file, không qua tham số: Linux giới hạn mỗi tham số 128 KB.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"; rm -f "$API_STATUS_FILE"' EXIT

for attempt in 1 2 3; do
  sha="" old=""
  if cur="$(api "repos/$REPO/contents/$path?ref=$branch")"; then
    # Ghi đè khi không đọc được nội dung cũ sẽ xoá cả tháng (vd file trên 1 MB trả
    # encoding "none", content rỗng), nên dừng ngay.
    decode_ledger "$cur" || { echo "Không đọc được nội dung sổ cái $path, không ghi" >&2; exit 1; }
  elif [[ "$(api_status)" != 404 ]]; then
    sleep "${LEDGER_RETRY_SLEEP:-2}"
    continue
  fi

  # Kiểm ở mỗi lần thử: run khác có thể vừa ghi. Dòng cũ hỏng thì bỏ qua khi so.
  found="$(jq -Rr --arg r "$run_id" --arg a "$run_attempt" \
    'fromjson? | objects | select((.run_id | tostring) == $r and (.attempt // 1 | tostring) == $a) | 1' <<<"$old")"
  if [[ -n "$found" ]]; then
    echo "Sổ cái run $run_id attempt $run_attempt đã có, bỏ qua"
    exit 0
  fi

  printf '%s%s\n' "${old:+$old$'\n'}" "$line" | base64 | tr -d '\n' > "$tmp/content"
  jq -n --rawfile content "$tmp/content" --arg message "ledger: $path" --arg branch "$branch" --arg sha "$sha" \
    '{message:$message, branch:$branch, content:$content} + (if $sha == "" then {} else {sha:$sha} end)' \
    > "$tmp/body.json"
  if api -X PUT "repos/$REPO/contents/$path" --input "$tmp/body.json" >/dev/null; then
    exit 0
  fi
  echo "Ghi sổ cái lỗi (lần $attempt, HTTP $(api_status))" >&2
  sleep "${LEDGER_RETRY_SLEEP:-2}"
done
exit 1
