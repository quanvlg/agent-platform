#!/usr/bin/env bash
# Khoá "mỗi lúc một task" bằng ref git. GitHub từ chối tạo ref đã tồn tại (HTTP 422),
# nên acquire là nguyên tử. Metadata của khoá (JSON) nằm trong message của một commit
# không có parent mà ref trỏ tới; commit dùng lại tree của nhánh mặc định.
#
#   lock.sh acquire <run_id> <issue> <mode> <ttl_s>   0 đã lấy | 3 đang bận (đã đọc được khoá) | 1 lỗi
#   lock.sh inspect                                  in JSON {sha,run_id,issue,mode,started_at,ttl} | 4 không có khoá
#   lock.sh release <run_id>                         0 đã nhả (in "released") hoặc không có khoá | 5 khoá của run khác
#   lock.sh release-stale <sha>                      0 đã nhả hoặc không có khoá | 5 khoá đã đổi
#
# release và release-stale đọc rồi mới xoá, không nguyên tử. Chỉ run giữ khoá và janitor
# được xoá; janitor chỉ xoá khoá của run đã kết thúc hoặc không còn, và mỗi repo chỉ chạy
# một janitor một lúc (concurrency ở workflow gọi), nên khoảng hở này chấp nhận được.
# Env: REPO, DEFAULT_BRANCH (mặc định main), LOCK_REF (mặc định locks/ai), NOW (tuỳ chọn).
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

LOCK_REF="${LOCK_REF:-locks/ai}"

usage() {
  echo "Dùng: lock.sh acquire <run_id> <issue> <mode> <ttl_s> | inspect | release <run_id> | release-stale <sha>" >&2
  exit 2
}

acquire() {
  (( $# == 4 )) || usage
  local run_id="$1" issue="$2" mode="$3" ttl="$4" head tree msg commit
  [[ "$issue" =~ ^[0-9]+$ && "$ttl" =~ ^[0-9]+$ ]] || usage

  head="$(api "repos/$REPO/git/ref/heads/${DEFAULT_BRANCH:-main}" --jq .object.sha)"
  tree="$(api "repos/$REPO/git/commits/$head" --jq .tree.sha)"
  msg="$(jq -nc --arg r "$run_id" --argjson i "$issue" --arg m "$mode" \
    --argjson s "$(now)" --argjson t "$ttl" \
    '{run_id:$r, issue:$i, mode:$m, started_at:$s, ttl:$t}')"
  commit="$(api -X POST "repos/$REPO/git/commits" -f message="$msg" -f tree="$tree" --jq .sha)"

  if api -X POST "repos/$REPO/git/refs" -f ref="refs/$LOCK_REF" -f sha="$commit" >/dev/null; then
    return 0
  fi
  # 422 không chắc là "đang bận", và lỗi khác (vd 502) có thể đến sau khi ref đã tạo:
  # đọc lại khoá rồi mới kết luận. Lỗi gốc đã được api in ra stderr.
  local code info owner=""
  code="$(api_status)"
  if info="$(inspect)"; then
    owner="$(jq -r .run_id <<<"$info")"
  fi
  if [[ "$code" == 422 ]]; then
    [[ -n "$owner" ]] && return 3
  elif [[ "$owner" == "$run_id" ]]; then
    return 0
  fi
  echo "Không tạo được khoá (HTTP $code)" >&2
  return 1
}

inspect() {
  local sha
  if ! sha="$(api "repos/$REPO/git/ref/$LOCK_REF" --jq .object.sha)"; then
    [[ "$(api_status)" == 404 ]] && return 4
    return 1
  fi
  local msg
  msg="$(api "repos/$REPO/git/commits/$sha" --jq .message)" || return 1
  # Metadata là dữ liệu không tin cậy: nơi gọi đưa nó vào $(( )), mà bash chạy lệnh nằm
  # trong chuỗi ở đó. Chỉ trả ra đúng các trường đã kiểm kiểu.
  if ! jq -ces --arg sha "$sha" '
    def uint: type == "number" and (tostring | test("\\A[0-9]{1,12}\\z"));
    if length == 1 and (.[0] | type == "object"
        and (.run_id | type == "string" and test("\\A[0-9]+\\z"))
        and (.issue | uint) and (.started_at | uint) and (.ttl | uint)
        and (.mode == "plan" or .mode == "build"))
    then .[0] | {sha: $sha, run_id, issue, mode, started_at, ttl}
    else error("metadata") end' <<<"$msg" 2>/dev/null; then
    echo "::error::Metadata khoá hỏng (commit $sha). Khoá kẹt tới khi Owner xoá tay: gh api -X DELETE repos/$REPO/git/refs/$LOCK_REF" >&2
    return 1
  fi
}

# delete_if <jq-filter>: xoá khoá nếu metadata thoả điều kiện; 5 nếu không.
delete_if() {
  local info rc=0
  info="$(inspect)" || rc=$?
  (( rc == 4 )) && return 0
  (( rc == 0 )) || return 1
  if ! jq -e "$1" >/dev/null <<<"$info"; then
    echo "Khoá hiện tại không khớp, không xoá: $info" >&2
    return 5
  fi
  api -X DELETE "repos/$REPO/git/refs/$LOCK_REF" >/dev/null || return 1
  echo released
}

case "${1:-}" in
  acquire) shift; acquire "$@" ;;
  inspect) (( $# == 1 )) || usage; inspect ;;
  release) (( $# == 2 )) || usage; RUN="$2" delete_if '.run_id == env.RUN' ;;
  release-stale) (( $# == 2 )) || usage; SHA="$2" delete_if '.sha == env.SHA' ;;
  *) usage ;;
esac
