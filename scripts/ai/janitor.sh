#!/usr/bin/env bash
# Chạy định kỳ (janitor.yml). Dọn hai loại kẹt:
#   1. Khoá quá hạn: run giữ khoá đã kết thúc hoặc không còn, hoặc quá TTL.
#   2. Issue còn ai:running nhưng không phải issue của khoá đang sống.
# Issue bị dọn được chuyển sang ai:failed kèm comment. Chỉ gắn ai:failed khi chính
# janitor gỡ được ai:running; nếu finalize đã gỡ trước thì bỏ qua.
# Env: REPO, NOW (tuỳ chọn).
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

errors=0

# mark_failed <issue> <lý do>
mark_failed() {
  local rc=0
  label_remove "$1" ai:running || rc=$?
  case "$rc" in
    0)
      label_add "$1" ai:failed || errors=$((errors + 1))
      comment "$1" "janitor: đã chuyển task sang ai:failed. Lý do: $2. Gắn lại nhãn để chạy lại." \
        || errors=$((errors + 1))
      ;;
    4) echo "Issue #$1 đã được xử lý trước đó, bỏ qua" ;;
    *) errors=$((errors + 1)) ;;
  esac
}

# Lấy danh sách issue đang ai:running TRƯỚC khi đọc khoá: gate luôn lấy khoá trước khi
# gắn ai:running, nên issue nào có trong danh sách mà không phải của khoá đọc sau đó
# thì chắc chắn đã kẹt.
running="$(api "repos/$REPO/issues?labels=ai:running&state=open&per_page=100" --jq '.[].number')"

live_issue=""
rc=0
info="$("$AI_DIR/lock.sh" inspect)" || rc=$?
if (( rc == 0 )); then
  run_id="$(jq -r .run_id <<<"$info")"
  issue="$(jq -r .issue <<<"$info")"
  deadline=$(( $(jq -r .started_at <<<"$info") + $(jq -r .ttl <<<"$info") ))
  reason=""

  if status="$(api "repos/$REPO/actions/runs/$run_id" --jq .status)"; then
    [[ "$status" == completed ]] && reason="run $run_id đã kết thúc mà không nhả khoá"
  elif [[ "$(api_status)" == 404 ]]; then
    reason="run $run_id không còn tồn tại"
  else
    errors=$((errors + 1))
  fi
  if [[ -z "$reason" ]] && (( $(now) > deadline )); then
    reason="khoá quá TTL"
  fi

  if [[ -n "$reason" ]]; then
    echo "Dọn khoá của issue #$issue: $reason"
    rc=0
    "$AI_DIR/lock.sh" release-stale "$(jq -r .sha <<<"$info")" || rc=$?
    case "$rc" in
      0) mark_failed "$issue" "$reason" ;;
      5) echo "Khoá vừa đổi chủ, để lần sau" ;;
      *) errors=$((errors + 1)) ;;
    esac
  else
    live_issue="$issue"
  fi
elif (( rc != 4 )); then
  exit 1
fi

for n in $running; do
  [[ "$n" == "$live_issue" ]] && continue
  mark_failed "$n" "issue ở ai:running nhưng không giữ khoá"
done

(( errors == 0 )) || exit 1
