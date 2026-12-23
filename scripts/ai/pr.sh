#!/usr/bin/env bash
# Tìm hoặc tạo PR cho một kết quả của AI, gọi lại được nhiều lần.
#
#   pr.sh ensure <mode> <issue> <branch> <patch_sha256> <base_sha> <title> <body-file>
#   in số PR: 0 đã có hoặc vừa tạo | 6 có PR mở khác nội dung | 1 lỗi | 2 sai tham số
#   pr.sh find <mode> <issue> <patch_sha256> <base_sha>
#   chỉ tìm, không tạo: in số PR hoặc không in gì (0); mã 6, 1, 2 như trên.
#
# Dòng cuối của thân PR ghi patch và base. Chỉ tin dòng này khi PR do PR_AUTHOR tạo.
# Env: REPO, PR_AUTHOR (login của bot App, vd. my-app[bot]), DEFAULT_BRANCH (mặc định main).
set -euo pipefail
# shellcheck source=scripts/ai/common.sh
source "$(dirname "$0")/common.sh"

usage() {
  echo "Dùng: PR_AUTHOR=<login> pr.sh ensure <plan|build> <issue> <branch> <patch_sha256> <base_sha> <title> <body-file>" >&2
  echo "      PR_AUTHOR=<login> pr.sh find <plan|build> <issue> <patch_sha256> <base_sha>" >&2
  exit 2
}

if [[ $# -eq 8 && "$1" == ensure ]]; then
  mode="$2" issue="$3" branch="$4" patch="$5" base="$6" title="$7" body_file="$8"
  [[ "$branch" =~ ^ai/$mode-$issue-[0-9]+-[0-9]+$ && -n "$title" && -f "$body_file" ]] || usage
elif [[ $# -eq 5 && "$1" == find ]]; then
  mode="$2" issue="$3" patch="$4" base="$5"
else
  usage
fi
[[ "$mode" == plan || "$mode" == build ]] || usage
[[ "$issue" =~ ^[0-9]+$ ]] || usage
[[ "$patch" =~ ^[0-9a-f]{64}$ && "$base" =~ ^[0-9a-f]{40}$ ]] || usage
[[ -n "${PR_AUTHOR:-}" ]] || usage

marker="<!-- ai-patch:$patch base:$base -->"
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"; rm -f "$API_STATUS_FILE"' EXIT

# find_pr: in số PR trùng, hoặc không in gì nếu chưa có. Trả 6 nếu PR mở khác nội dung, 1 nếu lỗi.
find_pr() {
  local matches
  api --paginate "repos/$REPO/pulls?state=open&per_page=100" >"$tmp/pages" || return 1
  # Một PR khớp: "<số> <true nếu đúng tác giả và dòng cuối đúng marker>".
  matches="$(jq -rs --arg repo "$REPO" --arg prefix "ai/$mode-$issue-" \
    --arg author "$PR_AUTHOR" --arg marker "$marker" '
    if length == 0 or any(.[]; type != "array") then error("phản hồi lạ") else add end
    | .[]
    | select(.head.repo.full_name == $repo and (.head.ref | startswith($prefix)))
    | "\(.number) \(.user.login == $author
        and ((.body // "") | gsub("\r"; "") | sub("\\s+$"; "") | split("\n") | last) == $marker)"
  ' "$tmp/pages")" || return 1
  [[ -n "$matches" ]] || return 0
  if [[ "$matches" != *$'\n'* && "$matches" == *" true" ]]; then
    echo "${matches% *}"
    return 0
  fi
  echo "Đã có PR mở cho $mode của issue $issue với nội dung khác: $(cut -d' ' -f1 <<<"$matches" | tr '\n' ' ')" >&2
  return 6
}

number="$(find_pr)" || exit $?
if [[ -n "$number" ]]; then
  echo "$number"
  exit 0
fi
[[ "$1" == ensure ]] || exit 0

# Bỏ mọi dòng là marker (nội dung do model viết) rồi thêm dòng thật ở cuối. Dòng chỉ nhắc tới
# ai-patch được giữ: chỉ dòng cuối của thân PR mới được tin.
{
  sed -E '/^<!-- ai-patch:[0-9a-f]{64} base:[0-9a-f]{40} -->[[:space:]]*$/d' "$body_file"
  printf '\n\n%s' "$marker"
} >"$tmp/body"

number="$(api -X POST "repos/$REPO/pulls" -f title="$title" -f head="$branch" \
  -f base="${DEFAULT_BRANCH:-main}" -F body="@$tmp/body" --jq .number)" || {
  # Lỗi (vd 502) có thể đến sau khi PR đã tạo: tìm lại một lần.
  number="$(find_pr)" || exit 1
  [[ -z "$number" ]] || echo "GitHub báo lỗi nhưng PR #$number đã được tạo" >&2
}
[[ "$number" =~ ^[0-9]+$ ]] || exit 1
echo "$number"
