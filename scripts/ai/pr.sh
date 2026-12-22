#!/usr/bin/env bash
# Tìm hoặc tạo PR cho một kết quả của AI, gọi lại được nhiều lần.
#
#   pr.sh ensure <mode> <issue> <branch> <patch_sha256> <base_sha> <title> <body-file>
#   in số PR: 0 đã có hoặc vừa tạo | 6 có PR mở khác nội dung | 1 lỗi | 2 sai tham số
#
# Dòng cuối của thân PR ghi patch và base. Chỉ tin dòng này khi PR do PR_AUTHOR tạo.
# Env: REPO, PR_AUTHOR (login của bot App, vd. my-app[bot]), DEFAULT_BRANCH (mặc định main).
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

usage() {
  echo "Dùng: PR_AUTHOR=<login> pr.sh ensure <plan|build> <issue> <branch> <patch_sha256> <base_sha> <title> <body-file>" >&2
  exit 2
}

(( $# == 8 )) && [[ "$1" == ensure ]] || usage
mode="$2" issue="$3" branch="$4" patch="$5" base="$6" title="$7" body_file="$8"
[[ "$mode" == plan || "$mode" == build ]] || usage
[[ "$issue" =~ ^[0-9]+$ ]] || usage
[[ "$branch" =~ ^ai/$mode-$issue-[0-9]+-[0-9]+$ ]] || usage
[[ "$patch" =~ ^[0-9a-f]{64}$ && "$base" =~ ^[0-9a-f]{40}$ ]] || usage
[[ -n "$title" && -f "$body_file" && -n "${PR_AUTHOR:-}" ]] || usage

marker="<!-- ai-patch:$patch base:$base -->"
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"; rm -f "$API_STATUS_FILE"' EXIT

api --paginate "repos/$REPO/pulls?state=open&per_page=100" >"$tmp/pages" || exit 1
# Một PR khớp: "<số> <true nếu đúng tác giả và dòng cuối đúng marker>".
matches="$(jq -rs --arg repo "$REPO" --arg prefix "ai/$mode-$issue-" \
  --arg author "$PR_AUTHOR" --arg marker "$marker" '
  if length == 0 or any(.[]; type != "array") then error("phản hồi lạ") else add end
  | .[]
  | select(.head.repo.full_name == $repo and (.head.ref | startswith($prefix)))
  | "\(.number) \(.user.login == $author
      and ((.body // "") | gsub("\r"; "") | sub("\\s+$"; "") | split("\n") | last) == $marker)"
' "$tmp/pages")" || exit 1

if [[ -n "$matches" ]]; then
  if [[ "$matches" != *$'\n'* && "$matches" == *" true" ]]; then
    echo "${matches% *}"
    exit 0
  fi
  echo "Đã có PR mở cho $mode của issue $issue với nội dung khác: $(cut -d' ' -f1 <<<"$matches" | tr '\n' ' ')" >&2
  exit 6
fi

# Bỏ mọi dòng ai-patch có sẵn (nội dung do model viết) rồi thêm dòng thật ở cuối.
{
  sed '/ai-patch:/d' "$body_file"
  printf '\n\n%s' "$marker"
} >"$tmp/body"

number="$(api -X POST "repos/$REPO/pulls" -f title="$title" -f head="$branch" \
  -f base="${DEFAULT_BRANCH:-main}" -F body="@$tmp/body" --jq .number)" || exit 1
[[ "$number" =~ ^[0-9]+$ ]] || exit 1
echo "$number"
