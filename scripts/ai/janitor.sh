#!/usr/bin/env bash
# Chạy định kỳ (janitor.yml). Dọn hai loại kẹt:
#   1. Khoá mồ côi: run giữ khoá đã kết thúc hoặc không còn. Quá TTL mà chưa xác nhận
#      được điều đó thì giữ khoá và báo lỗi, không để hai run AI chạy đồng thời.
#   2. Issue còn ai:running nhưng không phải issue của khoá đang sống.
# Issue bị dọn được chuyển sang ai:failed kèm comment. Chỉ gắn ai:failed khi chính
# janitor gỡ được ai:running; nếu finalize đã gỡ trước thì bỏ qua.
# Khoá mồ côi: comment, đổi nhãn, rồi mới nhả khoá. Khoá còn đó thì run mới không vào được; bước nào
# lỗi thì khoá còn, lần sau làm lại. Quá TTL thì vẫn nhả, để lỗi kéo dài không chặn hàng đợi mãi.
# finalize nhả khoá rồi mới đổi nhãn, nên issue loại 2 có thể chỉ là finalize đang chạy dở: chờ một
# lần rồi đọc lại nhãn và khoá trước từng issue, còn kẹt mới dọn.
# Env: REPO, NOW (tuỳ chọn), JANITOR_RECHECK_SECONDS (mặc định 30).
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

errors=0

# read_labels <issue>: mỗi dòng một nhãn | 4 issue không còn | 1 lỗi
read_labels() {
  if api "repos/$REPO/issues/$1/labels" --jq '.[].name'; then return 0; fi
  case "$(api_status)" in 404|410) return 4 ;; esac
  echo "::error::Không đọc được nhãn của issue #$1" >&2
  return 1
}

has() { grep -qxF "$2" <<<"$1"; }   # has <các nhãn> <nhãn>

# finished <các nhãn>: có đúng một nhãn kết quả. Đi cùng ai:running thì là finalize đã xong nhưng gỡ
# ai:running lỗi, vì gate gỡ hết kết quả cũ rồi mới gắn ai:running.
finished() { [[ "$(grep -xE 'ai:(done|failed)' <<<"$1" | sort -u | wc -l)" -eq 1 ]]; }

# drop <issue> <nhãn>: gỡ nhãn, không có sẵn cũng được.
drop() {
  local rc=0
  label_remove "$1" "$2" || rc=$?
  (( rc == 0 || rc == 4 )) && return 0
  echo "::error::Không gỡ được nhãn $2 của issue #$1" >&2
  return 1
}

# mark_stuck <issue> <các nhãn>: issue ai:running không có khoá.
mark_stuck() {
  local rc=0
  if finished "$2"; then
    echo "Issue #$1 đã có kết quả, chỉ gỡ ai:running"
    drop "$1" ai:running || errors=$((errors + 1))
    return
  fi
  label_remove "$1" ai:running || rc=$?
  case "$rc" in
    0)
      label_add "$1" ai:failed || errors=$((errors + 1))
      drop "$1" ai:done || errors=$((errors + 1))
      comment "$1" "janitor: đã chuyển task sang ai:failed. Lý do: issue ở ai:running nhưng không giữ khoá. Gắn lại nhãn để chạy lại." \
        || errors=$((errors + 1))
      ;;
    4) echo "Issue #$1 đã được xử lý trước đó, bỏ qua" ;;
    *) errors=$((errors + 1)) ;;
  esac
}

# run_state <run_id>: in "<status> <attempt>", hoặc "gone" nếu run không còn | 1 lỗi
run_state() {
  if api "repos/$REPO/actions/runs/$1" --jq '"\(.status) \(.run_attempt)"'; then return 0; fi
  [[ "$(api_status)" == 404 ]] || return 1
  echo gone
}

# still_orphan: khoá vẫn là $sha, run vẫn ở $state (chưa ai chạy lại finalize) | 4 đã khác | 1 lỗi
still_orphan() {
  local now_info now_state rc=0
  now_info="$("$AI_DIR/lock.sh" inspect)" || rc=$?
  (( rc == 0 )) || return "$rc"
  [[ "$(jq -r .sha <<<"$now_info")" == "$sha" ]] || return 4
  now_state="$(run_state "$run_id")" || return 1
  [[ "$now_state" == "$state" ]] || return 4
}

# tell_orphan: comment lý do, mỗi khoá một lần dù janitor phải làm lại nhiều lần. Sha khoá ai cũng đọc
# được, nên chỉ tin marker trong comment của bot.
tell_orphan() {
  local marker="<!-- ai-janitor:$sha -->" since bodies
  since="$(jq -r '.started_at | todate' <<<"$info")" || return 1
  bodies="$(api "repos/$REPO/issues/$issue/comments?since=$since&per_page=100" \
    --jq '.[] | select(.user.type == "Bot") | .body')" || return 1
  if grep -qF "$marker" <<<"$bodies"; then return 0; fi
  comment "$issue" "janitor: chuyển task sang ai:failed. Lý do: $reason. Gắn lại nhãn để chạy lại.

$marker"
}

