#!/usr/bin/env bash
# Chép template vào repo sản phẩm, điền owner và SHA platform.
# Dùng: bootstrap_product.sh <gh-owner> <platform-sha> <đường-dẫn-repo-sản-phẩm>
# Không ghi đè file đã có; in ra danh sách file bị bỏ qua.
set -euo pipefail

if (( $# != 3 )); then
  echo "Dùng: $0 <gh-owner> <platform-sha> <product-dir>" >&2
  exit 2
fi
owner="$1" sha="$2" dest="$3"

if [[ ! "$owner" =~ ^[A-Za-z0-9-]+$ ]]; then
  echo "owner không hợp lệ: $owner" >&2; exit 2
fi
if [[ ! "$sha" =~ ^[0-9a-f]{40}$ ]]; then
  echo "platform-sha phải là SHA đủ 40 ký tự" >&2; exit 2
fi
if [[ ! -d "$dest/.git" ]]; then
  echo "$dest không phải repo git" >&2; exit 2
fi

src="$(cd "$(dirname "$0")/../../bootstrap/product" && pwd)"
skipped=()
while IFS= read -r -d '' f; do
  rel="${f#"$src"/}"
  [[ "$rel" == "ruleset.json" ]] && continue
  target="$dest/$rel"
  if [[ -e "$target" ]]; then
    skipped+=("$rel")
    continue
  fi
  mkdir -p "$(dirname "$target")"
  sed -e "s/__GH_OWNER__/$owner/g" -e "s/__PLATFORM_SHA__/$sha/g" "$f" > "$target"
  echo "+ $rel"
done < <(find "$src" -type f -print0)

if (( ${#skipped[@]} > 0 )); then
  echo "Bỏ qua (đã tồn tại):"
  printf '  %s\n' "${skipped[@]}"
fi
