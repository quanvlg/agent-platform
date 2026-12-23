#!/usr/bin/env bash
# Tìm lần chạy agent.yml đã lấy khoá mà thiếu dòng sổ cái. Chỉ đọc.
# Dùng: reconcile.sh <YYYY-MM>
#   0 đủ | 3 có dòng thiếu (in ra stdout, mỗi dòng một JSON) | 1 lỗi API | 2 sai tham số
# Người vận hành xem rồi tự gọi: ledger.sh '<dòng>'.
# Gate không đạt mà bước lấy khoá đã chạy thì cũng báo, vì có thể đã lấy khoá rồi chết và finalize bị bỏ qua.
# Loại này có thể báo nhầm (gate.sh lỗi trước khi có khoá): xem log của gate trước khi ghi.
# Giới hạn, phải xem tay: gate không đạt mà API trả steps thiếu, null hoặc rỗng thì không báo; run chạy
# trước khi bước này có tên "Lấy khoá" cũng không được nhận ra.
# Khoá so khớp là (run_id, attempt); dòng cũ thiếu attempt coi là 1. ledger.sh chọn file theo
# .ts của dòng, có thể khác tháng tạo run, nên đọc mọi file từ tháng được hỏi tới tháng này.
# GitHub chỉ trả tối đa 1000 run cho một bộ lọc `created`; thiếu run thì thoát 1.
# Env: REPO, LEDGER_BRANCH (mặc định ledger), NOW (tuỳ chọn).
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"
# shellcheck source=scripts/ai/ledger_lib.sh
source "$AI_DIR/ledger_lib.sh"

month="${1:-}"
if (( $# != 1 )) || ! [[ "$month" =~ ^[0-9]{4}-(0[1-9]|1[0-2])$ ]]; then
  echo "Dùng: reconcile.sh <YYYY-MM>" >&2
  exit 2
fi

year=${month%-*}
mon=$((10#${month#*-}))
case "$mon" in
  4|6|9|11) last=30 ;;
  2) if (( (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 )); then last=29; else last=28; fi ;;
  *) last=31 ;;
esac

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"; rm -f "$API_STATUS_FILE"' EXIT

# Tên bước chạy gate.sh trong agent.yml (reconcile.bats giữ khớp).
lock_step="Lấy khoá"

fail() { echo "::error::reconcile: $1" >&2; exit 1; }

# Sổ cái: tháng được hỏi tới tháng hiện tại.
t="$(now)"
current="$(month_of "$t")"
: > "$tmp/ledger"
m="$month" y=$year n=$mon
while [[ ! "$m" > "$current" || "$m" == "$month" ]]; do
  path="ledger/$m.jsonl"
  if cur="$(api "repos/$REPO/contents/$path?ref=${LEDGER_BRANCH:-ledger}")"; then
    decode_ledger "$cur" || fail "không đọc được nội dung $path"
    printf '%s\n' "$old" >> "$tmp/ledger"
  elif [[ "$(api_status)" != 404 ]]; then
    fail "không đọc được $path (HTTP $(api_status))"
  fi
  n=$((n + 1))
  if (( n > 12 )); then n=1; y=$((y + 1)); fi
  m="$(printf '%04d-%02d' "$y" "$n")"
done
have="$(jq -r 'select(.run_id != null) | "\(.run_id) \(.attempt // 1)"' "$tmp/ledger")" \
  || fail "sổ cái có dòng không phải JSON"

api --paginate "repos/$REPO/actions/workflows/agent.yml/runs?created=$month-01T00:00:00Z..$month-${last}T23:59:59Z&per_page=100" \
  --jq '"total\t\(.total_count)", (.workflow_runs[] | [.id, .run_attempt, .status, .conclusion // "-", (.updated_at | fromdateiso8601)] | @tsv)' \
  > "$tmp/pages" || fail "không lấy được danh sách run"
grep -v '^total' "$tmp/pages" > "$tmp/runs" || true
# Danh sách bị cắt thì báo "đủ" là sai, nên dừng.
total="$(awk -F'\t' '$1 == "total" { print $2; exit }' "$tmp/pages")"
got="$(wc -l < "$tmp/runs" | tr -d ' ')"
if ! [[ "$total" =~ ^[0-9]+$ ]] || (( total > got )); then
  fail "API báo $total run nhưng chỉ lấy được $got; chia nhỏ khoảng thời gian"
fi

: > "$tmp/missing"
while IFS=$'\t' read -r id attempts status conclusion ts; do
  for (( a = 1; a <= attempts; a++ )); do
    # Attempt cuối còn chạy thì finalize chưa kịp ghi.
    if (( a == attempts )) && [[ "$status" != completed ]]; then continue; fi
    grep -qxF "$id $a" <<<"$have" && continue
    # Tên job của workflow được gọi có dạng "<job gọi> / <job>".
    # Run cũ có một job agent; từ khi có hai vòng là agent_1, agent_2.
    jobs="$(api --paginate "repos/$REPO/actions/runs/$id/attempts/$a/jobs?per_page=100" \
      --jq '.jobs[] | select(.conclusion != "skipped")
        | select((.name | test("(^| / )(agent|agent_[12]|finalize)$"))
          or ((.name | test("(^| / )gate$")) and .conclusion != "success"
            and any(.steps[]?; .name == "'"$lock_step"'" and .conclusion != "skipped"
              and (.conclusion != null or .status == "in_progress"))))
        | .name')" || fail "không lấy được job của run $id"
    [[ -n "$jobs" ]] || continue
    result="$conclusion"
    if (( a != attempts )); then
      result="$(api "repos/$REPO/actions/runs/$id/attempts/$a" --jq .conclusion)" \
        || fail "không lấy được attempt $a của run $id"
    fi
    case "$result" in success|cancelled) ;; *) result=failure ;; esac
    # Lần chạy lại: updated_at là của attempt cuối.
    jq -nc --argjson ts "$ts" --arg run "$id" --argjson attempt "$a" --arg result "$result" \
      '{ts:$ts, task:null, mode:null, run_id:$run, attempt:$attempt, result:$result, reason:"reconciled",
        duration_s:null, role:null, model:null, tokens:null, cost_usd:null, rounds:null,
        verify_result:null, merged:null, manual_edit:null, reverted:null, usage:[]}' >> "$tmp/missing"
  done
done < "$tmp/runs"

[[ -s "$tmp/missing" ]] || exit 0
cat "$tmp/missing"
exit 3
