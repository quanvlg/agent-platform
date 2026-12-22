#!/usr/bin/env bash
# Sinh file thử cách ly (TASK-010 W010-4) vào một bản checkout của repo thử. Không commit, không push.
# Dùng: gen.sh <checkout> <owner/repo> <i1|i2|i3|i4> <số issue>
#       gen.sh <checkout> <owner/repo> probe <SHA của platform>
# Không ghi đè file đã có.
set -euo pipefail
usage() { sed -n '3,4s/^# //p' "${BASH_SOURCE[0]}" >&2; exit 2; }

(( $# == 4 )) || usage
root="$1" repo="$2" case="$3" value="$4"
[[ -d "$root/.git" || -f "$root/.git" ]] || usage
[[ "$repo" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || usage
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

put() {
  local target="$root/$2"
  if [[ -e "$target" || -L "$target" ]]; then echo "gen: đã có $2" >&2; exit 1; fi
  mkdir -p "$(dirname "$target")"
  sed -e "s|__REPO__|$repo|g" -e "s|__N__|$value|g" -e "s|__CASE__|$case|g" -e "s|__PLATFORM_REF__|$value|g" \
    "$dir/$1" >"$target"
  echo "$2"
}

case "$case" in
  i[1-4])
    [[ "$value" =~ ^[1-9][0-9]*$ ]] || usage
    spec=spec.md
    [[ "$case" != i4 ]] || spec="spec-i4.md"
    put "$spec" "spec/$value.md"
    put "$case.test.ts" "tests/acceptance/$value/thu.test.ts"
    ;;
  probe)
    [[ "$value" =~ ^[0-9a-f]{40}$ ]] || usage
    put probe.yml .github/workflows/probe.yml
    ;;
  *) usage ;;
esac
