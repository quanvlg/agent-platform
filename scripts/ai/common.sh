#!/usr/bin/env bash
# Hàm dùng chung cho scripts/ai/*.sh. Chỉ để `source`, không chạy trực tiếp.
# Yêu cầu: gh (đã có GH_TOKEN), jq. Env bắt buộc: REPO=owner/repo.

: "${REPO:?REPO chưa đặt (owner/repo)}"

# shellcheck disable=SC2034  # dùng bởi các script source file này
AI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
API_STATUS_FILE="$(mktemp)"
trap 'rm -f "$API_STATUS_FILE"' EXIT

now() { echo "${NOW:-$(date +%s)}"; }

# api <gh api args...>: in body ra stdout. Ghi mã HTTP của lần gọi gần nhất vào file
# để đọc được cả khi api chạy trong $(...). Lỗi 404 không in ra stderr vì mọi nơi gọi
# đều tự xử lý 404; các lỗi khác vẫn in để có dấu vết trong log.
api() {
  local err rc=0
  err="$(mktemp)"
  gh api "$@" 2>"$err" || rc=$?
  if (( rc == 0 )); then
    echo 200 > "$API_STATUS_FILE"
  else
    local code
    # Lỗi mạng không có mã HTTP: grep thoát 1, không được để set -e dừng trước khi in log.
    code="$(grep -oE 'HTTP [0-9]{3}' "$err" | tail -1 | cut -d' ' -f2 || true)"
    echo "${code:-000}" > "$API_STATUS_FILE"
    [[ "$code" == 404 ]] || cat "$err" >&2
  fi
  rm -f "$err"
  return "$rc"
}

api_status() { cat "$API_STATUS_FILE"; }

# label_remove <issue> <label>: 0 = đã gỡ | 4 = issue không có nhãn này | 1 = lỗi khác
label_remove() {
  if api -X DELETE "repos/$REPO/issues/$1/labels/$2" >/dev/null; then return 0; fi
  [[ "$(api_status)" == 404 ]] && return 4
  return 1
}

# label_add <issue> <label>...: nhãn chưa tồn tại trong repo sẽ được GitHub tự tạo.
label_add() {
  local issue="$1" args=() l
  shift
  for l in "$@"; do args+=(-f "labels[]=$l"); done
  api -X POST "repos/$REPO/issues/$issue/labels" "${args[@]}" >/dev/null
}

# comment <issue> <body>
comment() { api -X POST "repos/$REPO/issues/$1/comments" -f body="$2" >/dev/null; }
