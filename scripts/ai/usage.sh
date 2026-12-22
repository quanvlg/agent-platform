#!/usr/bin/env bash
# Đổi kết quả `claude -p --output-format json` thành dòng token (CONTRACTS §5),
# mỗi model một dòng JSON gọn. Số liệu thiếu hoặc không phải số thì ghi null, không ghi 0.
# Không có modelUsage thì vẫn in một dòng toàn null, để tổng không bỏ sót lần gọi này.
# Dùng: usage.sh <boss|worker> <round> <claude.json>
#   0 đã in | 1 file không đọc được hoặc không phải một object JSON | 2 sai tham số
set -euo pipefail

usage() { echo "Dùng: usage.sh <boss|worker> <round> <claude.json>" >&2; exit 2; }

(( $# == 3 )) || usage
case "$1" in boss|worker) ;; *) usage ;; esac
[[ "$2" =~ ^[1-9][0-9]*$ ]] || usage

lines="$(jq -ces --arg role "$1" --argjson round "$2" '
  def num: if type == "number" then . else null end;
  if length != 1 or (.[0] | type) != "object" then error("không phải một object JSON") else .[0] end
  | (if .is_error == false then "ok" else "error" end) as $result
  | (.modelUsage | if type == "object" and length > 0 then to_entries else [{key: null, value: {}}] end)
  | .[]
  | {role: $role, round: $round, model: .key,
     input: (.value.inputTokens | num), output: (.value.outputTokens | num),
     cache_write: (.value.cacheCreationInputTokens | num),
     cache_read: (.value.cacheReadInputTokens | num), result: $result}
' "$3" 2>/dev/null)" || { echo "Không đọc được kết quả Claude: $3" >&2; exit 1; }
printf '%s\n' "$lines"
