#!/usr/bin/env bash
# Kiểm tra tính nhất quán giữa docs/tasks/TASK-*.md và bảng task trong PROGRESS.md.
# Quy tắc: docs/tasks/README.md. Dùng: bash scripts/check-progress.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TASK_DIR="$ROOT/docs/tasks"
PROGRESS="$ROOT/PROGRESS.md"
VALID_STATUSES='Not Started|Ready|In Progress|Blocked|In Review|Done'
REQUIRED_SECTIONS=("## Goal" "## Acceptance criteria" "## Verification" "## Handoff")

errors=0
fail() { echo "ERROR: $*" >&2; errors=$((errors + 1)); }

# field <file> <name>: giá trị của dòng bảng đầu tiên dạng "| name | value |"
field() {
  awk -F'|' -v k="$2" '
    { key = $2; gsub(/^[ \t]+|[ \t]+$/, "", key) }
    key == k { v = $3; gsub(/^[ \t]+|[ \t]+$/, "", v); print v; exit }
  ' "$1"
}

# progress_status <id>: cột Status (cột 6) của dòng task trong PROGRESS.md
progress_status() {
  awk -F'|' -v k="$1" '
    { id = $2; gsub(/^[ \t]+|[ \t]+$/, "", id) }
    id == k { s = $7; gsub(/^[ \t]+|[ \t]+$/, "", s); print s; exit }
  ' "$PROGRESS"
}

[ -f "$PROGRESS" ] || { echo "ERROR: thiếu PROGRESS.md" >&2; exit 1; }
[ -d "$TASK_DIR" ] || { echo "ERROR: thiếu thư mục docs/tasks" >&2; exit 1; }

shopt -s nullglob
task_count=0
for f in "$TASK_DIR"/TASK-*.md; do
  task_count=$((task_count + 1))
  name="$(basename "$f" .md)"
  if ! [[ "$name" =~ ^TASK-[0-9]{3}$ ]]; then
    fail "$name: tên file phải có dạng TASK-NNN.md"
    continue
  fi

  id="$(field "$f" ID)"
  [ "$id" = "$name" ] || fail "$name: trường ID ('$id') không khớp tên file"

  status="$(field "$f" Status)"
  echo "$status" | grep -Eqx "$VALID_STATUSES" || fail "$name: Status không hợp lệ: '$status'"

  for section in "${REQUIRED_SECTIONS[@]}"; do
    grep -qx "$section" "$f" || fail "$name: thiếu mục '$section'"
  done

  if [ "$status" = "Done" ]; then
    open_ac="$(awk '/^## /{ in_ac = ($0 == "## Acceptance criteria"); next } in_ac && /^- \[ \]/' "$f")"
    [ -z "$open_ac" ] || fail "$name: Status Done nhưng còn acceptance criteria chưa tick"
  fi

  row_status="$(progress_status "$name")"
  if [ -z "$row_status" ]; then
    fail "$name: chưa có dòng trong bảng Tasks của PROGRESS.md"
  elif [ "$row_status" != "$status" ]; then
    fail "$name: Status lệch (task file: '$status', PROGRESS.md: '$row_status')"
  fi
done

progress_ids="$(grep -oE '^\| *TASK-[0-9]{3} *\|' "$PROGRESS" | grep -oE 'TASK-[0-9]{3}' || true)"
for id in $progress_ids; do
  [ -f "$TASK_DIR/$id.md" ] || fail "$id: có trong PROGRESS.md nhưng thiếu docs/tasks/$id.md"
done
for dup in $(echo "$progress_ids" | sort | uniq -d); do
  fail "$dup: xuất hiện nhiều lần trong PROGRESS.md"
done

if [ "$errors" -gt 0 ]; then
  echo "check-progress: $errors lỗi" >&2
  exit 1
fi
echo "check-progress: OK ($task_count task)"