# mark_orphan: đổi nhãn issue của khoá mồ côi, khoá còn giữ.
#   0 xong hoặc không cần đổi | 4 khoá hay run vừa đổi, chưa đụng gì | 1 lỗi
# Comment trước, đổi nhãn sau, nhãn kích hoạt gỡ sau cùng: dừng ở bước nào thì nhãn còn lại cũng cho
# lần sau biết là chưa xong.
mark_orphan() {
  local labels trigger="ai:$mode" only_running="" rc=0
  labels="$(read_labels "$issue")" || rc=$?
  (( rc != 4 )) || return 0
  (( rc == 0 )) || return 1
  if finished "$labels"; then
    if has "$labels" ai:running; then
      only_running=1
    elif ! has "$labels" "$trigger"; then
      echo "Issue #$issue đã được xử lý trước đó, bỏ qua"
      return 0
    fi
  fi

  still_orphan || return $?
  if [[ -n "$only_running" ]]; then
    drop "$issue" ai:running
    return
  fi
  tell_orphan || rc=1
  # Comment lỗi thì để nguyên nhãn cho lần sau, trừ khi đã hết hạn chờ.
  (( rc == 0 )) || overdue || return 1
  # Comment mất vài lời gọi: kiểm lại sát lúc đổi nhãn.
  still_orphan || return $?
  if has "$labels" ai:done; then drop "$issue" ai:done || return 1; fi
  if has "$labels" ai:running; then drop "$issue" ai:running || return 1; fi
  label_add "$issue" ai:failed || return 1
  if has "$labels" "$trigger"; then drop "$issue" "$trigger" || return 1; fi
  return "$rc"
}

overdue() { (( $(now) > deadline )); }

# clean_orphan: xử lý khoá $sha của issue $issue vì $reason.
clean_orphan() {
  local rc=0 released
  echo "Dọn khoá của issue #$issue: $reason"
  mark_orphan || rc=$?
  if (( rc == 4 )); then
    echo "Khoá hoặc run vừa đổi, để lần sau"
    return
  elif (( rc != 0 )); then
    errors=$((errors + 1))
    if ! overdue; then
      echo "::error::Chưa báo và đổi nhãn xong cho issue #$issue, giữ khoá để lần sau làm lại" >&2
      return
    fi
    echo "::error::Chưa báo và đổi nhãn xong cho issue #$issue nhưng khoá đã quá TTL, vẫn nhả" >&2
  fi
  skip_issue="$issue"
  rc=0
  released="$("$AI_DIR/lock.sh" release-stale "$sha")" || rc=$?
  if (( rc == 0 )); then
    # Thoát 0 cả khi khoá đã không còn; chỉ in "released" khi chính nó xoá.
    if [[ "$released" == released ]]; then echo "Đã nhả khoá"; else echo "Khoá đã được nhả trước đó"; fi
  elif (( rc == 5 )); then
    echo "Khoá vừa đổi chủ, không xoá"
  else
    echo "::error::Không xoá được khoá của issue #$issue, để lần sau" >&2
    errors=$((errors + 1))
  fi
}

# Lấy danh sách issue đang ai:running TRƯỚC khi đọc khoá: gate luôn lấy khoá trước khi
# gắn ai:running, nên issue nào có trong danh sách mà không phải của khoá đọc sau đó
# thì chắc chắn đã kẹt.
running="$(api "repos/$REPO/issues?labels=ai:running&state=open&per_page=100" --jq '.[].number')"

skip_issue=""   # issue của khoá: đang sống, hoặc vừa xử lý ở clean_orphan
rc=0
info="$("$AI_DIR/lock.sh" inspect)" || rc=$?
if (( rc == 0 )); then
  run_id="$(jq -r .run_id <<<"$info")"
  issue="$(jq -r .issue <<<"$info")"
  mode="$(jq -r .mode <<<"$info")"
  sha="$(jq -r .sha <<<"$info")"
  deadline=$(( $(jq -r .started_at <<<"$info") + $(jq -r .ttl <<<"$info") ))
  reason=""

  if state="$(run_state "$run_id")"; then
    case "$state" in
      completed\ *) reason="run $run_id đã kết thúc mà không nhả khoá" ;;
      gone) reason="run $run_id không còn tồn tại" ;;
    esac
  else
    errors=$((errors + 1))
  fi
  if [[ -n "$reason" ]]; then
    clean_orphan
  else
    skip_issue="$issue"
    if overdue; then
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
[[ -z "$suspects" ]] || sleep "${JANITOR_RECHECK_SECONDS:-30}"
for n in $suspects; do
  rc=0
  labels="$(read_labels "$n")" || rc=$?
  if (( rc != 0 )); then
    (( rc == 4 )) || errors=$((errors + 1))
    continue
  fi
  has "$labels" ai:running || continue
  # Đọc khoá sát lúc đổi nhãn: run mới của chính issue đó có thể đã gắn lại ai:running.
  rc=0
  info="$("$AI_DIR/lock.sh" inspect)" || rc=$?
  if (( rc == 0 )); then
    [[ "$(jq -r .issue <<<"$info")" != "$n" ]] || continue
  elif (( rc != 4 )); then
    echo "::error::Không đọc lại được khoá, để lần sau" >&2
    errors=$((errors + 1))
    break
  fi
  mark_stuck "$n" "$labels"
done

(( errors == 0 )) || exit 1
