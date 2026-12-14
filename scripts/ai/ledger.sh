#!/usr/bin/env bash
# Ghi một dòng JSON vào ledger/YYYY-MM.jsonl trên nhánh sổ cái (mặc định `ledger`).
# Dùng: ledger.sh '<json>'   0 đã ghi | 2 dòng không phải JSON | 1 lỗi sau 3 lần thử
# Nhánh sổ cái phải có sẵn (tạo một lần lúc cài đặt). Thử lại khi xung đột vì có thể
# nhiều run cùng ghi.
# Env: REPO, LEDGER_BRANCH (mặc định ledger), LEDGER_RETRY_SLEEP (giây, mặc định 2), NOW.
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

(( $# == 1 )) || { echo "Dùng: ledger.sh '<json>'" >&2; exit 2; }
line="$(jq -c . <<<"$1" 2>/dev/null)" || { echo "Dòng sổ cái không phải JSON hợp lệ" >&2; exit 2; }

t="$(now)"
month="$(date -u -d "@$t" +%Y-%m 2>/dev/null || date -u -r "$t" +%Y-%m)"
path="ledger/$month.jsonl"
branch="${LEDGER_BRANCH:-ledger}"

for attempt in 1 2 3; do
  sha="" old=""
  if cur="$(api "repos/$REPO/contents/$path?ref=$branch")"; then
    sha="$(jq -r .sha <<<"$cur")"
    old="$(jq -r .content <<<"$cur" | tr -d '\n' | base64 -d)"
  elif [[ "$(api_status)" != 404 ]]; then
    sleep "${LEDGER_RETRY_SLEEP:-2}"
    continue
  fi

  content="$(printf '%s%s\n' "${old:+$old$'\n'}" "$line" | base64 | tr -d '\n')"
  args=(-X PUT "repos/$REPO/contents/$path" -f message="ledger: $path" -f branch="$branch" -f content="$content")
  [[ -n "$sha" ]] && args+=(-f sha="$sha")
  if api "${args[@]}" >/dev/null; then
    exit 0
  fi
  echo "Ghi sổ cái lỗi (lần $attempt, HTTP $(api_status))" >&2
  sleep "${LEDGER_RETRY_SLEEP:-2}"
done
exit 1
