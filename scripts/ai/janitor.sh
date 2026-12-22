#!/usr/bin/env bash
# Chạy định kỳ (janitor.yml). Dọn hai loại kẹt:
#   1. Khoá mồ côi: run giữ khoá đã kết thúc hoặc không còn. Quá TTL mà chưa xác nhận
#      được điều đó thì giữ khoá và báo lỗi, không để hai run AI chạy đồng thời.
#   2. Issue còn ai:running nhưng không phải issue của khoá đang sống.
# Issue bị dọn được chuyển sang ai:failed kèm comment. Chỉ gắn ai:failed khi chính
# janitor gỡ được ai:running; nếu finalize đã gỡ trước thì bỏ qua.
# finalize nhả khoá rồi mới đổi nhãn, nên issue loại 2 có thể chỉ là finalize đang chạy dở: chờ một
# lần rồi đọc lại khoá, còn kẹt mới dọn.
# Env: REPO, NOW (tuỳ chọn), JANITOR_RECHECK_SECONDS (mặc định 30).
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
      finish_failed "$1" "$2"
      ;;
    4) echo "Issue #$1 đã được xử lý trước đó, bỏ qua" ;;
    *) errors=$((errors + 1)) ;;
  esac
}

# finish_failed <issue> <lý do>: phần sau khi đã gắn ai:failed.
finish_failed() {
  local rc=0
  label_remove "$1" ai:done || rc=$?
  if (( rc != 0 && rc != 4 )); then
    echo "::error::Không gỡ được nhãn ai:done của issue #$1" >&2
    errors=$((errors + 1))
  fi
  comment "$1" "janitor: đã chuyển task sang ai:failed. Lý do: $2. Gắn lại nhãn để chạy lại." \
    || errors=$((errors + 1))
}

# mark_orphan <issue> <mode> <lý do> <sha>: issue của khoá <sha> vừa dọn. Nếu gate chết trước khi gắn
# ai:running thì issue không có nhãn đó nhưng vẫn chưa được xử lý.
mark_orphan() {
  local labels new rc=0
  if ! labels="$(api "repos/$REPO/issues/$1/labels" --jq '.[].name')"; then
    echo "::error::Không đọc được nhãn của issue #$1" >&2
    errors=$((errors + 1))
    return
  fi
  # Khoá đã trống từ lúc nhả: run mới của chính issue này có thể đã lấy, nhãn vừa đọc là của nó.
  # Cùng sha là API còn trả khoá vừa xoá.
  new="$("$AI_DIR/lock.sh" inspect)" || rc=$?
  if (( rc == 0 )) && jq -e --argjson i "$1" --arg s "$4" '.issue == $i and .sha != $s' <<<"$new" >/dev/null; then
    echo "Issue #$1 đã có run mới, bỏ qua"
    return
  elif (( rc != 0 && rc != 4 )); then
    errors=$((errors + 1))
    return
  fi
  rc=0
  if grep -qxF ai:running <<<"$labels"; then
    mark_failed "$1" "$3"
    return
  fi
  # finalize đã xử lý xong: có kết quả và không còn nhãn kích hoạt.
  if grep -qxE 'ai:(done|failed)' <<<"$labels" && ! grep -qxF "ai:$2" <<<"$labels"; then
    echo "Issue #$1 đã được xử lý trước đó, bỏ qua"
    return
  fi
  if ! label_add "$1" ai:failed; then
    errors=$((errors + 1))
    return
  fi
  label_remove "$1" "ai:$2" || rc=$?
  if (( rc != 0 && rc != 4 )); then errors=$((errors + 1)); fi
  finish_failed "$1" "$3"
}

# Lấy danh sách issue đang ai:running TRƯỚC khi đọc khoá: gate luôn lấy khoá trước khi
# gắn ai:running, nên issue nào có trong danh sách mà không phải của khoá đọc sau đó
# thì chắc chắn đã kẹt.
running="$(api "repos/$REPO/issues?labels=ai:running&state=open&per_page=100" --jq '.[].number')"

skip_issue=""   # issue của khoá: đang sống, hoặc vừa xử lý ở mark_orphan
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
  if [[ -n "$reason" ]]; then
    echo "Dọn khoá của issue #$issue: $reason"
    rc=0
    sha="$(jq -r .sha <<<"$info")"
    "$AI_DIR/lock.sh" release-stale "$sha" || rc=$?
    case "$rc" in
      0)
        mark_orphan "$issue" "$(jq -r .mode <<<"$info")" "$reason" "$sha"
        skip_issue="$issue"
        ;;
      5)
        # Chủ mới có thể là chính issue đang ai:running: không đụng nhãn nào cả.
        echo "Khoá vừa đổi chủ, để lần sau"
        running=""
        ;;
      *)
        # Khoá còn đó: đổi nhãn lúc này là báo sai lý do. Lần sau làm lại.
        echo "::error::Không xoá được khoá của issue #$issue, để lần sau" >&2
        errors=$((errors + 1))
        running=""
        ;;
    esac
  else
    skip_issue="$issue"
    if (( $(now) > deadline )); then
      echo "::error::Khoá của issue #$issue quá TTL nhưng chưa xác nhận được run $run_id đã kết thúc, giữ khoá. Owner huỷ run này, lần janitor sau sẽ dọn." >&2
      errors=$((errors + 1))
    fi
  fi
elif (( rc != 4 )); then
  exit 1
fi

suspects=""
for n in $running; do
  [[ "$n" == "$skip_issue" ]] || suspects+="$n "
done
if [[ -n "$suspects" ]]; then
  sleep "${JANITOR_RECHECK_SECONDS:-30}"
  # Không cần đọc lại nhãn: finalize đã gỡ ai:running thì mark_failed bỏ qua. Cần đọc lại khoá, vì
  # run mới của chính issue đó có thể đã gắn lại ai:running. Không đọc được thì không đổi nhãn nào.
  rc=0 live_issue=""
  info="$("$AI_DIR/lock.sh" inspect)" || rc=$?
  if (( rc == 0 )); then
    live_issue="$(jq -r .issue <<<"$info")"
  elif (( rc != 4 )); then
    echo "::error::Không đọc lại được khoá, để lần sau" >&2
    errors=$((errors + 1))
    suspects=""
  fi
  for n in $suspects; do
    [[ "$n" == "$live_issue" ]] && continue
    mark_failed "$n" "issue ở ai:running nhưng không giữ khoá"
  done
fi

(( errors == 0 )) || exit 1
