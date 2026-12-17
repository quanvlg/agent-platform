#!/usr/bin/env bash
# Áp ruleset cho nhánh mặc định. Dùng: apply_ruleset.sh <owner/repo> <product|platform>
# Áp mọi file bootstrap/<loại>/ruleset*.json. product có hai: PR + CI (không ai bypass) và
# lượt duyệt (admin bypass được, chỉ qua PR).
# Nếu đã có ruleset cùng tên thì cập nhật, không tạo trùng.
set -euo pipefail

if (( $# != 2 )); then
  echo "Dùng: $0 <owner/repo> <product|platform>" >&2
  exit 2
fi
repo="$1" kind="$2"
case "$kind" in product|platform) ;; *) echo "kind phải là product|platform" >&2; exit 2 ;; esac

dir="$(cd "$(dirname "$0")/../../bootstrap/$kind" && pwd)"
for file in "$dir"/ruleset*.json; do
  name="$(jq -r .name "$file")"
  existing="$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$name\") | .id")"
  if [[ -n "$existing" ]]; then
    gh api -X PUT "repos/$repo/rulesets/$existing" --input "$file" --jq '.name, .enforcement'
  else
    gh api -X POST "repos/$repo/rulesets" --input "$file" --jq '.name, .enforcement'
  fi
done
