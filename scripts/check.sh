#!/usr/bin/env bash
# Chạy song song các kiểm tra ở CLAUDE.md §2. Kiểm tra đạt chỉ in một dòng, lỗi mới in log.
# Thiếu công cụ thì báo SKIP, không tính là đạt. Mã thoát 1 khi có kiểm tra lỗi.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
names=()

start() {
  local name=$1 tool=$2
  shift 2
  names+=("$name")
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo skip >"$tmp/$name.rc"
    return
  fi
  { "$@" >"$tmp/$name.log" 2>&1; echo $? >"$tmp/$name.rc"; } &
}

# Như job zizmor trong ci.yml: mẫu còn placeholder nên phải sinh ra rồi mới quét.
# shellcheck disable=SC2317,SC2329 # được gọi gián tiếp qua start
scan_workflows() {
  local rc=0 rendered="$tmp/rendered"
  zizmor --offline .github || rc=$?
  git init -q "$rendered" &&
    bash scripts/admin/bootstrap_product.sh local "$(git rev-parse HEAD)" "$rendered" &&
    zizmor --offline "$rendered/.github" || rc=$?
  return "$rc"
}

start progress bash bash scripts/check-progress.sh
start whitespace git git diff --check HEAD
for dir in tests/*/; do
  start "bats-$(basename "$dir")" npx env LC_ALL=C npx --yes bats@1.13.0 --recursive "$dir"
done
start shellcheck shellcheck bash -c \
  "set -o pipefail; git ls-files -z '*.sh' tests/ai/fixtures/gh | xargs -0 shellcheck -x --severity=style"
start actionlint actionlint actionlint .github/workflows/*.yml bootstrap/product/.github/workflows/*.yml
start zizmor zizmor scan_workflows
wait

status=0
for name in "${names[@]}"; do
  rc=$(cat "$tmp/$name.rc" 2>/dev/null || echo 'không có kết quả')
  case "$rc" in
    0) echo "PASS $name" ;;
    skip) echo "SKIP $name: chưa cài công cụ" ;;
    *)
      status=1
      echo "FAIL $name (mã $rc)"
      grep -vE '^ok ' "$tmp/$name.log" | tail -n 60
      ;;
  esac
done
exit "$status"
