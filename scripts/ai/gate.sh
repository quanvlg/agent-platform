#!/usr/bin/env bash
# Bước đầu của agent.yml: kiểm điều kiện, lấy khoá, đổi nhãn sang ai:running.
# Ghi vào $GITHUB_OUTPUT: attempt, proceed, locked, mode, body_sha256.
# Thoát 0 khi đã quyết định chạy hoặc bỏ qua; khác 0 khi gặp lỗi không lường trước.
# Khi đã lấy được khoá thì ghi locked=true ngay, để job finalize nhả khoá kể cả khi các bước sau lỗi.
#
# Env: REPO, AI_ENABLED, LABEL, SENDER, ISSUE_NUMBER, ISSUE_AUTHOR_ASSOCIATION, ISSUE_BODY,
#      RUN_ID, RUN_ATTEMPT, LOCK_TTL_SECONDS, GITHUB_OUTPUT. Tất cả lấy từ payload sự kiện qua `env:`,
#      không nội suy vào lệnh.
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

: "${GITHUB_OUTPUT:?}" "${ISSUE_NUMBER:?}" "${RUN_ID:?}" "${RUN_ATTEMPT:?}" "${LOCK_TTL_SECONDS:?}"

out() { echo "$1=$2" >> "$GITHUB_OUTPUT"; }

# skip <lý do>: kết thúc êm, không chạy task.
skip() {
  echo "::notice::Bỏ qua: $1"
  out proceed false
  out locked false
  exit 0
}

sha256() {
  if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -d' ' -f1
}

# Job sau so attempt này với attempt của chính nó: "Re-run failed jobs" giữ output cũ
# của gate mà không giữ khoá.
out attempt "$RUN_ATTEMPT"

case "${LABEL:-}" in
  ai:plan) mode=plan ;;
  ai:build) mode=build ;;
  *) skip "nhãn '${LABEL:-}' không phải nhãn kích hoạt" ;;
esac

[[ "${AI_ENABLED:-}" == "true" ]] || skip "AI_ENABLED khác 'true'"

[[ "${SENDER:-}" =~ ^[A-Za-z0-9-]+(\[bot\])?$ ]] || skip "tên người gắn nhãn không hợp lệ"
perm="$(api "repos/$REPO/collaborators/$SENDER/permission" --jq .permission)"
case "$perm" in
  admin|maintain|write) ;;
  *) skip "$SENDER chỉ có quyền '$perm', cần write trở lên" ;;
esac

if [[ "${ISSUE_AUTHOR_ASSOCIATION:-}" != "OWNER" ]]; then
  comment "$ISSUE_NUMBER" "AI chỉ nhận issue do chủ repo (OWNER) viết. Đã gỡ nhãn \`$LABEL\`."
  # "|| exit 1": bash 3.2 không dừng theo set -e khi (( )) sai.
  label_remove "$ISSUE_NUMBER" "$LABEL" || (( $? == 4 )) || exit 1
  skip "issue không do OWNER viết"
fi

# Chốt nội dung issue tại thời điểm gắn nhãn; các bước sau chỉ dùng bản có hash này.
body_sha256="$(printf '%s' "${ISSUE_BODY:-}" | sha256)"
out mode "$mode"
out body_sha256 "$body_sha256"

rc=0
"$AI_DIR/lock.sh" acquire "$RUN_ID" "$ISSUE_NUMBER" "$mode" "$LOCK_TTL_SECONDS" || rc=$?
case "$rc" in
  0) out locked true ;;
  3)
    # "Re-run all jobs" giữ nguyên RUN_ID. Không đọc lại được khoá thì dùng lời báo chung.
    if [[ "$("$AI_DIR/lock.sh" inspect | jq -r .run_id || true)" == "$RUN_ID" ]]; then
      why="khoá của lần chạy trước chưa được nhả"
      comment "$ISSUE_NUMBER" "Khoá của lần chạy trước (run $RUN_ID) chưa được nhả. Đã gỡ nhãn \`$LABEL\`; gắn lại sau khi janitor dọn khoá."
    else
      why="đang có task khác giữ khoá"
      comment "$ISSUE_NUMBER" "AI đang bận với task khác. Đã gỡ nhãn \`$LABEL\`; gắn lại sau khi task kia xong."
    fi
    label_remove "$ISSUE_NUMBER" "$LABEL" || (( $? == 4 )) || exit 1
    skip "$why"
    ;;
  *)
    out locked false
    echo "::error::Không lấy được khoá (lock.sh thoát $rc)" >&2
    exit 1
    ;;
esac

# Issue chỉ mang một nhãn trạng thái: gỡ kết quả của lần chạy trước. Gỡ nhãn kích hoạt sau cùng:
# gate chết giữa chừng thì janitor nhờ nhãn đó mà biết kết quả còn lại là của lần trước.
# Lỗi API ở nhãn cũ thì vẫn gỡ nhãn kích hoạt, vì finalize không gỡ nó.
failed=""
for old in ai:done ai:failed "$LABEL"; do
  label_remove "$ISSUE_NUMBER" "$old" || (( $? == 4 )) || failed=1
done
[[ -z "$failed" ]] || exit 1
label_add "$ISSUE_NUMBER" ai:running
out proceed true
